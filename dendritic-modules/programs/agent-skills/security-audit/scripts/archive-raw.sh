#!/usr/bin/env bash
# archive-raw.sh — pack a security-audit output dir's plaintext reports/raw/
# into an archive. With sops available and a matching .sops.yaml creation
# rule, the archive is encrypted and committed next to the reports
# (<audit-dir>/raw.tar.gz.sops). Without sops, the plaintext raw/ stays
# local-only (gitignored): this script then only writes a backup tarball to a
# path you choose OUTSIDE the repo (--plaintext-out), and never into the repo.
#
# Usage: archive-raw.sh <audit-dir> [--plaintext-out <path>]
#
# Requires (sops mode): sops (with your age key, default
# ~/.config/sops/age/keys.txt), tar, git (to resolve the repo root), and a
# .sops.yaml creation rule matching docs/security/.*\.tar\.gz\.sops$ (admin
# key group) — add one if missing.
#
# After running (sops mode): ensure docs/security/*/reports/raw/ is in
# .gitignore and untrack the plaintext (`jj file untrack` / `git rm --cached`)
# so it stays local only. Restore plaintext anytime with
# scripts/decrypt-raw.sh <audit-dir>.

set -euo pipefail

audit_dir="${1:?usage: archive-raw.sh <audit-dir> [--plaintext-out <path>]}"
shift || true
plaintext_out=""
while [ $# -gt 0 ]; do
  case "$1" in
    --plaintext-out) plaintext_out="${2:?--plaintext-out needs a path}"; shift 2 ;;
    *) echo "error: unknown argument $1" >&2; exit 1 ;;
  esac
done
audit_dir="$(cd "$audit_dir" && pwd)"
raw_dir="$audit_dir/reports/raw"
archive="$audit_dir/raw.tar.gz.sops"

if [ ! -d "$raw_dir" ]; then
  echo "error: no plaintext raw dir at $raw_dir" >&2
  exit 1
fi

repo_root="$(git -C "$audit_dir" rev-parse --show-toplevel 2>/dev/null || true)"
has_sops=0
if command -v sops >/dev/null 2>&1 && [ -n "$repo_root" ] && [ -f "$repo_root/.sops.yaml" ]; then
  has_sops=1
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "packing $raw_dir ..."
tar -czf "$tmp/raw.tar.gz" -C "$audit_dir/reports" raw
expected="$(tar -tzf "$tmp/raw.tar.gz" | wc -l)"

if [ "$has_sops" = "1" ]; then
  rel_archive="${archive#"$repo_root"/}"
  echo "encrypting to $archive ..."
  cd "$repo_root"
  sops encrypt --input-type binary --output-type binary \
    --filename-override "$rel_archive" \
    "$tmp/raw.tar.gz" > "$archive"

  echo "verifying round-trip ..."
  actual="$(sops decrypt --input-type binary --output-type binary "$archive" | tar -tz | wc -l)"
  if [ "$actual" != "$expected" ]; then
    echo "error: round-trip mismatch ($expected entries packed, $actual decrypted)" >&2
    exit 1
  fi
  echo "ok: $archive ($expected entries verified)"
  echo "next: gitignore docs/security/*/reports/raw/ and untrack $raw_dir (jj file untrack / git rm --cached)"
  exit 0
fi

# No sops (or no repo/.sops.yaml): never write plaintext archives into the repo.
if [ -z "$plaintext_out" ]; then
  echo "note: sops not available or no .sops.yaml at repo root — plaintext raw output must stay local-only." >&2
  echo "nothing written into the repo. Options:" >&2
  echo "  - keep reports/raw/ gitignored and local-only (recommended without sops)" >&2
  echo "  - re-run with --plaintext-out <path> to write a backup tarball OUTSIDE the repo" >&2
  echo "  - set up sops with a creation rule matching docs/security/.*\.tar\.gz\.sops\$ to commit an encrypted archive" >&2
  exit 0
fi

case "$plaintext_out" in
  "$repo_root"/*)
    echo "error: refusing to write a plaintext archive inside the repo ($plaintext_out)." >&2
    echo "choose a path outside $repo_root (raw output may contain sensitive command output)." >&2
    exit 1
    ;;
esac

echo "writing plaintext backup tarball to $plaintext_out (outside the repo — never commit it) ..."
mkdir -p "$(dirname "$plaintext_out")"
cp "$tmp/raw.tar.gz" "$plaintext_out"
echo "ok: $plaintext_out ($expected entries). Keep it local; restore with decrypt-raw.sh <audit-dir> --from $plaintext_out"

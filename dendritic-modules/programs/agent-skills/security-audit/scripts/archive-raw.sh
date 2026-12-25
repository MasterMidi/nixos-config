#!/usr/bin/env bash
# archive-raw.sh — pack a security-audit output dir's plaintext reports/raw/
# into a sops-encrypted archive committed next to the reports.
#
# Usage: archive-raw.sh <audit-dir>
#
# Requires: sops (with your age key, default ~/.config/sops/age/keys.txt), tar,
# git (to resolve the repo root), and a .sops.yaml creation rule matching
# docs/security/.*\.tar\.gz\.sops$ (admin key group) — add one if missing.
#
# After running: ensure docs/security/*/reports/raw/ is in .gitignore and run
# `jj file untrack <audit-dir>/reports/raw/` so the plaintext stays local only.
# Restore plaintext anytime with scripts/decrypt-raw.sh <audit-dir>.

set -euo pipefail

audit_dir="${1:?usage: archive-raw.sh <audit-dir>}"
audit_dir="$(cd "$audit_dir" && pwd)"
raw_dir="$audit_dir/reports/raw"
archive="$audit_dir/raw.tar.gz.sops"

if [ ! -d "$raw_dir" ]; then
  echo "error: no plaintext raw dir at $raw_dir" >&2
  exit 1
fi

repo_root="$(git -C "$audit_dir" rev-parse --show-toplevel 2>/dev/null || true)"
if [ -z "$repo_root" ]; then
  echo "error: cannot resolve repo root from $audit_dir (needed for sops creation-rule matching)" >&2
  exit 1
fi
rel_archive="${archive#"$repo_root"/}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "packing $raw_dir ..."
tar -czf "$tmp/raw.tar.gz" -C "$audit_dir/reports" raw
expected="$(tar -tzf "$tmp/raw.tar.gz" | wc -l)"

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
echo "next: gitignore docs/security/*/reports/raw/ and jj file untrack $raw_dir"

#!/usr/bin/env bash
# decrypt-raw.sh — restore the plaintext reports/raw/ of a security-audit
# output directory from its archive.
#
# Usage: decrypt-raw.sh <audit-dir> [--force] [--from <tarball>]
#
# Sources, in order:
#   1. --from <tarball>  — an explicit local tarball (e.g. a --plaintext-out
#      backup written outside the repo by archive-raw.sh)
#   2. <audit-dir>/raw.tar.gz.sops — the committed sops-encrypted archive
#      (requires sops with your age key, default ~/.config/sops/age/keys.txt)
#   3. <audit-dir>/raw.tar.gz — a plaintext tarball placed there manually
#      (local only; never commit it)
#
# The plaintext reports/raw/ is gitignored (docs/security/*/reports/raw/) and
# local only. This script restores it so the raw evidence is available locally
# to you or an agent without re-running the audit.
#
# Idempotent: if the plaintext raw/ already exists and is non-empty, the script
# exits without touching it unless --force is given.
#
# Requires: tar; sops only for source 2.

set -euo pipefail

audit_dir="${1:?usage: decrypt-raw.sh <audit-dir> [--force] [--from <tarball>]}"
shift || true
force=""
from=""
while [ $# -gt 0 ]; do
  case "$1" in
    --force) force="--force"; shift ;;
    --from) from="${2:?--from needs a path}"; shift 2 ;;
    *) echo "error: unknown argument $1" >&2; exit 1 ;;
  esac
done
target="$audit_dir/reports/raw"

if [ -d "$target" ] && [ -n "$(ls -A "$target" 2>/dev/null)" ] && [ "$force" != "--force" ]; then
  echo "plaintext already present at $target — leaving it alone (use --force to overwrite)"
  exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if [ -n "$from" ]; then
  echo "extracting $from ..."
  cp "$from" "$tmp/raw.tar.gz"
elif [ -f "$audit_dir/raw.tar.gz.sops" ]; then
  command -v sops >/dev/null 2>&1 || { echo "error: raw.tar.gz.sops found but sops is not installed" >&2; exit 1; }
  echo "decrypting $audit_dir/raw.tar.gz.sops ..."
  sops decrypt --input-type binary --output-type binary "$audit_dir/raw.tar.gz.sops" > "$tmp/raw.tar.gz"
elif [ -f "$audit_dir/raw.tar.gz" ]; then
  echo "extracting plaintext $audit_dir/raw.tar.gz (local only — never commit it) ..."
  cp "$audit_dir/raw.tar.gz" "$tmp/raw.tar.gz"
else
  echo "error: no archive found (looked for --from, raw.tar.gz.sops, raw.tar.gz under $audit_dir)" >&2
  exit 1
fi

mkdir -p "$audit_dir/reports"
if [ "$force" = "--force" ] && [ -d "$target" ]; then
  rm -rf "$target"
fi
# the archive contains paths relative to reports/ (raw/...)
tar -xzf "$tmp/raw.tar.gz" -C "$audit_dir/reports"

count="$(find "$target" -type f | wc -l)"
echo "restored $count files to $target (gitignored, local only)"

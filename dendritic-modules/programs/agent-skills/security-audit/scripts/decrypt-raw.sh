#!/usr/bin/env bash
# decrypt-raw.sh — restore the plaintext reports/raw/ of a security-audit
# output directory from its committed sops-encrypted archive.
#
# Usage: decrypt-raw.sh <audit-dir> [--force]
#
# The archive (<audit-dir>/raw.tar.gz.sops) is committed to the repo; the
# plaintext reports/raw/ is gitignored (docs/security/*/reports/raw/) and local
# only. This script decrypts the archive into that gitignored path so the raw
# evidence is available locally to you or an agent without re-decrypting.
#
# Idempotent: if the plaintext raw/ already exists and is non-empty, the script
# exits without touching it unless --force is given.
#
# Requires: sops (with your age key, default ~/.config/sops/age/keys.txt), tar.

set -euo pipefail

audit_dir="${1:?usage: decrypt-raw.sh <audit-dir> [--force]}"
force="${2:-}"
archive="$audit_dir/raw.tar.gz.sops"
target="$audit_dir/reports/raw"

if [ ! -f "$archive" ]; then
  echo "error: no encrypted archive at $archive" >&2
  exit 1
fi

if [ -d "$target" ] && [ -n "$(ls -A "$target" 2>/dev/null)" ] && [ "$force" != "--force" ]; then
  echo "plaintext already present at $target — leaving it alone (use --force to overwrite)"
  exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "decrypting $archive ..."
sops decrypt --input-type binary --output-type binary "$archive" > "$tmp/raw.tar.gz"

mkdir -p "$audit_dir/reports"
if [ "$force" = "--force" ] && [ -d "$target" ]; then
  rm -rf "$target"
fi
# the archive contains paths relative to reports/ (raw/...)
tar -xzf "$tmp/raw.tar.gz" -C "$audit_dir/reports"

count="$(find "$target" -type f | wc -l)"
echo "restored $count files to $target (gitignored, local only)"

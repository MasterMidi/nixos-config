#!/usr/bin/env bash
# gen-commit-message.sh — build (and validate) a jj/git change/commit message.
#
# Generator mode (build a message from parts, then pipe straight into the VCS):
#   gen-commit-message.sh '<prefix>' '<subject>' [description...]
#     prefix:      'feat', 'feat(agent-skills)', or '-' for no prefix; the
#                  keyword must be a key of ALLOWED_PREFIXES below
#     subject:     the one-line message (imperative mood, aim <= 50 chars)
#     description: optional in-depth WHY; extra args are joined into it,
#                  paragraphs/blank lines may be embedded with $'\n'
#   gen-commit-message.sh 'feat(agent-skills)' 'add commit-message skill' \
#     'Agents draft messages from memory...' | jj describe --stdin
#   ... | git commit -F -
#
# Check mode (validate/normalize an existing draft):
#   printf '...' | gen-commit-message.sh | jj describe --stdin
#
# The formatted message is printed to stdout; diagnostics go to stderr.
# On hard errors NOTHING is printed to stdout, so a bad message can never
# reach the pipe. Exit 0 = clean, 1 = hard errors.
#
# Rules enforced (auto-fixed where safe):
#   - no trailing whitespace, no leading/trailing blank lines
#   - exactly one blank line between subject and body
#   - body paragraphs re-wrapped to 72 columns (bullets/footers kept intact)
#   - subject: trailing period stripped; bare subjects capitalized (after a
#     keyword(scope): prefix the description stays lowercase)
#   - hard error: empty message, subject > 72 chars, unknown prefix keyword
#   - warning: subject > 50 chars, common non-imperative first word
set -euo pipefail

# Allowed keywords for the "first bit" of the subject, conventional-commit
# style: <keyword>(scope): ... — e.g. docs(nix): ... is fine, duck(nix): ...
# is rejected. Add or remove keys here to change what's allowed.
declare -A ALLOWED_PREFIXES=(
  [feat]="new feature"
  [fix]="bug fix"
  [docs]="documentation only"
  [style]="formatting, no code change"
  [refactor]="code change, no behavior change"
  [perf]="performance improvement"
  [test]="adding or updating tests"
  [build]="build system or dependencies"
  [ci]="CI configuration"
  [chore]="maintenance, no src/test change"
  [revert]="reverts a previous change"
)
allowed_list="$(printf '%s\n' "${!ALLOWED_PREFIXES[@]}" | sort | paste -sd' ')"
# Common past-tense / non-imperative first words (heuristic only).
NON_IMPERATIVE="added fixed removed updated changed implemented refactored renamed moved deleted adjusted corrected improved migrated enabled disabled bumped introduced created wrote"

errors=0
warnings=0

err() { printf 'error: %s\n' "$1" >&2; errors=$((errors + 1)); }
warn() { printf 'warning: %s\n' "$1" >&2; warnings=$((warnings + 1)); }

# Greedy-wrap the words of $1 at 72 columns, one line per output line.
wrap_para() {
  local line="" w
  for w in $1; do
    if [[ -z "$line" ]]; then
      line="$w"
    elif (( ${#line} + 1 + ${#w} <= 72 )); then
      line="$line $w"
    else
      printf '%s\n' "$line"
      line="$w"
    fi
  done
  if [[ -n "$line" ]]; then printf '%s\n' "$line"; fi
  return 0
}

# --- Input: generator mode (args) or check mode (stdin) -----------------------
if (( $# > 0 )); then
  gen_prefix="$1"; shift
  if (( $# == 0 )); then
    printf 'error: generator mode needs at least <prefix> <subject>\n' >&2
    exit 1
  fi
  gen_subject="$1"; shift
  gen_body="$*"
  bare_re='^([a-z]+)(\([^)]*\))?$'
  if [[ "$gen_prefix" == "-" ]]; then
    raw="$gen_subject"
  elif [[ "$gen_prefix" =~ $bare_re ]]; then
    gen_kw="${BASH_REMATCH[1]}"
    gen_sc="${BASH_REMATCH[2]}"
    if [[ -z "${ALLOWED_PREFIXES[$gen_kw]+x}" ]]; then
      err "prefix keyword '$gen_kw' is not allowed (allowed: $allowed_list)"
    fi
    if [[ -n "$gen_sc" ]]; then
      raw="$gen_kw$gen_sc: $gen_subject"
    else
      raw="$gen_kw: $gen_subject"
    fi
  else
    err "prefix '$gen_prefix' must look like 'feat' or 'feat(scope)' (or '-' for none)"
    raw="$gen_subject"
  fi
  if [[ -n "$gen_body" ]]; then
    raw+=$'\n\n'"$gen_body"
  fi
else
  raw="$(cat /dev/stdin)"
fi

# Strip CR and per-line trailing whitespace; drop leading blank lines
# ($() already strips trailing newlines). Interior blanks are preserved.
raw="${raw//$'\r'/}"
raw="$(printf '%s\n' "$raw" | sed 's/[[:space:]]*$//')"
while [[ "$raw" == $'\n'* ]]; do raw="${raw#$'\n'}"; done

if [[ -z "${raw//$'\n'/}" ]]; then
  err "message is empty"
  exit 1
fi

subject="${raw%%$'\n'*}"
body="${raw#*$'\n'}"
if [[ "$body" == "$raw" ]]; then body=""; fi

# --- Subject checks -----------------------------------------------------------
if [[ -z "$subject" ]]; then
  err "subject line is empty"
fi

# Optional conventional-commit prefix: type(scope): rest — the type stays
# lowercase; capitalization applies to the description after the prefix.
prefix_re='^([a-z]+)(\([^)]*\))?:[[:space:]]+(.*)$'
if [[ "$subject" =~ $prefix_re ]]; then
  type="${BASH_REMATCH[1]}"
  scope="${BASH_REMATCH[2]}"
  rest="${BASH_REMATCH[3]}"
  if [[ -z "${ALLOWED_PREFIXES[$type]+x}" ]]; then
    err "prefix keyword '$type' is not allowed (allowed: $allowed_list)"
  fi
else
  type=""; scope=""; rest="$subject"
fi

len=${#subject}
if ((len > 72)); then
  err "subject is $len chars (hard limit 72)"
elif ((len > 50)); then
  warn "subject is $len chars (aim for <= 50)"
fi

# Auto-fix: strip trailing period. Capitalize the first letter only for a
# bare subject — with a keyword(scope): prefix the description stays
# lowercase (repo convention, e.g. "feat(opencode): add ...").
rest="${rest%.}"
if [[ -z "$type" ]]; then
  first="${rest:0:1}"
  if [[ "$first" =~ [a-z] ]]; then
    rest="${first^^}${rest:1}"
  fi
fi
if [[ -n "$type" ]]; then
  subject="$type$scope: $rest"
else
  subject="$rest"
fi
check_word="$rest"

first_word="${check_word%%[[:space:]]*}"
first_word="${first_word,,}"
if printf '%s\n' $NON_IMPERATIVE | grep -qx "$first_word"; then
  warn "subject starts with '$first_word' — use imperative mood (e.g. 'add', 'fix', 'remove')"
fi

# --- Body normalization -------------------------------------------------------
# Join each paragraph into one line and re-wrap greedily at 72 cols; list
# items (-, *, 1.) are wrapped as their own block so they stay on their own
# lines. Blank-line runs collapse to one; leading/trailing blanks are dropped.
out="$subject"
if [[ -n "$body" ]]; then
  result=()
  para=""
  prev_blank=1
  while IFS= read -r line; do
    if [[ -z "${line//[[:space:]]/}" ]]; then
      if [[ -n "$para" ]]; then
        while IFS= read -r w; do result+=("$w"); done < <(wrap_para "$para")
        para=""
      fi
      if (( ! prev_blank )); then result+=(""); prev_blank=1; fi
      continue
    fi
    prev_blank=0
    list_re='^[[:space:]]*([-*+]|[0-9]+[.)])[[:space:]]'
    footer_re='^(BREAKING CHANGE|[A-Za-z][A-Za-z-]*): '
    if [[ "$line" =~ $list_re || "$line" =~ $footer_re ]]; then
      if [[ -n "$para" ]]; then
        while IFS= read -r w; do result+=("$w"); done < <(wrap_para "$para")
        para=""
      fi
      while IFS= read -r w; do result+=("$w"); done < <(wrap_para "$line")
    else
      para="${para:+$para }$line"
    fi
  done <<< "$body"
  if [[ -n "$para" ]]; then
    while IFS= read -r w; do result+=("$w"); done < <(wrap_para "$para")
  fi
  while (( ${#result[@]} > 0 )) && [[ -z "${result[-1]}" ]]; do unset 'result[-1]'; done
  if (( ${#result[@]} > 0 )); then
    out="$subject"$'\n\n'"$(printf '%s\n' "${result[@]}")"
    out="${out%$'\n'}"
  fi
fi

if ((errors > 0)); then
  printf 'error: %d problem(s) above; nothing emitted to stdout\n' "$errors" >&2
  exit 1
fi
printf '%s\n' "$out"
exit 0

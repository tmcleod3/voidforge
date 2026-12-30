#!/usr/bin/env bash
# find.sh TERM… — print lessons whose text matches ALL terms (case-insensitive).
# Tiers, nearest first: project .claude/rules, personal ~/.claude/rules/voidforge-personal-*.md, shipped corpus.
# Exit 0: everything was searched, or something matched. Exit 2: no match, but part of the lessons could not be read.
here="$(cd "$(dirname "$0")" && pwd)"
[ $# -gt 0 ] || { echo "usage: find.sh TERM [TERM…]" >&2; exit 2; }
found=0; missed=""
miss() { missed="$missed
  $1 lessons: $2"; }
gone() { # gone PATH: true only if it is surely not there, not merely out of reach
  local p="$1"
  while [ ! -e "$p" ]; do
    [ ! -L "$p" ] && [ "$p" != . ] || return 1    # "." out of reach: the start folder itself is locked
    p="$(dirname "$p")"
  done
  [ "$p" != "$1" ] && { [ ! -d "$p" ] || [ -x "$p" ]; }; }
pick() { awk -v terms="$terms" '
      BEGIN { n = split(tolower(terms), T, " ") }
      function flush() { if (blk != "") { ok = 1; b = tolower(blk)
                           for (i = 1; i <= n; i++) if (index(b, T[i]) == 0) ok = 0
                           if (ok) printf "%s\n", blk }
                         blk = "" }
      /^### / { flush(); blk = $0; next }
      blk != "" { if (/^#{1,2} /) { flush(); next } blk = blk "\n" $0 }
      END { flush() }' "$1"; }
look() { # look LABEL FOLDER [PREFIX]
  local label="$1" dir="$2" f out
  if [ ! -d "$dir" ]; then gone "$dir" || miss "$label" "cannot open $dir"; return; fi
  { [ -r "$dir" ] && [ -x "$dir" ]; } || { miss "$label" "cannot open $dir"; return; }
  for f in "$dir/${3:-}"*.md; do
    { [ -e "$f" ] || [ -L "$f" ]; } && [ ! -d "$f" ] || continue
    { [ -f "$f" ] && [ -r "$f" ]; } || { miss "$label" "cannot read $f"; continue; }
    # Some awks stop at a byte that is no UTF-8: then once more, byte by byte.
    out="$(pick "$f" 2>/dev/null)" || out="$(LC_ALL=C pick "$f" 2>/dev/null)" || miss "$label" "cannot read all of $f"
    [ -n "$out" ] || continue
    found=1
    printf '── %s: %s\n%s\n\n' "$label" "$(basename "$f")" "$out"
  done; }
terms="$(printf '%s ' "$@" | tr '\n' ' ')"; terms="${terms% }"; corpus="$here/../../rules"
look project .claude/rules
look personal "${CLAUDE_RULES_DIR:-$HOME/.claude/rules}" voidforge-personal-
if gone "$corpus" || { [ -r "$corpus" ] && [ -x "$corpus" ] && ! ls "$corpus" | grep -q '\.md$'; }; then miss shipped "none in $corpus"
else look corpus "$corpus"; fi
[ -z "$missed" ] || printf 'NOT SEARCHED, so a matching lesson may be missing here:%s\n\n' "$missed"
if [ $found -eq 0 ]; then
  if [ -n "$missed" ]; then echo "No match in what could be read: $*"; exit 2; fi
  echo "No lesson matches: $*  (try fewer or broader terms)"
else
  home="${VF_HOME:-$HOME/.voidforge}"
  mkdir -p "$home" 2>/dev/null && printf '%s\tskill\tlessons\tfind\t%s\t%s\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(pwd)" "$terms" >> "$home/fired.log" 2>/dev/null
fi
exit 0

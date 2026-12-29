#!/usr/bin/env bash
# find.sh TERM… — print lessons whose text matches ALL terms (case-insensitive).
# Tiers, nearest first: project .claude/rules, personal ~/.claude/rules/voidforge-personal-*.md, shipped corpus.
# Exit 0: everything was searched, or something matched. Exit 2: no match, but part of the lessons could not be read.
here="$(cd "$(dirname "$0")" && pwd)"
corpus="$(cd "$here/../../rules" 2>/dev/null && pwd)"
[ $# -gt 0 ] || { echo "usage: find.sh TERM [TERM…]" >&2; exit 2; }
tiers=""; missed=""
miss() { missed="$missed
  $1"; }
[ -d .claude/rules ] && tiers="$tiers project:.claude/rules"
pr="${CLAUDE_RULES_DIR:-$HOME/.claude/rules}"; ls "$pr"/voidforge-personal-*.md >/dev/null 2>&1 && tiers="$tiers personal:$pr"
[ ! -d "$pr" ] || { [ -r "$pr" ] && [ -x "$pr" ]; } || miss "personal lessons: cannot open $pr"
if [ -n "$corpus" ] && ls "$corpus"/*.md >/dev/null 2>&1; then tiers="$tiers corpus:$corpus"
else miss "shipped lessons: none in $here/../../rules"; fi
found=0
for t in $tiers; do
  label="${t%%:*}"; dir="${t#*:}"
  { [ -r "$dir" ] && [ -x "$dir" ]; } || { miss "$label lessons: cannot open $dir"; continue; }
  for f in "$dir"/*.md; do
    [ -f "$f" ] || continue
    [ "$label" = personal ] && case "$(basename "$f")" in voidforge-personal-*) ;; *) continue ;; esac
    [ -r "$f" ] || { miss "$label lessons: cannot read $(basename "$f")"; continue; }
    out="$(awk -v terms="$*" '
      BEGIN { n = split(tolower(terms), T, " ") }
      function flush() { if (blk != "") { ok = 1; b = tolower(blk)
                           for (i = 1; i <= n; i++) if (index(b, T[i]) == 0) ok = 0
                           if (ok) printf "%s\n", blk }
                         blk = "" }
      /^### / { flush(); blk = $0; next }
      blk != "" { if (/^#{1,2} /) { flush(); next } blk = blk "\n" $0 }
      END { flush() }' "$f")"
    [ -n "$out" ] || continue
    found=1
    printf '── %s: %s\n%s\n\n' "$label" "$(basename "$f")" "$out"
  done
done
[ -z "$missed" ] || printf 'NOT SEARCHED, so a matching lesson may be missing here:%s\n\n' "$missed"
if [ $found -eq 0 ]; then
  if [ -n "$missed" ]; then echo "No match in what could be read: $*"; exit 2; fi
  echo "No lesson matches: $*  (try fewer or broader terms)"
else
  home="${VF_HOME:-$HOME/.voidforge}"
  mkdir -p "$home" 2>/dev/null && printf '%s\tskill\tlessons\tfind\t%s\t%s\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(pwd)" "$*" >> "$home/fired.log" 2>/dev/null
fi
exit 0

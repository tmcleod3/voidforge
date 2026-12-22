#!/usr/bin/env bash
# find.sh TERM… — print lessons whose text matches ALL terms (case-insensitive).
# Tiers, nearest first: project .claude/rules, personal ~/.claude/rules/voidforge-personal-*.md, shipped corpus.
here="$(cd "$(dirname "$0")" && pwd)"
corpus="$(cd "$here/../../rules" 2>/dev/null && pwd)"
[ $# -gt 0 ] || { echo "usage: find.sh TERM [TERM…]" >&2; exit 2; }
tiers=""
[ -d .claude/rules ] && tiers="$tiers project:.claude/rules"
pr="${CLAUDE_RULES_DIR:-$HOME/.claude/rules}"; ls "$pr"/voidforge-personal-*.md >/dev/null 2>&1 && tiers="$tiers personal:$pr"
[ -n "$corpus" ] && tiers="$tiers corpus:$corpus"
found=0
for t in $tiers; do
  label="${t%%:*}"; dir="${t#*:}"
  for f in "$dir"/*.md; do
    [ -f "$f" ] || continue
    [ "$label" = personal ] && case "$(basename "$f")" in voidforge-personal-*) ;; *) continue ;; esac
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
if [ $found -eq 0 ]; then
  echo "No lesson matches: $*  (try fewer or broader terms)"
else
  home="${VF_HOME:-$HOME/.voidforge}"
  mkdir -p "$home" 2>/dev/null && printf '%s\tskill\tlessons\tfind\t%s\t%s\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(pwd)" "$*" >> "$home/fired.log" 2>/dev/null
fi
exit 0

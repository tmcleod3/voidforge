#!/usr/bin/env bash
# unhook-v23.sh [--apply] [--remove-files] [DIR…]
# Stage 0 for projects that installed VoidForge v23 (npm methodology). Dry-run by default.
#  - Removes the v23 hook entries (surfer-gate, contextmeter, thumper water-rings) and the
#    VoidForge statusLine from .claude/settings.json and settings.local.json. Backs up to *.v23.bak.
#  - With --remove-files: deletes v23 methodology files ONLY when byte-identical to the v23 copy
#    in archive/v23 (modified files are listed and kept). Never touches docs/PRD.md, logs/, src.
# DIRs default to every git repo under ~/Projects (depth 3) plus ~/.claude (user scope).
# With explicit DIRs, user scope is only touched with --user.
set -u
R="$(cd "$(dirname "$0")/.." && pwd)"; V23="$R/archive/v23"
apply=0; files=0; user=0; dirs=()
for a in "$@"; do case "$a" in --apply) apply=1 ;; --remove-files) files=1 ;; --user) user=1 ;; *) dirs+=("$a") ;; esac; done
if [ ${#dirs[@]} -eq 0 ]; then
  user=1
  while IFS= read -r g; do dirs+=("$(dirname "$g")"); done < <(find "$HOME/Projects" -maxdepth 4 -name .git -type d 2>/dev/null)
fi
command -v jq >/dev/null || { echo "jq required" >&2; exit 2; }
PAT='surfer-gate|context-awareness-hook|voidforge-statusline|water-rings'
JQ='def bad: (.command? // "") | test("'"$PAT"'");
    (if .hooks then .hooks |= (with_entries(.value |= (map(.hooks |= map(select(bad | not))) | map(select((.hooks | length) > 0)))) | with_entries(select((.value | length) > 0))) else . end)
    | (if ((.statusLine.command? // "") | test("voidforge-statusline")) then del(.statusLine) else . end)'
[ $apply -eq 1 ] && mode=APPLY || mode="DRY-RUN (pass --apply to change files)"
echo "unhook-v23: $mode"
fix_settings() {
  local f="$1"; [ -f "$f" ] || return 0
  grep -Eq "$PAT" "$f" || return 0
  local new; new="$(jq "$JQ" "$f" 2>/dev/null)" || { echo "  ! $f: not valid JSON, skipped"; return 0; }
  echo "  settings: $f"
  jq -r '[(.hooks // {}) | .. | objects | .command? // empty | strings | select(test("'"$PAT"'")) | capture("(?<m>'"$PAT"')").m] | group_by(.) | map("      remove \(length) hook(s): \(.[0])") | .[]' "$f"
  [ -n "$(jq -r '.statusLine.command? // empty' "$f" | grep voidforge-statusline)" ] && echo "      remove statusLine (voidforge-statusline)"
  if [ $apply -eq 1 ]; then cp "$f" "$f.v23.bak" && printf '%s\n' "$new" > "$f" && echo "      done (backup: $f.v23.bak)"; fi
}
[ $user -eq 1 ] && for s in "$HOME/.claude/settings.json" "$HOME/.claude/settings.local.json"; do fix_settings "$s"; done
for d in "${dirs[@]}"; do
  [ "$(cd "$d" && pwd)" = "$R" ] && continue
  hit=0; for s in "$d/.claude/settings.json" "$d/.claude/settings.local.json"; do
    [ -f "$s" ] && grep -Eq "$PAT" "$s" && { [ $hit -eq 0 ] && echo "$d"; hit=1; fix_settings "$s"; }
  done
  [ $files -eq 1 ] || continue
  [ -d "$d/.claude/agents" ] || [ -d "$d/scripts/surfer-gate" ] || continue
  [ $hit -eq 0 ] && echo "$d"
  same=0; diff=0; emptied=""
  for rel in $(cd "$V23" && find .claude/agents .claude/commands .claude/workflows docs/methods docs/patterns docs/adrs \
               scripts/surfer-gate scripts/statusline scripts/thumper HOLOCRON.md -type f 2>/dev/null); do
    [ -f "$d/$rel" ] || continue
    if cmp -s "$V23/$rel" "$d/$rel"; then same=$((same+1))
      echo "      $([ $apply -eq 1 ] && echo remove || echo 'would remove') (identical to v23): $rel"
      [ $apply -eq 1 ] && rm "$d/$rel" && emptied="$emptied
$(dirname "$d/$rel")"
    else diff=$((diff+1)); echo "      keep (modified): $rel"; fi
  done
  echo "  files: $same identical v23 file(s) $([ $apply -eq 1 ] && echo removed || echo 'would be removed'), $diff modified kept"
  # Remove only folders this run emptied (and their now-empty parents), never other empty folders.
  if [ $apply -eq 1 ]; then
    printf "$emptied" | sort -ru | while IFS= read -r p; do
      while [ -n "$p" ] && [ "$p" != "$d" ] && rmdir "$p" 2>/dev/null; do p="$(dirname "$p")"; done
    done
  fi
done
echo "Projects with a CLAUDE.md from v23 keep it; strip the VoidForge sections by hand (they are project-specific now)."

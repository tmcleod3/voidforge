#!/usr/bin/env bash
# debrief.sh — helper for /voidforge:debrief
#   fired [days]                      fired.log entries for this project (default: last 1 day)
#   save <lesson-id> <what it saved>  record a real save in ~/.voidforge/saves.log
#   add [--project] <area> <file>     append a lesson (heading "### NEW · …") with a fresh ID
#   stats                             fired/saves counts per lesson (the 30-day gate numbers)
set -u
home="${VF_HOME:-$HOME/.voidforge}"; mkdir -p "$home"
prules="${CLAUDE_RULES_DIR:-$HOME/.claude/rules}"
here="$(cd "$(dirname "$0")" && pwd)"
corpus_dir="$(cd "$here/../../rules" && pwd)"
repo=""; [ -f "$home/config" ] && repo="$(sed -n 's/^repo=//p' "$home/config" | head -1)"

globs_for() { # path globs per area; reuse the shipped rules file's frontmatter when it exists
  if [ -f "$corpus_dir/$1.md" ]; then awk 'NR==1&&/^---$/{f=1;next} f&&/^---$/{exit} f' "$corpus_dir/$1.md"
  else printf 'paths:\n  - "**/*"\n'; fi
}
ts() { date -u +%Y-%m-%dT%H:%M:%SZ; }

case "${1:-}" in
  fired)
    days="${2:-1}"; since="$(date -u -v-"${days}"d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "-${days} day" +%Y-%m-%dT%H:%M:%SZ)"
    [ -f "$home/fired.log" ] || { echo "No fired.log yet."; exit 0; }
    awk -F'\t' -v s="$since" -v p="$(pwd)" '$1 >= s && ($5 == p || index($5, p "/") == 1) { print }' "$home/fired.log"   # field 5 = cwd; this folder or below, not /proj matching /project
    echo "(entries since $since for $(pwd))" ;;
  save)
    [ $# -ge 3 ] || { echo "usage: debrief.sh save <lesson-id> <what it saved>" >&2; exit 2; }
    printf '%s\t%s\t%s\t%s\n' "$(ts)" "$2" "$(pwd)" "$3" >> "$home/saves.log"
    echo "Recorded save for $2." ;;
  add)
    shift; scope=personal; [ "${1:-}" = "--project" ] && { scope=project; shift; }
    area="${1:-}"; src="${2:-}"
    case "$area" in deploy|host|data|auth|tests-ci|ai|general) ;; *) echo "area must be one of: deploy host data auth tests-ci ai general" >&2; exit 2 ;; esac
    [ -f "$src" ] && grep -q '^### ' < "$src" || { echo "lesson file missing or has no '### ' heading" >&2; exit 2; }
    for fld in Trigger Symptom Fix Source; do grep -q "\*\*$fld:\*\*" < "$src" || { echo "lesson is missing **$fld:**" >&2; exit 2; }; done
    if [ $scope = project ]; then
      target=".claude/rules/voidforge-lessons.md"; prefix=VL
    elif [ -n "$repo" ] && [ -d "$repo/plugins/voidforge/rules" ]; then
      target="$repo/plugins/voidforge/rules/$area.md"; prefix=VF
    else
      target="$prules/voidforge-personal-$area.md"; prefix=VP
    fi
    mkdir -p "$(dirname "$target")"
    if [ ! -f "$target" ]; then
      { echo "---"; if [ $scope = project ]; then printf 'paths:\n  - "**/*"\n'; else globs_for "$area"; fi; echo "---"; echo
        echo "# Lessons ($scope, $area)"; } > "$target"
    fi
    # next ID: highest existing number for this prefix across the corpus and the target
    n="$(cat "$corpus_dir"/*.md "$prules"/voidforge-personal-*.md "$target" 2>/dev/null | grep -oE "^### $prefix-[0-9]+" | grep -oE '[0-9]+$' | sort -n | tail -1)"
    id="$(printf '%s-%02d' "$prefix" $(( 10#${n:-0} + 1 )))"
    head1="$(grep -m1 '^### ' < "$src")"   # < : a name like -v.md is not an option
    case "$head1" in "### "*" · "*) ;; *) echo "debrief: $src needs a heading like '### NEW · <title>' (first '### ' line was: ${head1:-none})" >&2; exit 2 ;; esac
    { echo; sed "1,/^### /s/^### [^·]*·/### $id ·/" < "$src"; } >> "$target"
    echo "Added $id to $target" ;;
  stats)
    echo "fired (by lesson):"; [ -f "$home/fired.log" ] && cut -f3 "$home/fired.log" | sort | uniq -c | sort -rn
    echo "saves (by lesson):"; [ -f "$home/saves.log" ] && cut -f2 "$home/saves.log" | sort | uniq -c | sort -rn
    echo "(G-* ids are guard rules with no field-report lesson behind them.)"
    echo "total saves: $( [ -f "$home/saves.log" ] && wc -l < "$home/saves.log" | tr -d ' ' || echo 0)" ;;
  *) sed -n '2,7p' "$0"; exit 2 ;;
esac

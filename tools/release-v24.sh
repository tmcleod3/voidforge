#!/usr/bin/env bash
# release-v24.sh — the outward-facing steps of the v24 cut-over. Prints by default; --run executes.
# Each step is public and hard to undo, so run it deliberately, once.
set -u
run=0; [ "${1:-}" = "--run" ] && run=1
step() { echo "\$ $*"; [ $run -eq 1 ] && { "$@" || { echo "failed: $*"; exit 1; }; }; }
echo "# 1. Push the branch and the archive tag"
step git push origin v24-field-manual
step git push origin v23-final
echo "# 2. Deprecate the npm packages (points users to the plugin). Only after v24 is on main:"
echo "#    the deprecation message sends people to marketplace add, which reads main."
if [ $run -eq 1 ]; then
  git fetch -q origin main && git cat-file -e origin/main:.claude-plugin/marketplace.json 2>/dev/null \
    || { echo "refusing: origin/main has no .claude-plugin/marketplace.json yet. Merge v24 to main first."; exit 1; }
fi
step npm deprecate voidforge-build "VoidForge v24 is a Claude Code plugin: claude plugin marketplace add tmcleod3/voidforge"
step npm deprecate voidforge-build-methodology "VoidForge v24 is a Claude Code plugin: claude plugin marketplace add tmcleod3/voidforge"
echo "# 3. Close v23 friction issues with one pointer comment (review the list first: tools/release-v24.sh --list-issues)"
if [ "${1:-}" = "--list-issues" ]; then gh issue list --state open --limit 100 --json number,title -q '.[] | "#\(.number) \(.title)"'; fi
echo "#    for n in <numbers>; do gh issue close \$n -c 'Closed by the v24 rebuild: the subsystem this reports on was removed. Lessons were distilled into plugins/voidforge/rules/.'; done"
[ $run -eq 1 ] || echo "(dry run — nothing executed; pass --run to execute steps 1-2)"

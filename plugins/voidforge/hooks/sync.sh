#!/usr/bin/env bash
# SessionStart: if the user ran /voidforge:setup, keep the rules/vf-check links pointed at the
# currently installed plugin version (plugin updates move CLAUDE_PLUGIN_ROOT). Silent, fail-open.
trap 'exit 0' ERR
[ -f "${VF_HOME:-$HOME/.voidforge}/installed" ] || exit 0
err="$(bash "$(dirname "$0")/../bin/vf-install" --quiet 2>&1 >/dev/null)" && exit 0
# Say so once, briefly: a stale or blocked link means lessons silently stop loading.
command -v jq >/dev/null 2>&1 || { printf 'VoidForge setup needs attention: %s\n' "$err"; exit 0; }
jq -cn --arg m "VoidForge setup needs attention (tell the user, one line): $err" \
  '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$m}}'
exit 0

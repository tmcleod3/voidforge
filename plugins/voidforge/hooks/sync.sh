#!/usr/bin/env bash
# SessionStart: if the user ran /voidforge:setup, keep the rules/vf-check links pointed at the
# currently installed plugin version (plugin updates move CLAUDE_PLUGIN_ROOT). Silent, fail-open.
trap 'exit 0' ERR
[ -f "${VF_HOME:-$HOME/.voidforge}/installed" ] || exit 0
bash "$(dirname "$0")/../bin/vf-install" --quiet >/dev/null 2>&1
exit 0

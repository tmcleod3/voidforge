#!/usr/bin/env bash
# Stop hook: while a mission is active, the session may not stop until `vf-mission run <M>`
# prints PASS or the mission is BLOCKED. Deterministic: it runs the checks itself.
# Gives up after 3 blocked stops at the same commit (no progress), so it can't loop forever.
trap 'exit 0' ERR
input="$(cat)"
dir="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"; [ -n "$dir" ] && cd "$dir" 2>/dev/null
[ -f .voidforge/campaign/active ] || exit 0
m="$(cat .voidforge/campaign/active)"; [ -n "$m" ] || exit 0
vm="$(dirname "$0")/../bin/vf-mission"
if grep -q "^$m	pending	" .voidforge/campaign/blocked 2>/dev/null; then
  jq -cn --arg m "$m" '{systemMessage:("VoidForge: " + $m + " is BLOCKED pending your acknowledgement. Run: vf-mission ack " + $m)}'
  exit 0
fi
out="$(bash "$vm" run "$m" 2>&1)" && exit 0      # PASS clears the active mission
head="$(git rev-parse --short HEAD 2>/dev/null || echo none)"
cf=.voidforge/campaign/stop-blocks; prev="$(cat "$cf" 2>/dev/null || true)"
n=1; [ "${prev%% *}" = "$head" ] && n=$(( ${prev##* } + 1 ))
if [ "$n" -gt 3 ]; then
  rm -f "$cf"
  jq -cn --arg m "$m" --arg o "$out" '{systemMessage:("VoidForge: " + $m + " still failing after 3 attempts with no new commit; letting the session stop. It is NOT done.\n" + $o)}'
  exit 0
fi
echo "$head $n" > "$cf"
jq -cn --arg m "$m" --arg o "$out" '{decision:"block", reason:("Mission " + $m + " is not done (checked by vf-mission, attempt " + "'"$n"'/3 at this commit):\n" + $o + "\nKeep working: make the done_when commands pass and commit. If it truly cannot be built here, run `vf-mission block " + $m + " \"<why>\"` and tell the user to run `vf-mission ack " + $m + "` in their own terminal. Do not edit done_when or the approved file.")}'
exit 0

#!/usr/bin/env bash
# SessionStart / UserPromptSubmit / SessionEnd: the session's call sign. Only when switched on
# (`callsign.sh on`); otherwise it exits at once. Fail-open: never blocks a session.
trap 'exit 0' ERR
home="${VF_HOME:-$HOME/.voidforge}"; [ -f "$home/callsign.conf" ] || exit 0
in="$(cat)"; ev="$(printf '%s' "$in" | jq -r '.hook_event_name // empty')"; sid="$(printf '%s' "$in" | jq -r '.session_id // empty')"
case "$sid" in ''|*[!A-Za-z0-9_-]*) exit 0 ;; esac
cs="$(cd "$(dirname "$0")/../skills/cast" && pwd)/callsign.sh"
case "$ev" in
  SessionStart)
    n="$(bash "$cs" claim --session "$sid" 2>"$home/callsign.err")" || exit 0
    warn="$(cat "$home/callsign.err" 2>/dev/null)"
    [ -n "${VF_HERDR_SPACE_ID:-}" ] && bash "$cs" herdr "$VF_HERDR_SPACE_ID" "$n" >/dev/null 2>&1
    note="Your call sign for this session is $n (VoidForge cast). Use it when you speak of your own work (\"$n: done.\"); messages and scripts keep using addresses. Tell the user once that /rename $n sets the session title. Another free roster name: bash \"$cs\" claim NAME --session $sid. ${warn}"
    jq -cn --arg n "$note" --arg m "Call sign: $n" '{systemMessage:$m, hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$n}}' ;;
  UserPromptSubmit) bash "$cs" renew --session "$sid" >/dev/null 2>&1 ;;
  SessionEnd) bash "$cs" free --session "$sid" >/dev/null 2>&1 ;;
esac
exit 0

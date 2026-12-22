#!/usr/bin/env bash
# PreToolUse(Write|Edit|MultiEdit|Bash): ask before anything other than vf-mission WRITES the
# approved exam hashes, the ledger, the block list or the active-mission marker. Reads pass. Stateless, fail-open.
trap 'exit 0' ERR
in="$(cat)"
tool="$(printf '%s' "$in" | jq -r '.tool_name // empty' 2>/dev/null)"
s="$(printf '%s' "$in" | jq -r '[.tool_input.file_path, .tool_input.command] | map(select(. != null)) | join(" ")' 2>/dev/null)"
ask() { jq -cn --arg r "$1" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"ask",permissionDecisionReason:$r}}'; exit 0; }
# The human-only steps: approve, ack and pause belong in the human's own terminal. A pty wrapper
# (script, expect, unbuffer) would let the agent fake the terminal, so ask whatever the wrapping.
if printf '%s' "$s" | grep -Eq 'vf-mission([^;&|]*)[[:space:]](approve|ack|pause)([[:space:]]|$)'; then
  ask "VoidForge campaign: approve, ack and pause are the human's decisions. Allow only if you typed this request yourself."
fi
case "$s" in
  *campaign/approved*|*campaign/ledger.jsonl*|*campaign/blocked*|*campaign/active*) ;;
  *voidforge/campaign*|*"cd .voidforge"*|*"cd campaign"*) case "$s" in *approved*|*ledger*|*blocked*|*active*) ;; *) exit 0 ;; esac ;;
  *) exit 0 ;;
esac
if [ -n "$(printf '%s' "$in" | jq -r '.tool_input.command // empty' 2>/dev/null)" ]; then
  # Bash: only write-shaped commands. A bare vf-mission call is the sanctioned writer.
  w="$(printf '%s' "$s" | sed -E 's/[0-9]*>&[0-9]+//g; s#[0-9]*>>?[[:space:]]*/dev/null##g')"   # 2>/dev/null is not a write
  printf '%s' "$w" | grep -Eq '>|tee[[:space:]]|sed[[:space:]]+-i|perl[[:space:]]+-[a-z]*i|cp[[:space:]]|mv[[:space:]]|rm[[:space:]]|truncate|dd[[:space:]]|python|node[[:space:]]+-e|ruby[[:space:]]+-e|git[[:space:]].*(checkout|restore|stash|reset)|(^|[^a-z])ln[[:space:]]|install[[:space:]]|sponge' || exit 0
  if printf '%s' "$s" | grep -Eq '^(bash[[:space:]]+)?[^[:space:];&|]*vf-mission[[:space:]]' &&
     ! printf '%s' "$s" | grep -Eq '[;&|>`]|\$\('; then exit 0; fi
fi
: "$tool"
ask "VoidForge campaign: this writes the approved done_when hashes, the ledger, the block list or the active-mission marker directly. Only vf-mission should write these, and approval needs a human terminal. Approve only if you are changing the exam yourself."

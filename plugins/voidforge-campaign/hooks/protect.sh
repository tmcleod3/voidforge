#!/usr/bin/env bash
# PreToolUse(Write|Edit|MultiEdit|Bash): ask before anything other than vf-mission WRITES the
# approved exam hashes, the ledger or the block list. Reads pass. Stateless, fail-open.
trap 'exit 0' ERR
in="$(cat)"
tool="$(printf '%s' "$in" | jq -r '.tool_name // empty' 2>/dev/null)"
s="$(printf '%s' "$in" | jq -r '[.tool_input.file_path, .tool_input.command] | map(select(. != null)) | join(" ")' 2>/dev/null)"
case "$s" in
  *.voidforge/campaign/approved*|*.voidforge/campaign/ledger.jsonl*|*.voidforge/campaign/blocked*) ;;
  *) exit 0 ;;
esac
if [ -n "$(printf '%s' "$in" | jq -r '.tool_input.command // empty' 2>/dev/null)" ]; then
  # Bash: only write-shaped commands. A bare vf-mission call is the sanctioned writer.
  printf '%s' "$s" | grep -Eq '>|tee[[:space:]]|sed[[:space:]]+-i|perl[[:space:]]+-[a-z]*i|cp[[:space:]]|mv[[:space:]]|rm[[:space:]]|truncate|dd[[:space:]]|python|node[[:space:]]+-e|ruby[[:space:]]+-e' || exit 0
  if printf '%s' "$s" | grep -Eq '^(bash[[:space:]]+)?[^[:space:];&|]*vf-mission[[:space:]]' &&
     ! printf '%s' "$s" | grep -Eq '[;&|>]'; then exit 0; fi
fi
: "$tool"
jq -cn '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"ask",permissionDecisionReason:"VoidForge campaign: this writes the approved done_when hashes, the ledger or the block list directly. Only vf-mission should write these, and approval needs a human terminal. Approve only if you are changing the exam yourself."}}'
exit 0

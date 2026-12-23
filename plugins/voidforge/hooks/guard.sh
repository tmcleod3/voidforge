#!/usr/bin/env bash
# VoidForge guard: PreToolUse(Bash). Returns permissionDecision "ask" for a short list of
# data-loss commands, naming the lesson. Stateless. Fails open: any error -> exit 0, no output.
# Hard rules: stays under 80 lines, no state files, never "deny", never blocks on its own failure.
# No in-command escape hatch on purpose: the model must not be able to skip the human prompt.
trap 'exit 0' ERR
command -v jq >/dev/null 2>&1 || exit 0
cmd="$(jq -r '.tool_input.command // empty' 2>/dev/null)" || exit 0
[ -n "$cmd" ] || exit 0
flat="$(printf '%s' "$cmd" | tr '\n' ' ' | sed 's/\\ / /g')"
has() { printf '%s' "$flat" | grep -Eqi -- "$1"; }   # case-insensitive: SQL
hasc() { printf '%s' "$flat" | grep -Eq -- "$1"; }   # case-sensitive: flags (-f vs -F, -n vs -N)

reason=""; lesson=""
# VF-01, VF-22, VF-51: judged per command by vf_rsync_risky and vf_proc_risk (checks/lib.sh), which list their limits.
. "$(dirname "$0")/../checks/lib.sh" 2>/dev/null || exit 0
case "$cmd" in *pkill*|*docker*) pr="$(vf_proc_risk "$cmd")" || pr="";; *) pr="";; esac
lines="${cmd//\\$'\n'/ }"   # newline-separated commands stay apart for the per-command checks below
rmr=0   # VF-14: a recursive rm (not quoted text) and a data/system path in the same command (split at ; & | newline)
[[ $cmd == *rm* ]] && printf '%s\n' "$lines" | sed 's/\\ / /g' | awk '{gsub(/[;&|]/,"\n"); print}' |
  grep -E -- '(^|[[:space:]/(`])rm([[:space:]]+[^[:space:]]+)*[[:space:]]+(-[a-zA-Z]*[rR][a-zA-Z]*|--recursive)([[:space:]]|$)' |
  grep -Eqi -- '(^|[[:space:]/(`])rm[[:space:]].*([[:space:]]["'"'"']?/["'"'"']?([[:space:]]|$|\*)|[[:space:]]["'"'"']?~/?["'"'"']?([[:space:]]|$)|\$\{?HOME\}?/?["'"'"']?([[:space:]]|$)|/var/lib|/srv/|/etc/|/opt/|uploads|avatars|backups?([/[:space:]]|$)|/data([/[:space:]]|$)|[[:space:]]data/?([[:space:]]|$)|media/|pgdata|\.git([[:space:]]|$))' && rmr=1
if [[ $cmd == *rsync* ]] && vf_rsync_risky "$cmd"; then
  lesson=VF-01; reason="rsync --delete excludes no runtime-content folder (uploads, avatars, media, storage, data, .env), so files that exist only on the server get deleted. Exclude them, use a filter file, or run with --dry-run --itemize-changes first."
elif [ "$rmr" = 1 ]; then
  lesson=VF-14; reason="Recursive delete on a data or system path. Check for consumers first: grep -rl '<path>' /etc/systemd/system /etc/nginx; stat the owner; confirm a backup exists."
elif ! has '^[[:space:]]*(grep|rg|ag|git[[:space:]]+grep)[[:space:]]' && { has '(^|[^a-z_])(drop[[:space:]]+(table|database|schema)|truncate[[:space:]]+(table[[:space:]]+)?[a-z_"])' ||
     has 'delete[[:space:]]+from[[:space:]]+[a-z_."]+[[:space:]]*(;|"|'"'"'|$)' ||
     has 'prisma[[:space:]]+migrate[[:space:]]+reset|db[[:space:]]+reset|dropdb[[:space:]]'; }; then
  lesson=VF-28; reason="Destructive SQL (DROP/TRUNCATE/unscoped DELETE/reset). Snapshot first (pg_dump -t), SELECT the WHERE scope, run in a transaction."
elif hasc 'git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+push([[:space:]][^;&|]*)?[[:space:]](--force|-[a-zA-Z]*f[a-zA-Z]*|\+[a-z0-9_/.-]+)([[:space:]]|$)' && ! has '--force-with-lease'; then
  lesson=G-PUSH;   # guard rule with no field-report lesson behind it (G-*, not VF-*)
  reason="git push --force can discard remote commits. Prefer --force-with-lease, and confirm the branch with git branch --show-current."
elif [ "$pr" = pkill-trailing ]; then   # vf_proc_risk (checks/lib.sh) judges each command; limits listed there
  lesson=VF-22; reason="On macOS, pkill reads every word after the pattern as one more pattern, so a trailing option (-n) or a second word matches unrelated processes. Put every option before the pattern, or better, kill the PID you started (cmd & P=\$!; kill \$P)."
elif [ "$pr" = pkill-self ]; then
  lesson=VF-22; reason="pkill -f can match this shell's own command line and kill it mid-run. Use a pidfile (pkill -F) or the bracket trick: pkill -f '[s]erver.js'."
elif has 'docker[[:space:]]+(volume[[:space:]]+(rm|prune)|system[[:space:]]+prune[^|;&]*--volumes|compose[[:space:]].*down[^|;&]*(-v|--volumes))'; then
  lesson=VF-28; reason="This removes Docker volumes, which often hold the only copy of a database. Back up first."
elif [ "$pr" = prune-all ]; then
  lesson=VF-51; reason="prune -a removes every image no container uses, including tagged rollback images. Keep the N newest rollback tags explicitly and prune only dangling layers and build cache."
elif printf '%s\n' "$lines" | grep -Eq -- '(fuser[^|;&]*[[:space:]]-[a-zA-Z]*k|kill[^|;&]*\$\(lsof[^)]*[[:space:]]-[a-zA-Z]*t)'; then
  lesson=VF-05; reason="Killing the port directly races the process manager, which restarts the OLD build. Reload through pm2/systemctl/docker compose instead."
fi
[ -n "$lesson" ] || exit 0

home="${VF_HOME:-$HOME/.voidforge}"
{ mkdir -p "$home" && printf '%s\thook\t%s\tguard\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  "$lesson" "$(pwd)" "$(printf '%s' "$flat" | cut -c1-160)" >> "$home/fired.log"; } 2>/dev/null || true   # a log failure never loses the prompt

jq -cn --arg r "VoidForge $lesson: $reason (Approve only if this is intended.)" \
  '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"ask",permissionDecisionReason:$r}}'
exit 0

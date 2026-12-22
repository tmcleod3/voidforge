#!/usr/bin/env bash
# InstructionsLoaded: log when a VoidForge rules file loads because a matching file was touched.
# This is the "a lesson was put in front of the agent" count for the 30-day gate. Fail-open, silent.
trap 'exit 0' ERR
in="$(cat)"
f="$(printf '%s' "$in" | jq -r '.file_path // empty')"
case "$(basename "$f")" in voidforge-*.md) ;; *) exit 0 ;; esac
why="$(printf '%s' "$in" | jq -r '.load_reason // empty')"; trig="$(printf '%s' "$in" | jq -r '.trigger_file_path // empty')"
home="${VF_HOME:-$HOME/.voidforge}"; mkdir -p "$home"
printf '%s\trule\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(basename "$f" .md)" "$why" "$(pwd)" "$trig" >> "$home/fired.log"
exit 0

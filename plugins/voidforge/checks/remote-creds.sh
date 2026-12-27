#!/usr/bin/env bash
# about: VF-06 — no credentials embedded in git remote URLs
# usage: remote-creds.sh [--dir DIR | DIR]
. "$(dirname "$0")/lib.sh"
[ "${1:-}" = "--dir" ] && shift
d="${1:-.}"
vf_named remote-creds "$d" folder || exit 1
command -v git >/dev/null || { vf_skip remote-creds "git not installed"; exit 2; }
export LC_ALL=C   # git's messages in English
if ! err="$(git -C "$d" rev-parse --is-inside-work-tree 2>&1 >/dev/null)"; then
  # "not a git repository (or any ...)" is an answer, unless a .git that git cannot use is here or above.
  case "$err" in *"fatal: not a git repository (or any"*)
    p="$(cd -- "$d" 2>/dev/null && pwd -P)"
    while [ -n "$p" ] && [ ! -e "$p/.git/config" ] && { [ ! -d "$p/.git" ] || [ -x "$p/.git" ]; }; do p="${p%/*}"; done
    [ -n "$p" ] || { vf_skip remote-creds "$d is not a git repo"; exit 2; } ;;
  esac
  vf_fail remote-creds "remote URLs not checked: $(vf_clean "$(printf '%s\n' "$err" | grep -m1 '^fatal:' || printf '%s' "$err")")"; exit 1
fi
urls="$(git -C "$d" config --get-regexp '^remote\..*\.(url|pushurl)$' 2>&1)"; rc=$?   # 1: there are none
[ $rc -le 1 ] || { vf_fail remote-creds "remote URLs not checked: git config failed (exit $rc)"; exit 1; }
hits="$(printf '%s\n' "$urls" | grep -E '://[^/@[:space:]]+:[^/@[:space:]]+@|://[^/@:[:space:]]{20,}@' || true)"
if [ -n "$hits" ]; then
  while IFS= read -r h; do
    name="${h%% *}"
    vf_fail remote-creds "$d: $name embeds a credential (value hidden)"
    vf_fired VF-06 remote-creds "$name"
  done <<< "$hits"
  exit 1
fi
vf_pass remote-creds "no credentials in remote URLs"

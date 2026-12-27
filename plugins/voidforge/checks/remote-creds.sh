#!/usr/bin/env bash
# about: VF-06 — no credentials embedded in git remote URLs
# usage: remote-creds.sh [--dir DIR | DIR]
. "$(dirname "$0")/lib.sh"
[ "${1:-}" = "--dir" ] && shift
d="${1:-.}"
vf_named remote-creds "$d" folder || exit 1
git -C "$d" rev-parse --is-inside-work-tree >/dev/null 2>&1 || { vf_skip remote-creds "$d is not a git repo"; exit 2; }
hits="$(git -C "$d" config --get-regexp '^remote\..*\.(url|pushurl)$' 2>/dev/null | grep -E '://[^/@[:space:]]+:[^/@[:space:]]+@|://[^/@:[:space:]]{20,}@' || true)"
if [ -n "$hits" ]; then
  while IFS= read -r h; do
    name="${h%% *}"
    vf_fail remote-creds "$d: $name embeds a credential (value hidden)"
    vf_fired VF-06 remote-creds "$name"
  done <<< "$hits"
  exit 1
fi
vf_pass remote-creds "no credentials in remote URLs"

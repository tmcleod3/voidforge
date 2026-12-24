#!/usr/bin/env bash
# about: VF-10 — code reading .git/refs/heads/* must also handle packed-refs
# usage: git-sha.sh [--dir DIR | DIR]
. "$(dirname "$0")/lib.sh"
[ "${1:-}" = "--dir" ] && shift
d="${1:-.}"; [ "$d" = / ] || d="${d%/}"
[ -d "$d" ] || { vf_skip git-sha "no dir $d"; exit 2; }
list() { # NUL-separated paths relative to $d, so quoted, non-ASCII and newline names arrive intact
  if git -C "$d" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "$d" grep -lz --untracked -E "refs/heads/|\.git/HEAD" -- ':!*.md' ':!*.lock' ':!*lock.json' ':!*.yml' ':!*.yaml' ':!.github/' 2>/dev/null
  else
    grep -rlE --null "refs/heads/|\.git/HEAD" "$d" --exclude-dir=node_modules --exclude-dir=.git --exclude='*.md' --exclude='*.yml' --exclude='*.yaml' --exclude-dir=.github 2>/dev/null |
      while IFS= read -r -d '' f; do printf '%s\0' "${f#"$d"/}"; done
  fi
}
bad=0
while IFS= read -r -d '' rel; do
  [ -n "$rel" ] || continue
  f="$d/$rel"
  [ -r "$f" ] || { vf_fail git-sha "$rel listed but unreadable"; bad=1; continue; }
  # Only flag files that *read* ref files (fs read / cat / open), and lack a packed-refs or rev-parse path.
  grep -Eq "readFile|readFileSync|open\(|cat[[:space:]]|read_text|File\.read|fs\.|ioutil|os\.ReadFile" "$f" 2>/dev/null || continue
  grep -Eq "packed-refs|rev-parse" "$f" 2>/dev/null && continue
  vf_fail git-sha "$rel reads git ref files without a packed-refs/rev-parse fallback"
  vf_fired VF-10 git-sha "$rel"; bad=1
done < <(list)
[ $bad -eq 0 ] && vf_pass git-sha "no fragile git ref reads"
exit $bad

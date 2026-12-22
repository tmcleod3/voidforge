#!/usr/bin/env bash
# about: VF-10 — code reading .git/refs/heads/* must also handle packed-refs
# usage: git-sha.sh [--dir DIR | DIR]
. "$(dirname "$0")/lib.sh"
[ "${1:-}" = "--dir" ] && shift
d="${1:-.}"; [ "$d" = / ] || d="${d%/}"
[ -d "$d" ] || { vf_skip git-sha "no dir $d"; exit 2; }
if git -C "$d" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  list="$(git -C "$d" grep -lE "refs/heads/|\.git/HEAD" -- ':!*.md' ':!*.lock' ':!*lock.json' ':!*.yml' ':!*.yaml' ':!.github/' 2>/dev/null || true)"
else
  list="$(grep -rlE "refs/heads/|\.git/HEAD" "$d" --exclude-dir=node_modules --exclude-dir=.git --exclude='*.md' --exclude='*.yml' --exclude='*.yaml' --exclude-dir=.github 2>/dev/null | sed "s|^$d/||" || true)"
fi
bad=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  f="$d/$rel"
  [ -r "$f" ] || { vf_fail git-sha "$rel listed but unreadable"; bad=1; continue; }
  # Only flag files that *read* ref files (fs read / cat / open), and lack a packed-refs or rev-parse path.
  grep -Eq "readFile|readFileSync|open\(|cat[[:space:]]|read_text|File\.read|fs\.|ioutil|os\.ReadFile" "$f" 2>/dev/null || continue
  grep -Eq "packed-refs|rev-parse" "$f" 2>/dev/null && continue
  vf_fail git-sha "$rel reads git ref files without a packed-refs/rev-parse fallback"
  vf_fired VF-10 git-sha "$rel"; bad=1
done <<EOF
$list
EOF
[ $bad -eq 0 ] && vf_pass git-sha "no fragile git ref reads"
exit $bad

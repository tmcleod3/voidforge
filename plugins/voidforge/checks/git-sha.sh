#!/usr/bin/env bash
# about: VF-10 — code reading .git/refs/heads/* must also handle packed-refs
# usage: git-sha.sh [--dir DIR | DIR]
. "$(dirname "$0")/lib.sh"
[ "${1:-}" = "--dir" ] && shift
d="${1:-.}"; [ "$d" = / ] || d="${d%/}"
case "$d" in -*) d="./$d" ;; esac   # a dir named -x is not an option
vf_named git-sha "$d" folder || exit 1
export LC_ALL=C   # bytes: no locale rejects a line or a name
pat='refs/heads/|\.git/HEAD'
w="$(mktemp -d "${TMPDIR:-/tmp}/vf-gitsha.XXXXXX")" || { vf_fail git-sha "no temp dir; nothing scanned"; exit 1; }
trap 'rm -rf "$w"' EXIT
bad=0
# Candidates, NUL-separated and relative to $d. A git or grep that fails never ends in PASS.
if git -C "$d" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  ex=(':!*.md' ':!*.lock' ':!*lock.json' ':!*.yml' ':!*.yaml' ':!.github/')
  # submodule.recurse=true would make git grep refuse its options; the error used to be hidden.
  git -C "$d" -c submodule.recurse=false grep -lz -E "$pat" -- "${ex[@]}" > "$w/l" 2> "$w/e"; rc=$?
  # Exit 0/1 is not enough: a tracked file git cannot read is dropped with only an "error:" line.
  # "warning:" lines (an unreadable ~/.config/git, say) are harmless and do not fail the check.
  if [ $rc -gt 1 ] || grep -Eq '^(error|fatal):' "$w/e"; then
    vf_fail git-sha "git grep failed (exit $rc); not everything was scanned: $(vf_clean "$(grep -Em1 '^(error|fatal):' "$w/e" || head -1 "$w/e")")"; exit 1
  fi
  git -C "$d" ls-files -z --others --exclude-standard -- "${ex[@]}" > "$w/u" 2> "$w/e" ||
    { vf_fail git-sha "git ls-files failed; untracked files not scanned: $(head -1 "$w/e")"; exit 1; }
  vf_unlisted git-sha "$w/e" "$d" && bad=1   # git exits 0 when it cannot open a folder
  git -C "$d" ls-files -z --stage -- "${ex[@]}" | while IFS= read -r -d '' u; do   # git grep passes over symlinks
    case "$u" in 120000\ *) printf '%s\0' "${u#*$'\t'}" ;; esac; done >> "$w/u"
else   # "$d/": BSD grep does not follow a symlink that is named without the slash
  grep -rlE --null -D skip --exclude-dir=node_modules --exclude-dir=.git --exclude='*.md' --exclude='*.yml' \
    --exclude='*.yaml' --exclude-dir=.github -e "$pat" -- "$d/" > "$w/g" 2> "$w/e"; rc=$?
  [ $rc -le 1 ] || { vf_fail git-sha "some files under $(vf_clean "$d") could not be read: $(head -1 "$w/e")"; bad=1; }
  while IFS= read -r -d '' f; do printf '%s\0' "${f#"$d"/}"; done < "$w/g" > "$w/l"
  find -H "$d" \( -name node_modules -o -name .git -o -name .github \) -prune -o -type l ! -name '*.md' ! -name '*.yml' \
    ! -name '*.yaml' -print0 2>/dev/null | while IFS= read -r -d '' f; do printf '%s\0' "${f#"$d"/}"; done > "$w/u"
fi
while IFS= read -r -d '' u; do   # untracked files and symlinks: regular files only (a FIFO would block)
  [ -f "$d/$u" ] || vf_blocked "$d/$u" || continue
  { [ ! -r "$d/$u" ] || grep -qE -- "$pat" "$d/$u"; } && printf '%s\0' "$u"
done < "$w/u" >> "$w/l"
while IFS= read -r -d '' rel; do
  [ -n "$rel" ] || continue
  f="$d/$rel"; rn="$(vf_clean "$rel")"
  [ -f "$f" ] && [ -r "$f" ] || { vf_fail git-sha "$rn listed but unreadable"; bad=1; continue; }
  # Only flag files that *read* ref files (fs read / cat / open), and lack a packed-refs or rev-parse path.
  grep -Eq -- "readFile|readFileSync|open\(|cat[[:space:]]|read_text|File\.read|fs\.|ioutil|os\.ReadFile" "$f" 2>/dev/null || continue
  grep -Eq -- "packed-refs|rev-parse" "$f" 2>/dev/null && continue
  vf_fail git-sha "$rn reads git ref files without a packed-refs/rev-parse fallback"
  vf_fired VF-10 git-sha "$rel"; bad=1
done < "$w/l"
[ $bad -eq 0 ] && vf_pass git-sha "no fragile git ref reads"
vf_left_out "$d"
exit $bad

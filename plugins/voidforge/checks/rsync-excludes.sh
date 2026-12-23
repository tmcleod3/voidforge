#!/usr/bin/env bash
# about: VF-01 — every rsync --delete in deploy scripts carries excludes
# usage: rsync-excludes.sh [--dir DIR | FILE…]
#   VF_RSYNC_REQUIRE="public/uploads data" also demands those paths appear in the excludes.
. "$(dirname "$0")/lib.sh"
files=()
if [ "${1:-}" = "--dir" ]; then
  while IFS= read -r f; do files+=("$f"); done < <(vf_scripts "${2:-.}")
else
  files=("$@")
fi
[ ${#files[@]} -gt 0 ] || { vf_skip rsync-excludes "no files to scan"; exit 2; }
RT='uploads|avatars|media|storage|data|shared|backups?|\.env|user-?content'   # folders holding runtime content
bad=0; seen=0
for f in "${files[@]}"; do
  [ -f "$f" ] || continue
  while IFS= read -r l; do
    n="${l%%:*}"; text="${l#*:}"
    case "$text" in \#*|*'# vf-allow'*) continue ;; esac
    printf '%s' "$text" | grep -Eq '(^|[^[:alnum:]_-])rsync[[:space:]]' || continue
    printf '%s' "$text" | grep -Eq -- '--delete' || continue
    seen=$((seen+1))
    if ! printf '%s' "$text" | grep -Eq -- '--exclude|--filter|-f[[:space:]]|--exclude-from|--files-from'; then
      vf_fail rsync-excludes "$f:$n rsync --delete with no --exclude/--filter"
      vf_fired VF-01 rsync-excludes "$f:$n"; bad=1; continue
    fi
    # Excluding node_modules/.git alone still deletes uploads: need a runtime-content exclude or a filter file.
    if ! printf '%s' "$text" | grep -Eq -- "--exclude-from|--files-from|[[:space:]]-F([[:space:]]|\$)|--filter[= ]+[\"']?(:|\.|merge|dir-merge)" &&
       ! printf '%s' "$text" | grep -Eq -- "(--exclude[= ]+|--filter[= ]+|-f[[:space:]]+)[\"']?([-P][[:space:]]+|protect[[:space:]]+|exclude[[:space:]]+)?([^[:space:]\"']*/)?($RT)([/\"'[:space:]]|$)"; then
      vf_fail rsync-excludes "$f:$n rsync --delete excludes no runtime-content folder ($RT)"
      vf_fired VF-01 rsync-excludes "$f:$n no runtime exclude"; bad=1; continue
    fi
    for req in ${VF_RSYNC_REQUIRE:-}; do
      printf '%s' "$text" | grep -Fq -- "$req" || {
        vf_fail rsync-excludes "$f:$n rsync --delete does not exclude '$req'"
        vf_fired VF-01 rsync-excludes "$f:$n missing $req"; bad=1; }
    done
  done < <(vf_join_lines "$f")
done
[ $bad -eq 0 ] && vf_pass rsync-excludes "$seen rsync --delete call(s), all with excludes"
exit $bad

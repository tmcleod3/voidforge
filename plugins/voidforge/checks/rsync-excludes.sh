#!/usr/bin/env bash
# about: VF-01 — every rsync --delete in deploy scripts carries excludes
# usage: rsync-excludes.sh [--dir DIR | FILE…]
#   VF_RSYNC_REQUIRE="public/uploads data" also demands those paths appear in the excludes.
. "$(dirname "$0")/lib.sh"
files=(); bad=0; dir=""
if [ "${1:-}" = "--dir" ]; then
  dir="${2:-.}"; vf_list rsync-excludes "$dir" || bad=1
else
  for f in "$@"; do if vf_named rsync-excludes "$f" file; then files+=("$f"); else bad=1; fi; done
fi
[ ${#files[@]} -gt 0 ] || [ $bad = 1 ] || { vf_skip rsync-excludes "no files to scan"; vf_left_out "$dir"; exit 2; }
seen=0
for f in "${files[@]}"; do
  [ -f "$f" ] || vf_blocked "$f" || continue
  fn="$(vf_clean "$f")"
  [ -r "$f" ] || { vf_fail rsync-excludes "$fn is not readable; not scanned"; bad=1; continue; }
  while IFS= read -r l; do
    n="${l%%:*}"; text="${l#*:}"
    case "$text" in \#*|*'# vf-allow'*) continue ;; esac
    printf '%s' "$text" | grep -Eq '(^|[^[:alnum:]_-])rsync[[:space:]]' || continue
    printf '%s' "$text" | grep -Eq -- '--del' || continue
    seen=$((seen+1))
    if vf_rsync_risky "$text"; then   # same judgement as the guard hook (lib.sh)
      vf_fail rsync-excludes "$fn:$n rsync --delete with no rule protecting a runtime-content folder ($VF_RT)"
      vf_fired VF-01 rsync-excludes "$f:$n"; bad=1; continue
    fi
    for req in ${VF_RSYNC_REQUIRE:-}; do
      printf '%s' "$text" | grep -Fq -- "$req" || {
        vf_fail rsync-excludes "$fn:$n rsync --delete does not exclude '$req'"
        vf_fired VF-01 rsync-excludes "$f:$n missing $req"; bad=1; }
    done
  done < <(vf_join_lines "$f")
done
[ $bad -eq 0 ] && vf_pass rsync-excludes "$seen rsync --delete call(s), all with excludes"
vf_left_out "$dir"
exit $bad

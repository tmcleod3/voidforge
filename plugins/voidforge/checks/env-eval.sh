#!/usr/bin/env bash
# about: VF-07 — no eval/xargs-style .env loading that mangles '$' in secrets
# usage: env-eval.sh [--dir DIR | FILE…]
. "$(dirname "$0")/lib.sh"
files=()
if [ "${1:-}" = "--dir" ]; then
  while IFS= read -r -d '' f; do files+=("$f"); done < <(vf_scripts "${2:-.}")
else
  files=("$@")
fi
[ ${#files[@]} -gt 0 ] || { vf_skip env-eval "no files to scan"; exit 2; }
pat='eval[[:space:]]+"?export|eval[^#]*\.env|export[[:space:]]+\$\((cat|grep|sed)[^)]*\.env|xargs[^|]*<[[:space:]]*[^[:space:]]*\.env|\.env[^|]*\|[[:space:]]*xargs'
bad=0
for f in "${files[@]}"; do
  [ -f "$f" ] || continue
  fn="$(vf_clean "$f")"
  [ -r "$f" ] || { vf_fail env-eval "$fn is not readable; not scanned"; bad=1; continue; }
  hits="$(grep -nE -- "$pat" "$f" 2>/dev/null | grep -v 'vf-allow' || true)"
  [ -n "$hits" ] || continue
  while IFS= read -r h; do
    vf_fail env-eval "$fn:${h%%:*} shell-expands .env values: ${h#*:}"
    vf_fired VF-07 env-eval "$f:${h%%:*}"
  done <<< "$hits"
  bad=1
done
[ $bad -eq 0 ] && vf_pass env-eval "no eval-style .env loading"
exit $bad

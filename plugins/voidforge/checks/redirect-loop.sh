#!/usr/bin/env bash
# about: VF-16 — URL resolves in ≤2 redirect hops (catches Cloudflare Flexible loops)
# usage: redirect-loop.sh URL [MAX_HOPS]
. "$(dirname "$0")/lib.sh"
url="${1:-}"; max="${2:-2}"
[ -n "$url" ] || { echo "usage: redirect-loop URL [MAX_HOPS]" >&2; exit 2; }
out="$(curl -sS -o /dev/null -L --max-redirs 10 -w '%{num_redirects} %{http_code}' --max-time 20 "$url" 2>&1)"; rc=$?
if [ $rc -eq 47 ]; then
  vf_fail redirect-loop "$url exceeded 10 redirects — redirect loop (Flexible TLS + origin HTTPS redirect?)"
  vf_fired VF-16 redirect-loop "$url loop"; exit 1
fi
[ $rc -eq 0 ] || { vf_fail redirect-loop "$url: curl error $rc: $out"; exit 1; }
hops="${out%% *}"; code="${out#* }"
if [ "$hops" -gt "$max" ]; then
  vf_fail redirect-loop "$url took $hops redirects (max $max), final $code"
  vf_fired VF-16 redirect-loop "$url $hops hops"; exit 1
fi
vf_pass redirect-loop "$url → $hops redirect(s), final $code"

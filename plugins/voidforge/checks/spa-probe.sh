#!/usr/bin/env bash
# about: VF-02 — a health/API path returns non-HTML content (and matches a body regex)
# usage: spa-probe.sh BASE_URL PATH [BODY_REGEX]
#   e.g. spa-probe.sh https://app.example.com /api/health '"ok":true'
# Fails if the path serves text/html (the SPA catch-all), a non-2xx status, or a body that
# doesn't match. Also reports whether an obviously bogus path returns 200 (catch-all present).
. "$(dirname "$0")/lib.sh"
base="${1:-}"; path="${2:-}"; re="${3:-}"
[ -n "$base" ] && [ -n "$path" ] || { echo "usage: spa-probe BASE_URL PATH [BODY_REGEX]" >&2; exit 2; }
base="${base%/}"
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
meta="$(curl -sS -o "$tmp" -w '%{http_code} %{content_type}' --max-time 15 "$base$path" 2>&1)" || {
  vf_fail spa-probe "$base$path unreachable: $meta"; vf_fired VF-02 spa-probe "$base$path unreachable"; exit 1; }
code="${meta%% *}"; ctype="${meta#* }"
bogus="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 15 "$base/__vf_probe_$$_nonexistent" 2>/dev/null || echo 000)"
[ "$bogus" = "200" ] && echo "note  spa-probe       catch-all detected: a nonexistent path returns 200"
fail() { vf_fail spa-probe "$1"; vf_fired VF-02 spa-probe "$1"; exit 1; }
case "$code" in 2??) ;; *) fail "$base$path returned HTTP $code" ;; esac
case "$ctype" in *text/html*) fail "$base$path served text/html (SPA fallback?) instead of the endpoint" ;; esac
if [ -n "$re" ] && ! grep -Eq -- "$re" "$tmp"; then
  fail "$base$path body does not match /$re/"
fi
vf_pass spa-probe "$base$path → $code $ctype${re:+, body matches}"

#!/usr/bin/env bash
# callsign.sh: one cast character per session, never in use twice at once. Opt-in.
#   on [GIT-URL]   switch on; with a URL the register is shared through that git repo
#   off | status | list
#   claim [NAME] --session ID   take NAME (or a free name) for a session; prints the name
#   renew --session ID          a sign of life for the session's name
#   free  (--session ID | NAME) release a name
#   hold  NAME                  keep a name for a long-lived job; never expires
#   herdr SPACE-ID [NAME]       rename that Herdr space to the session's name (optional)
# A claim is the file claims/<Name>. It expires after VF_CALLSIGN_TTL seconds (24 h) without renew.
set -u
home="${VF_HOME:-$HOME/.voidforge}"; conf="$home/callsign.conf"
roster="${VF_CALLSIGN_ROSTER:-$(cd "$(dirname "$0")" && pwd)/roster.md}"
ttl="${VF_CALLSIGN_TTL:-86400}"; reserved="${VF_CALLSIGN_RESERVED:-Stark}"
export GIT_TERMINAL_PROMPT=0
die() { printf 'callsign: %s\n' "$1" >&2; exit "${2:-1}"; }
now() { date +%s; }
remote() { [ -f "$conf" ] && sed -n 's/^remote=//p' "$conf" | head -1; }
reg() { if [ -n "$(remote)" ]; then printf '%s' "$home/callsign-register"; else printf '%s' "$home/callsigns"; fi; }
file() { printf '%s/claims/%s' "$(reg)" "$(printf '%s' "$1" | tr ' ' _)"; }
clean() { tr ',' '\n' | sed 's/ *(.*//; s/ *—.*//; s/ *\/.*//; s/^ *//; s/ *$//'; }
leads() { sed -n 's/^Leads*: //p' "$roster" | clean; }
names() { { sed -n 's/^- \([^:]*\):.*/\1/p' "$roster" | clean; leads; } | awk 'NF && !seen[$0]++'; }
canon() { # the roster's spelling of a name; a lead also answers to its last word ("Seldon")
  local n; n="$(names | awk -v w="$1" 'tolower($0)==tolower(w){print; exit}')"
  [ -n "$n" ] || n="$(leads | awk -v w="$1" '{k=$NF} tolower(k)==tolower(w){print; exit}')"; printf '%s' "$n"; }
field() { [ -f "$1" ] && sed -n "s/^$2=//p" "$1" | head -1; }
live() { # live FILE: the claim exists and has not expired
  [ -f "$1" ] || return 1; local s; s="$(field "$1" session)"; [ "$s" = hold ] && return 0
  local seen; seen="$(field "$1" seen)"; case "$seen" in ''|*[!0-9]*) return 1 ;; esac
  [ $(( $(now) - seen )) -lt "$ttl" ]; }
mine() { # name held by session $1, if any
  local f; for f in "$(reg)"/claims/*; do case "$f" in *.tmp.*) continue ;; esac; [ -f "$f" ] && [ "$(field "$f" session)" = "$1" ] && live "$f" &&
    { basename "$f" | tr _ ' '; return 0; }; done; return 1; }
lock() { local l="$home/callsign.lock" i=0; mkdir -p "$home"
  while ! mkdir "$l" 2>/dev/null; do i=$((i+1)); [ "$i" -gt 50 ] && { rm -rf "$l"; i=0; }; sleep 0.1; done
  trap 'rmdir "$home/callsign.lock" 2>/dev/null' EXIT; }
sync() { # bring the shared register up to date; no-op when local
  local r d b; r="$(remote)"; [ -n "$r" ] || { mkdir -p "$(reg)/claims"; return 0; }
  d="$(reg)"; [ -d "$d/.git" ] || git clone -q "$r" "$d" 2>/dev/null || { mkdir -p "$d/claims"; return 1; }
  mkdir -p "$d/claims"; [ -n "${VF_CALLSIGN_TEST_NOSYNC:-}" ] && { VF_CALLSIGN_TEST_NOSYNC=; return 0; } # tests: plant a race
  git -C "$d" fetch -q origin 2>/dev/null || return 1
  b="$(git -C "$d" symbolic-ref --short HEAD 2>/dev/null)" || return 1
  git -C "$d" rev-parse -q --verify "origin/$b" >/dev/null && git -C "$d" reset -q --hard "origin/$b"; return 0; }
publish() { # commit and push the claims folder; 1 when the push was refused or failed
  [ -n "$(remote)" ] || return 0; local d; d="$(reg)"
  git -C "$d" add -A claims && { git -C "$d" diff --cached --quiet ||
    git -C "$d" -c user.name=callsign -c user.email=callsign@localhost commit -q -m "callsign: $1"; } &&
    git -C "$d" push -q origin HEAD 2>/dev/null; }
write() { # write NAME SESSION
  local f t; f="$(file "$1")"; t="$f.tmp.$$"
  printf 'session=%s\nhost=%s\nstarted=%s\nseen=%s\n' "$2" "$(hostname -s 2>/dev/null || echo host)" "$(now)" "$(now)" > "$t" && mv -f "$t" "$f"; }
pick() { # pick [WANTED] SESSION: a free name, the wanted one if given
  if [ -n "$1" ]; then live "$(file "$1")" && [ "$(field "$(file "$1")" session)" != "$2" ] && return 1; printf '%s' "$1"; return 0; fi
  names | awk -v r=",$reserved," 'index(r, "," $0 ",")==0' | while IFS= read -r n; do live "$(file "$n")" || printf '%s\n' "$n"; done |
    awk -v s="$$$(now)" 'BEGIN{srand(s%2147483647)} {a[NR]=$0} END{if(NR) print a[int(rand()*NR)+1]}'; }
session() { [ "${1:-}" = --session ] && [ -n "${2:-}" ] || die "needs --session ID" 2
  case "$2" in *[!A-Za-z0-9_-]*) die "bad session id" 2 ;; esac; printf '%s' "$2"; }

cmd="${1:-status}"; shift || true
case "$cmd" in
  on) mkdir -p "$home"; printf 'remote=%s\n' "${1:-}" > "$conf"
      echo "Call signs on${1:+, shared through $1}. Each new session claims a free name." ;;
  off) rm -f "$conf"; echo "Call signs off. Existing claims stay until they expire." ;;
  status) if [ -f "$conf" ]; then [ -n "$(remote)" ] && echo "on (shared)" || echo on; else echo off; fi ;;
  list) sync >/dev/null 2>&1; for f in "$(reg)"/claims/*; do case "$f" in *.tmp.*) continue ;; esac; live "$f" &&
          printf '%s\t%s\t%s\n' "$(basename "$f" | tr _ ' ')" "$(field "$f" session)" "$(field "$f" host)"; done; true ;;
  claim)
    want=""; [ -n "${1:-}" ] && [ "$1" != --session ] && { want="$(canon "$1")"; [ -n "$want" ] || die "not in the roster: $1" 2; shift; }
    sid="$(session "$@")" || exit 2; lock; shared=1; sync || shared=0
    for try in 1 2 3; do
      old="$(mine "$sid")"; [ -z "$want" ] && [ -n "$old" ] && { n="$old"; } || {
        n="$(pick "$want" "$sid")" || die "$want is taken" 1; [ -n "$n" ] || die "no free name left" 1; }
      [ -n "$old" ] && [ "$old" != "$n" ] && rm -f "$(file "$old")"
      write "$n" "$sid"
      [ "$shared" = 1 ] || break
      publish "claim $n" && break
      sync || { shared=0; break; }   # refused: someone was first; look again
      [ "$try" = 3 ] && { shared=0; break; }
    done
    live "$(file "$n")" && [ "$(field "$(file "$n")" session)" = "$sid" ] || die "lost $n to another session" 1
    printf '%s\n' "$n"; [ -n "$(remote)" ] && [ "$shared" = 0 ] && echo "callsign: not shared (register unreachable); unique on this machine only" >&2; exit 0 ;;
  renew) sid="$(session "$@")" || exit 2; n="$(mine "$sid")" || exit 1; seen="$(field "$(file "$n")" seen)"
    [ $(( $(now) - ${seen:-0} )) -lt "${VF_CALLSIGN_RENEW:-21600}" ] && { printf '%s\n' "$n"; exit 0; }
    lock; sync >/dev/null 2>&1; n="$(mine "$sid")" || exit 1
    f="$(file "$n")"; t="$f.tmp.$$"; sed "s/^seen=.*/seen=$(now)/" "$f" > "$t" && mv -f "$t" "$f"; publish "renew $n" >/dev/null 2>&1; printf '%s\n' "$n" ;;
  free) lock; sync >/dev/null 2>&1
    if [ "${1:-}" = --session ]; then sid="$(session "$@")" || exit 2; n="$(mine "$sid")" || exit 0; else n="$(canon "${1:-}")"; [ -n "$n" ] || die "not in the roster: ${1:-}" 2; fi
    rm -f "$(file "$n")"; publish "free $n" >/dev/null 2>&1; echo "freed $n" ;;
  hold) n="$(canon "${1:-}")"; [ -n "$n" ] || die "not in the roster: ${1:-}" 2; lock; sync >/dev/null 2>&1
    live "$(file "$n")" && [ "$(field "$(file "$n")" session)" != hold ] && die "$n is in use" 1
    write "$n" hold; publish "hold $n" >/dev/null 2>&1 || echo "callsign: not shared" >&2; echo "holding $n" ;;
  herdr) id="${1:-}"; n="${2:-}"; [ -n "$id" ] && [ -n "$n" ] || die "usage: herdr SPACE-ID NAME" 2
    h="$(command -v herdr || true)"; [ -z "$h" ] && [ -x /Applications/Herdr.app/Contents/MacOS/herdr ] && h=/Applications/Herdr.app/Contents/MacOS/herdr
    [ -n "$h" ] || die "herdr not found (optional; skipped)" 3
    "$h" do space.rename --id "$id" --name "$n" ;;
  *) die "unknown command: $cmd" 2 ;;
esac

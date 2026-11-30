#!/usr/bin/env bash
# cast.sh on|off|status — toggle the session-start naming note (stored as ~/.voidforge/cast-off).
home="${VF_HOME:-$HOME/.voidforge}"; mkdir -p "$home"
case "${1:-status}" in
  on) rm -f "$home/cast-off"; echo "Cast on: agents get character names from the next session." ;;
  off) touch "$home/cast-off"; echo "Cast off: no naming note from the next session." ;;
  *) [ -f "$home/cast-off" ] && echo off || echo on ;;
esac

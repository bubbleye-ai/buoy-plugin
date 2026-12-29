#!/bin/sh
# Buoy: make a one-time pairing code for this computer's list, to connect another computer. Prints the code, never the key.
nonew=1; . "$(dirname "$0")/url.sh"
[ -n "$k" ] || { echo "Buoy: this computer has no list yet."; exit 1; }
r=$(curl -sS -m 10 -X POST -H "@$f" "$b/list/pair" 2>/dev/null) || r=
case $r in
  "code: "*) printf '%s\n' "$r" ;;
  "pairing is off"*|"too many codes"*) echo "Buoy: $r"; exit 1 ;;  # the service's own answer
  *) echo "Buoy: could not make a code (the list may be gone, or the service is down)."; exit 1 ;;
esac

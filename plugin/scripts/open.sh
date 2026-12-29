#!/bin/sh
# Buoy: open this computer's list in the browser. Never prints the key. On a Mac the address goes to osascript on stdin, so
# it is in no process's arguments; xdg-open (Linux) takes it only as an argument.
nonew=1; . "$(dirname "$0")/url.sh"
[ -n "$k" ] || { echo "Buoy: this computer has no list yet."; exit 1; }
if command -v osascript >/dev/null 2>&1; then printf 'open location "%s"\n' "$b/app#$k" | osascript - >/dev/null 2>&1
elif command -v xdg-open >/dev/null 2>&1; then xdg-open "$b/app#$k" >/dev/null 2>&1
else echo "Buoy: no browser to open on this computer."; exit 1; fi || { echo "Buoy: could not open the browser."; exit 1; }
echo "Buoy: your list is open in the browser."

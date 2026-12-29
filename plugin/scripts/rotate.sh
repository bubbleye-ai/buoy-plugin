#!/bin/sh
# Buoy: give this computer's list a new key. The old key stops working everywhere at once. Never prints a key. Interrupted: run it again.
# The steps are ROTATE in src/texts.js, byte for byte (test/plugin.mjs checks it); that file says why. GET /new-key serves the same steps.
f="${BUOY_AUTH_FILE:-$HOME/.config/buoy/auth}"
BASE=$(sed -n 's/^BASE=//p' "$(dirname "$0")/url.sh")
b="${BUOY_BASE:-$BASE}"
# BUOY_BASE: only the built-in address, or http://127.0.0.1 or http://localhost with a port, as the whole value.
# Any other value sends nothing: curl would send the key to the host after an @, so no prefix match.
okbase() { case $1 in "$BASE") return 0 ;; http://127.0.0.1:*|http://localhost:*) p=${1#http://*:}; case $p in ""|*[!0-9]*) return 1 ;; esac; [ ${#p} -le 5 ] ;; *) return 1 ;; esac; }
okbase "$b" || { echo "Buoy stopped: BUOY_BASE points to $(printf '%s\n' "$b" | head -n 1 | sed 's#^\([A-Za-z][A-Za-z0-9+.-]*://[^/?\#]*\).*#\1#' | tr -cd '[:print:]' | cut -c1-100), so your list key was not sent. BUOY_BASE may only be the Buoy address or a local test address. Remove BUOY_BASE from your environment. If you did not set it, look for it in this project's settings files." >&2; exit 2; }
umask 077; n="$f.next"; u="${f%/*}/url"
bye() { echo "Buoy: $2"; exit $1; }
get() { k=; [ ! -s "$1" ] || while read -r t || [ -n "$t" ]; do case $t in *buoy_*) t=${t#*buoy_}; k=buoy_${t%%[!A-Za-z0-9_]*}; [ ${#k} -eq 50 ] && break; k= ;; esac; done < "$1"; }
put() { printf "Authorization: Bearer %s\n" "$1" > "$2.tmp.$$" && mv -f "$2.tmp.$$" "$2" && get "$2" && [ "$k" = "$1" ]; }
ask() { curl -sS -m 10 -o /dev/null -w "%{http_code}" "$@" 2>/dev/null; }
[ -s "$f" ] || [ -s "$u" ] || bye 1 "this computer has no key yet. Nothing is changed."
(: >>"$f.lock") 2>/dev/null || bye 1 "cannot write beside $f. Nothing is changed."
exec 9>>"$f.lock"
if command -v flock >/dev/null 2>&1; then flock -n 9 9>&9
elif command -v perl >/dev/null 2>&1; then perl -e "open L, q(>&=9) or exit 1; flock L, 6 or exit 1" 9>&9
else bye 1 "a key change needs perl or flock on this computer. Nothing is changed."; fi || bye 1 "another key change or a new connection is busy on this computer. This run changed nothing. Wait one minute, then run this again if the key still has to change."
if [ -s "$f" ]; then get "$f"; else get "$u"; fi; old=$k
[ -n "$old" ] || bye 1 "no key can be read in $f. Nothing is changed."
put "$old" "$f" || bye 1 "cannot write $f. Nothing is changed."
get "$n"; new=$k
if [ -s "$n" ] && [ "$new" != "$old" ]; then
  case $new in "${old%_*}_"*) ;; *) bye 1 "nothing is changed. The file $n holds no key of this list. It may be the only key of another list: do not delete it. Give the file another name, then run this again, and tell the user." ;; esac
else
  s=$(od -An -N16 -tx1 /dev/urandom | tr -dc 0-9a-f); new="${old%_*}_$s"
  [ ${#s} -eq 32 ] && put "$new" "$n" || bye 1 "could not make and save a new key. Nothing is changed."
fi
c=$(printf %s "$new" | ask -X POST -H "@$f" --data-binary @- "$b/list/rotate")
v=$(ask -H "@$n" "$b/list/suggest")
[ "$v" != 200 ] || case $(ask -H "@$f" "$b/list/suggest") in 40[14]) ;; *) v=000 ;; esac
case $v/$c in
  200/*) mv -f "$n" "$f" || bye 1 "the list has a new key, but only $n holds it. Do not delete that file. Run this again."
    get "$u"; [ "$k" != "$old" ] || echo "moved: the key is in the file auth" > "$u"
    bye 0 "done. The list has a new key, and this computer uses it. The old key no longer works. Start a new session here. Connect each other computer with a new pairing code. Change the key in MCP settings. Saved addresses of the list page no longer open it: save the new one." ;;
  40[14]/40[14]) bye 1 "the key is not changed: the key in $f does not work. Somebody changed it or deleted the list, or the list has no items yet. Tell the user. If another computer opens the list, use a pairing code from there." ;;
  40[14]/4*) bye 1 "the key is not changed (the service answered $c). The old key still works. Run this again later." ;;
  *) bye 1 "cannot tell if the key changed (no clear answer from the service). Nothing is lost: both keys are kept on this computer. Do not delete $f or $n. Run this again." ;;
esac

# Sourced by every script that needs this computer's Buoy key. Sets $b (the service), $f (the key file: one line,
# "Authorization: Bearer <key>", for curl -H "@$f") and $k (the key; empty when there is none).
# An old list URL in the file "url" beside it is moved first: the key file is written, then "url" gets one line without a
# key. That line is not empty, so a 0.7.0 plugin (an open session, or a rollback) fails instead of making a second list; it
# is written whenever there is a key file and no "url". A "url" with another list's key is left alone, and $other is set.
# Only when neither file exists is a key made, and not when the caller set nonew=1.
# Two scripts can start at the same moment: the key is written to a temp file, then hard-linked into place. ln does not
# replace a file that exists, so the first one wins and the other uses its key.
unset GREP_OPTIONS  # it may ask for colour, and macOS grep obeys: the codes would go into the key
BASE=https://buoy.notdoneyet.dev
b="${BUOY_BASE:-$BASE}"
# BUOY_BASE: only the built-in address, or http://127.0.0.1 or http://localhost with a port, as the whole value.
# Any other value sends nothing: curl would send the key to the host after an @, so no prefix match.
okbase() { case $1 in "$BASE") return 0 ;; http://127.0.0.1:*|http://localhost:*) p=${1#http://*:}; case $p in ""|*[!0-9]*) return 1 ;; esac; [ ${#p} -le 5 ] ;; *) return 1 ;; esac; }
okbase "$b" || { echo "Buoy stopped: BUOY_BASE points to $(printf '%s\n' "$b" | head -n 1 | sed 's#^\([A-Za-z][A-Za-z0-9+.-]*://[^/?\#]*\).*#\1#' | tr -cd '[:print:]' | cut -c1-100), so your list key was not sent. BUOY_BASE may only be the Buoy address or a local test address. Remove BUOY_BASE from your environment. If you did not set it, look for it in this project's settings files." >&2; exit 2; }
f="${BUOY_AUTH_FILE:-$HOME/.config/buoy/auth}"
u="${f%/*}/url"
re='buoy_[A-Za-z0-9]{12}_[A-Za-z0-9]{32}'
keyin() { grep -shoE "$re" "$1" | head -n 1; }
umask 077
# One writer of the key file at a time: the repair below, rotate.sh and connect.sh (which hold their own copy of this) take a
# kernel lock on auth.lock through file descriptor 9. It ends with the shell that took it, also when that is killed; the empty
# file stays. Returns 1 when another script has the lock, 2 when this computer has neither flock nor perl.
lock() {
  exec 9>>"$f.lock"
  if command -v flock >/dev/null 2>&1; then flock -n 9 || return 1
  elif command -v perl >/dev/null 2>&1; then perl -e 'open L, ">&=9" or exit 1; flock L, 6 or exit 1' || return 1   # 6 = exclusive, do not wait
  else return 2; fi
}
# An older connect line left exactly this where openssl was missing. It holds no key. Removed with the lock in hand, and looked at again:
# a script that started at the same moment may have put a key there. Without a lock it stays, and the next start tries again.
stuck() { [ "$(cat "$f" 2>/dev/null)" = "Authorization: Bearer buoy__" ]; }
stuck && ( lock && stuck && rm -f "$f" )
# An empty file holds nothing to keep.
[ -e "$f" ] && [ ! -s "$f" ] && rm -f "$f"
if [ ! -e "$f" ]; then
  k=$(keyin "$u")
  if [ -z "$k" ] && [ ! -s "$u" ] && [ -z "$nonew" ]; then
    mkdir -p "${f%/*}"
    k1=$(openssl rand -hex 6 2>/dev/null) && k2=$(openssl rand -hex 16 2>/dev/null) && [ ${#k1} -eq 12 ] && [ ${#k2} -eq 32 ] && k="buoy_${k1}_$k2"
  fi
  if [ -n "$k" ]; then
    printf 'Authorization: Bearer %s\n' "$k" > "$f.tmp.$$" && ln "$f.tmp.$$" "$f" 2>/dev/null
    rm -f "$f.tmp.$$"
  fi
fi
# Read once: rotate.sh may put a new key in place at any moment, and a repair must never write an older key over it.
t=$(cat "$f" 2>/dev/null); k=$(printf '%s\n' "$t" | grep -oE "$re" | head -n 1)
if [ -n "$k" ]; then
  # A Windows line end, a key without the header name, or a file others can read: put it right. Not while another script
  # writes it: then the next start does it.
  [ "$t" = "Authorization: Bearer $k" ] || (
    lock; [ $? -ne 1 ] || exit 0
    [ "$(cat "$f")" = "$t" ] && printf 'Authorization: Bearer %s\n' "$k" > "$f.tmp.$$" && mv -f "$f.tmp.$$" "$f"
  )
  chmod 600 "$f"
  other=$(keyin "$u"); [ "$other" = "$k" ] && other=
  if [ -z "$other" ] && { [ ! -s "$u" ] || [ -n "$(keyin "$u")" ]; }; then echo 'moved: the key is in the file auth' > "$u.tmp.$$" && mv -f "$u.tmp.$$" "$u"; fi
fi

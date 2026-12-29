# Sourced by the hook scripts with the hook's JSON in $in. Sets $d (this user's state folder), $sid (the session id, made
# safe for a file name) and $m (marker: "buoy_add was called since the user's last prompt"); $m is empty without a session id.
# The other per-session marker is used-$sid: a tool other than Buoy's own (or ToolSearch), or a refused buoy_add, ran since the last prompt.
# After an uninstall an open session goes on with the cached files, and they are marked .orphaned_at: then the hook ends here, before it writes anything.
# An update marks the old version too, but beside it is one without the mark: then all goes on. judge.mjs has the same in gone().
r="$(dirname "$0")/.."
if [ -e "$r/.orphaned_at" ]; then
  for v in "$r"/../*/; do [ -e "$v.orphaned_at" ] || { v=; break; }; done
  [ -z "$v" ] || exit 0
fi
unset GREP_OPTIONS  # it may ask for colour, and macOS grep obeys
d="${BUOY_STATE_DIR:-${TMPDIR:-/tmp}/buoy-$(id -u)}"
sid=$(printf '%s' "$in" | grep -oE '"session_id": *"[^"]*"' | head -n 1 | sed 's/^"session_id": *"//; s/"$//' | tr -cd 'A-Za-z0-9_-')
m=""
[ -n "$sid" ] && m="${d%/}/added-$sid"
# prompt_id names the turn: the prompt hook also runs in the middle of one (a task notice, a message typed while the agent works), with the id of the turn that runs.
# turn-$sid holds the id of the last turn that began. An old Claude Code sends none: then $id is empty. this_turn: the hook's input belongs to that turn, or nobody can tell.
id=$(printf '%s' "$in" | grep -oE '"prompt_id": *"[^"]*"' | head -n 1 | sed 's/^"prompt_id": *"//; s/"$//' | tr -cd 'A-Za-z0-9-')
this_turn() { [ -z "$id" ] || [ ! -s "${d%/}/turn-$sid" ] || [ "$id" = "$(cat "${d%/}/turn-$sid")" ]; }
# mkstate: make the state folder (mode 700); fails when it is not ours.
mkstate() { mkdir -p "$d" 2>/dev/null && chmod 700 "$d" 2>/dev/null; [ -d "$d" ] && [ -O "$d" ]; }
# A buoy_add that somebody said no to leaves an empty file <session>.<call>.asked beside the notes of judge.mjs (which reads it, and deletes it after 14 days): the temporary
# folder is emptied after some days or at a restart, and a no holds as long as the session. An old Claude Code names no data folder: then it stands in $d.
notes="${CLAUDE_PLUGIN_DATA:+$CLAUDE_PLUGIN_DATA/sessions}"; notes="${notes:-$d}"
# ask FILE: make it (folder 700, file 600; not through a link). asked: a buoy_add of this session got a no, or still waits for its answer. It keeps the file young.
ask() { (umask 077; mkdir -p "$notes" && [ ! -L "$notes" ] && [ -O "$notes" ] && chmod 700 "$notes" && : > "$notes/$1") 2>/dev/null; }
asked() { for a in "$notes/$sid."*.asked; do [ -e "$a" ] && { touch "$a" 2>/dev/null; return 0; }; done; return 1; }
# jstr NAME: the first string field NAME in $in, still JSON-escaped, without its quotes.
jstr() { printf '%s' "$in" | grep -oE "\"$1\": *\"([^\"\\\\]|\\\\.)*\"" | head -n 1 | sed "s/^\"$1\": *\"//; s/\"\$//"; }
# jtext: JSON string escapes on stdin to text (\n a newline, \t a space, \uXXXX UTF-8, \u2019 an apostrophe).
jtext() {
  LC_ALL=C awk '
    function hex(s,  i, n, c) { n = 0; for (i = 1; i <= 4; i++) { c = index("0123456789abcdef", tolower(substr(s, i, 1))) - 1; if (c < 0) return -1; n = n * 16 + c }; return n }
    function utf8(n) { if (n < 128) return sprintf("%c", n); if (n < 2048) return sprintf("%c%c", 192 + int(n / 64), 128 + n % 64)
      return sprintf("%c%c%c", 224 + int(n / 4096), 128 + int(n / 64) % 64, 128 + n % 64) }
    { if (NR > 1) printf "\n"; s = $0; out = ""
      while ((i = index(s, "\\")) > 0) {
        out = out substr(s, 1, i - 1); c = substr(s, i + 1, 1); s = substr(s, i + 2)
        if (c == "n") out = out "\n"; else if (c == "t") out = out " "; else if (c == "r") out = out ""
        else if (c == "u") { n = hex(substr(s, 1, 4)); if (n < 0) continue; s = substr(s, 5)
          if (n == 8217) out = out "'"'"'"; else if (n >= 55296 && n < 57344) out = out "?"; else if (n >= 32) out = out utf8(n) }
        else out = out c }
      printf "%s", out s }'
}
# log RULE DECISION: one line {t, rule, decision} in stop.log. No text of the session, and not its id.
lf="${BUOY_STOP_LOG:-$HOME/.local/state/buoy/stop.log}"
log() {
  (
    umask 077; ld=$(dirname "$lf")
    [ -d "$ld" ] || { mkdir -p "$ld" && chmod 700 "$ld"; } || exit 0
    if [ -f "$lf" ] && [ "$(wc -c < "$lf")" -gt 1000000 ]; then
      tail -c 500000 "$lf" | sed '1d' > "$lf.$$" && mv -f "$lf.$$" "$lf"; rm -f "$lf.$$"
    fi
    printf '{"t":"%s","rule":"%s","decision":"%s"}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" >> "$lf"
  ) >/dev/null 2>&1
}

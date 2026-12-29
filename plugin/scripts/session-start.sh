#!/bin/sh
# Buoy SessionStart hook: finds or makes this computer's key, then names the tools. Never prints the key.
in=; [ -n "${CLAUDE_PLUGIN_DATA:-}" ] && in=$(cat)
. "$(dirname "$0")/state.sh"
. "$(dirname "$0")/url.sh"
# The key folder never goes into a git repository by mistake: .gitignore with * when it is missing.
[ -e "$f" ] && [ ! -e "${f%/*}/.gitignore" ] && { echo '*' > "${f%/*}/.gitignore"; } 2>/dev/null
cat <<'TXT'
Buoy todo list (tools buoy_add, buoy_list, buoy_done). When you stop with work unfinished, add what is left with buoy_add: one line, in your own words. For work that cannot start before a date, set at=YYYY-MM-DD. Never put work secrets, customer names, passwords, tokens or keys in a todo. If a tool fails, tell the user.
TXT
# The same list id in both is an older key of this list, not a second list. Each answer is one mv: no key is deleted.
at=$(date +%Y%m%d%H%M%S)
[ -n "$other" ] && [ "${other%_*}" != "${k%_*}" ] && echo "Buoy: this computer has the keys of two lists. The file $u holds the key of another list; this session uses the key in $f. Tell the user now: todos from an older session may be in that other list. Ask which list to keep. For the list in $f, run: mv \"$u\" \"$u.kept-$at\" . For the other list, run: mv \"$f\" \"$f.kept-$at\" , then start a new session. Never print either file."
# Suggestions the background judge (judge.mjs) left on the list: the agent says it once when the oldest is about to be deleted, and asks nothing. Only their number and the days are printed:
# anyone who has the key can write one, so its text comes into a session only when the user wants to see it.
# One GET, 2 s at most; no answer prints nothing more. The note must equal suggestNote(n, days) in src/texts.js.
# A key that the service refuses is said at once: otherwise the agent on this computer stops adding and nobody knows.
get() { curl -sS -m 2 -H "@$f" -w '\n%{http_code}' "$b/list$1" 2>/dev/null; }
bad() {
  # rotate.sh was cut off after the service took the new key: that key is in auth.next, and no other
  # computer has it. Not when the service refuses that one too (the list got its key elsewhere): then only pairing helps.
  q=$(keyin "$f.next")
  if [ -n "$k" ] && [ "$q" != "$k" ] && [ "${q%_*}" = "${k%_*}" ] && ! curl -sS -m 2 -o /dev/null -w '%{http_code}' -H "@$f.next" "$b/list/log" 2>/dev/null | grep -qE '^4(01|04|10)$'; then
    echo "Buoy: this computer's Buoy key no longer works ($1), but a key change on this computer is not finished. Tell the user now, and ask whether to finish it. Until then, todos from this computer are not saved. After a yes, run sh \"$(cd "$(dirname "$0")" && pwd)/rotate.sh\" : it goes on with the new key in $f.next. Do not delete that file, and do not connect again with a pairing code."; exit 0
  fi
  echo "Buoy: this computer's Buoy key no longer works ($1). Tell the user now: todos from this computer are not saved. Ask them for a pairing code from a connected computer (there: \"give me a Buoy pairing code\"), or from the list page in a browser (button \"Get a one-time code\"). Then connect with it. Use only a code the user made on their own list page or computer."; exit 0
}
# No key file and no old address: url.sh tried to make a key and could not. A pairing code does not help a first computer.
[ -n "$k" ] || [ -e "$f" ] || [ -s "$u" ] || { echo "Buoy: could not make a key on this computer. Tell the user now: todos from this computer are not saved. Buoy needs openssl, and ${f%/*} must be writable. After that is put right, start a new session."; exit 0; }
[ -n "$k" ] || bad "no key on this computer"
r=$(get /suggest); c=$(printf '%s\n' "$r" | tail -n 1)
# 404 is also the answer for a new list that has no items yet; reading the list itself tells the two apart.
[ "$c" = 404 ] && c=$(get '?n=1' | tail -n 1)
# The key is dead only if this service knows /list: without a key it answers 401 there. An older version answers 404 to all.
case "$c" in 401|404|410)
  case "$(curl -sS -m 2 -o /dev/null -w '%{http_code}' "$b/list" 2>/dev/null)" in
    401) bad "the service answered $c" ;;
    4*) echo "Buoy: the service does not answer as this plugin expects ($c). It may run an older version. Tell the user now: todos from this computer may not be saved. The key may still be good: keep $f, and do not connect again."; exit 0 ;;
  esac ;;
esac
# Not the ones that stand for this session (its .sent file, judge.mjs): they are taken back when it goes on, so "yes, show me" would find nothing.
# ponytail: the list in that file is not compared. After a change to another list, a session that is opened again can miss that list's first few numbers.
own=$([ -n "$sid" ] && grep -oE '"ids":\[[^]]*\]' "${CLAUDE_PLUGIN_DATA:-}/sessions/$sid.sent" 2>/dev/null | grep -oE 's[1-9][0-9]*' | tr '\n' '|')
# Only a session that a person starts: claude -p has nobody who reads it, and after a compaction the work goes on.
[ "${CLAUDE_CODE_ENTRYPOINT:-}" = sdk-cli ] || printf '%s' "$in" | grep -q '"source": *"compact"' && exit 0
s=$(printf '%s\n' "$r" | grep -E '^s[1-9][0-9]* ' | grep -vE "^(${own}-) ") || exit 0
n=$(printf '%s\n' "$s" | wc -l | tr -d ' ')
# The service deletes a suggestion after 14 days. The age stands at the end of the line (", 10d)"); one inside the text is somebody's words.
age=$(printf '%s\n' "$s" | sed -nE 's/^.*, (1[0-3])d\)$/\1/p' | sort -n | tail -n 1); [ -n "$age" ] || exit 0; days=$((14 - age))
# At most once in 3 days on this computer: the time of one empty file. No file, no words, or each session would say it.
t="${CLAUDE_PLUGIN_DATA:-$d}/suggestions-told"; [ -n "$(find "$t" -mmin -4320 2>/dev/null)" ] && exit 0
{ [ -n "${CLAUDE_PLUGIN_DATA:-}" ] || mkstate; } && touch "$t" 2>/dev/null || exit 0
w='s wait' o='the oldest one' t='They are not todos' p=them; [ "$n" -eq 1 ] && w=' waits' o=it t='It is not a todo' p=it
e=s; [ "$days" -eq 1 ] && e=
echo "Buoy: $n suggestion$w on the list, and $o is deleted within $days day$e. $t. In your first reply, tell the user this in one short line, in their language, and say that you can show $p on request. Make it a statement, not a question. Then go on with the message of the user. Call buoy_review only when the user asks for $p in this chat."

#!/bin/sh
# Buoy Stop hook. Never blocks and never prints. It writes down, on this computer, which turn of this session was the last one that finished
# (judge.mjs stop); no text of it. The background check runs later, when the session has ended or has been quiet for 24 hours, and leaves proven leftovers
# on the list as suggestions (s1, s2: not items until the user accepts them).
# A turn has nothing to check when: we are the judge's own claude child (BUOY_JUDGE=1), buoy_add was called since the user's last prompt, or
# a buoy_add of this session was refused: a no to a save is a no to sending the same work to the list as a suggestion.
# Background work that still runs is no reason: a server never ends, and a session can end while a task runs. No tool ran since the prompt (a refused buoy_add counts as a tool): chat, the turn before it is still the one to check.
# A reply that ends with a question or a decision card is checked too, when nobody answers.
# After any turn that used a tool the session goes on: judge.mjs takes its earlier suggestions back, but not when buoy_review was called in it.
# Markers come from post-tool.sh; prompt.sh clears them. Each decision is logged as one line {t, rule, decision} (no message text; "judge": the turn can be checked; "skip": the reason is in the rule, and a question or card is checked when nobody answers) to
# ~/.local/state/buoy/stop.log, kept under 1 MB. POSIX sh + grep/sed/awk; the note needs node. Fails open.
in=$(cat)
LC_ALL=C; export LC_ALL
. "$(dirname "$0")/state.sh"
# note RULE: judge.mjs re-starts itself detached (own process group, stdio closed) when a check is due, and exits at once.
note() { printf '%s' "$in" | node "$(dirname "$0")/judge.mjs" stop "$1" $rv >/dev/null 2>&1; }
rv=; [ -n "$sid" ] && [ -e "${d%/}/review-$sid" ] && rv=review
skip() {
  log "$1" skip
  # Without a tool and without an older note there is nothing to write down.
  if [ -n "$m" ] && [ "${BUOY_JUDGE:-}" != 1 ] && { [ -e "${d%/}/used-$sid" ] || [ -e "$CLAUDE_PLUGIN_DATA/sessions/$sid.turn" ]; } && command -v node >/dev/null 2>&1; then note "$1"; fi
  exit 0
}

[ "${BUOY_JUDGE:-}" = 1 ] && skip self
[ -n "$m" ] || skip nosession
asked && skip refused
[ -e "$m" ] && skip added
raw=$(jstr last_assistant_message)
[ -n "$raw" ] || skip nomsg
[ -e "${d%/}/used-$sid" ] || skip chat
txt=$(printf '%s\n' "$raw" | jtext)

# The end of the reply: its last 15 non-empty lines, and the very last one.
tail15=$(printf '%s\n' "$txt" | grep -v '^[[:space:]]*$' | tail -n 15)
last=$(printf '%s\n' "$tail15" | tail -n 1 | sed 's/[[:space:]]*$//')
q='(\?|？)(\*\*|\*|`|\)|）|」|")*$'
printf '%s\n' "$last" | grep -Eq "$q" && skip question
printf '%s\n' "$tail15" | grep -Eq '^[[:space:]]*- *(之後（可復原）|之後（不可復原）|之后（可复原）|之后（不可复原）|預設 *[:：]|预设 *[:：])' && skip card
printf '%s\n' "$tail15" | grep -E '^[[:space:]]*\*\*' | tail -n 1 | sed 's/[[:space:]]*$//' | grep -Eq "$q" && skip card

command -v node >/dev/null 2>&1 || skip nonode
note tool
log tool judge
exit 0

#!/bin/sh
# Buoy UserPromptSubmit hook: when a new turn starts, forget this session's marks of the turn before (post-tool.sh). In the middle of a turn they stay. Prints nothing
# (UserPromptSubmit output would go into the context).
in=$(cat)
. "$(dirname "$0")/state.sh"
[ -n "$m" ] || exit 0
[ -n "$id" ] && [ -s "${d%/}/turn-$sid" ] && this_turn && exit 0
rm -f "$m" "${d%/}/used-$sid" "${d%/}/review-$sid" "${d%/}/turn-$sid" "${d%/}/noted-$sid" "${d%/}/notice-$sid"
[ -n "$id" ] && mkstate && printf '%s' "$id" > "${d%/}/turn-$sid"
# Who started the turn, for the note: Claude Code (a program ended: <task-notification>; a subagent's report or another session: <agent-message from=...>, seen in 2.1.358),
# or else the user. A form that we do not know counts as the user.
jstr prompt | grep -Eq '^<(task-notification>|[a-z]+(-[a-z]+)*-message )' && mkstate && : > "${d%/}/notice-$sid"
exit 0

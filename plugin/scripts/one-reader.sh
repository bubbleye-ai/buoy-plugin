#!/bin/sh
# Buoy PreToolUse hook for every Buoy tool but buoy_add (the matcher in hooks.json): stops a subagent, so one agent reads the list and
# marks todos done. It prevents mix-ups; it is no security border. Claude Code sends agent_id only for a subagent or an in-process
# teammate; a main conversation started with --agent has agent_type alone. In a JSON text value a quote is escaped, so "agent_id" there does not match.
# It fails open: input that it cannot read, or an error here (|| exit 0 in hooks.json), stops nobody.
case "$(cat)" in *'"agent_id":"'[!\"]*|*'"agent_id": "'[!\"]*) ;; *) exit 0 ;; esac
echo '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Buoy: only the main conversation reads or changes the todo list; a subagent can only add to it, with buoy_add. Go on with your task without the list, do not try another way to reach it, and name in your final report each todo that you finished, whose text you need or that got a secret warning."}}'

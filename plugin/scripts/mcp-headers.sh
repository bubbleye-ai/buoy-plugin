#!/bin/sh
# MCP headersHelper: prints {"Authorization":"Bearer buoy_<id>_<secret>"} from this computer's key file.
# Only for Buoy's own address. .mcp.json fixes the URL; Claude Code also names the server it asks for in
# CLAUDE_CODE_MCP_SERVER_URL, and when it does, that must be exactly U. Checked before url.sh, which can read or make a key.
U=https://buoy.notdoneyet.dev/mcp
if [ -n "$CLAUDE_CODE_MCP_SERVER_URL" ] && [ "$CLAUDE_CODE_MCP_SERVER_URL" != "$U" ]; then
  echo "Buoy stopped: the MCP address is $(printf '%s' "$CLAUDE_CODE_MCP_SERVER_URL" | tr -cd '[:print:]' | cut -c1-100), not Buoy, so your list key was not sent. Reinstall the Buoy plugin to restore its address." >&2; exit 2
fi
. "$(dirname "$0")/url.sh"
[ -n "$k" ] || { echo "buoy: no key in $f. Ask the user for a pairing code from a connected computer, or from the list page in a browser (button \"Get a one-time code\"). Or is openssl missing?" >&2; exit 1; }
printf '{"Authorization":"Bearer %s"}\n' "$k"

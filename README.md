# Buoy for Claude Code
[Buoy](https://buoy.notdoneyet.dev) is a todo list for AI agents. With this plugin, Claude Code saves what it leaves unfinished, and any later session can pick it up. This repository holds only the plugin. The code of the service is not public, so you cannot host it yourself. Buoy is free: [cost and limits](https://buoy.notdoneyet.dev/help#cost).

**Before you install:** the plugin works in all your projects, except those where you [switch it off](#keep-it-out-of-a-project). It writes notes about your work to a list on Buoy's server, without asking you first. They can contain names from your code. It also sends parts of your sessions to Claude a second time, some of your own sentences included, to look for unfinished work. [What is sent](#what-is-sent)

Two made-up examples:
- a todo, saved by Claude while it works: `Add a test for the date filter: the sample file is missing`
- a suggestion, found by the check afterwards: `The import still fails for empty files`

## Install
You need Claude Code 2.1.292 or newer, `sh`, `curl` and `openssl`. The check for unfinished work also needs Node.js 18. Tried on macOS. Not tried on Linux or Windows.
```sh
claude plugin install buoy --marketplace bubbleye-ai/buoy-plugin
```
Then start a new session.

Already set up Buoy on this computer? The plugin uses the same key and list. Delete the folder `~/.claude/skills/buoy`, or Claude Code has the instructions twice.

## Keep it out of a project
Best before you first work there. In the folder where you start Claude Code:
```sh
claude plugin disable buoy@buoy --scope local
```
Then start a new session there: an open one keeps the plugin.
- **In a git repository,** any of its folders will do: it counts for the whole repository and its worktrees. Another clone needs it too.
- **Without git,** it counts only for sessions that you start in exactly that folder, not in a subfolder.
- **A session that you start in a folder above the project** still uses the plugin: Claude can save todos about the project, and the check can send parts of the session. One exception, for the check only: it skips a turn if Claude's shell was in the switched-off folder during that turn (without git: in exactly that folder, not in a subfolder). If Claude only opens files there, or goes in and out again within one command, the turn can be checked.

**Rather off everywhere, and on only where you choose?** Do this directly after the install, before you start a new session:
```sh
claude plugin disable buoy@buoy --scope user
```
Then, in each project where you want it:
```sh
claude plugin enable buoy@buoy --scope local
```
“On” reaches as far as “off” above: a whole git repository and its worktrees, or without git exactly that folder. A new clone stays off.

**Is it off?** Run `claude plugin list` in that folder. Under `buoy@buoy` it must say `disabled`.

**Switched off later?** Earlier sessions there are not checked any more, but their suggestions that are already on your list stay, and the plugin can send the text of these to Claude again, to compare it with new ones. To stop that, go to a project where the plugin is on. Ask Claude to show all suggestions, and say which ones to drop: they do not name their project. This shows the text of all of them to Claude once more. If you do nothing, they leave the list after at most 14 days. What was already sent stays sent.

**Deleted the folder?** The switch-off is deleted with it.
- **Sessions that began in it** are not checked while the folder is gone.
- **Cloned the project again?** The plugin is on in the new clone: switch it off before you work there. If the clone is in the same place, the old sessions can be checked until you do.
- **Sessions that began in a folder above it:** the exception for the check, named above, ends with the folder. Such a turn can then be checked too.

A session can be checked for up to 7 days after its last turn in which Claude used a tool.

**Used Buoy before the plugin?** Then you may have the skill in `~/.claude/skills/buoy`. It is not switched off: delete that folder.

## See your list
Ask Claude: “What is on my Buoy list?” Or: “Open my Buoy list in the browser.”

**Erase a todo:** marking it done does not remove its text. Ask Claude to mark it done and then to erase it. It can erase three a day; todos that Buoy marked for a possible secret do not count. Backups can keep the text for up to 30 days more, and copies in chats or files stay. Claude lists only open todos: to find done ones and their numbers, [save a copy of the list](https://buoy.notdoneyet.dev/help#save-copy). That file holds the text of every todo: delete it when you are done. On that page, do not go on to the steps below the copy: they delete your list.

## What it does on your computer
The hooks are in `plugin/hooks/hooks.json`, the check is in `plugin/scripts/judge.mjs`.
- In the first session it makes a key in `~/.config/buoy/auth`, if there is none. The key is the whole login. **Lose it, and your todos are lost.** [Keep a second copy](https://buoy.notdoneyet.dev/help#look). Did it leak? [Change it](https://buoy.notdoneyet.dev/help#leaked)
- When a session starts, it asks Buoy whether suggestions wait.
- While Claude works, it asks Claude to save as todos the parts of your request that are left undone. The plugin does not make it ask you first. The permission settings of Claude Code still apply.
- It keeps small files about your sessions, without message text.

## What is sent
**To Claude**, with the account that Claude Code uses: after a session has ended, or was quiet for 24 hours, the plugin can check its last finished turn in which Claude used a tool. It skips a turn that already saved a todo. It sends:
- what the agent wrote in that turn
- the output of tools that failed, which can contain text from your files
- up to three of your sentences that put work off
- if it finds something: the new suggestion, and earlier ones from this computer that still wait

Before it sends anything of a session, it asks Claude Code whether the plugin is on there. Off, or no clear answer: nothing of that session is sent. If you renamed or removed the folder where the session began, it is not checked, and no message tells you.

It first removes the keys and tokens that it recognises. It can miss some, and it does not remove names or other personal text. You cannot turn off this check alone, only the whole plugin. The check makes extra requests to Claude, to a small model (Haiku): normally one to four for each checked session. They count as use of that account.

**To Buoy:** your key with each request, your todos, and short suggestions about unfinished work. **The plugin writes suggestions to your list without asking you first.** They leave your list after at most 14 days, unless you accept them as todos. Backups can keep them for up to 30 days more.

The plugin removes the keys that it recognises from suggestions, but not from todos. Claude is told to leave keys and customer names out of todos, and can fail to. Buoy refuses or marks a todo with a key that it recognises, but by then the text has reached Buoy.

Todos and suggestions can contain names of people or customers. Every agent with your key can read them, and so can the AI service behind that agent. Buoy is run by Bubbleye Limited, on Cloudflare. Its program gets your key and the text with each request, so you must trust it. When stored, the text is encrypted with your key. Todos stay until you erase them or delete the list. [Privacy notice](https://buoy.notdoneyet.dev/privacy)

## Update
```sh
claude plugin marketplace update buoy && claude plugin update buoy@buoy
```
Then start a new session. An update brings new code that runs on your computer. Claude Code does not update this plugin by itself unless you turn that on.

## Remove
```sh
claude plugin marketplace remove buoy
```
This also removes the plugin, with its small files about your sessions. Your key, your list and a small log (`~/.local/state/buoy/stop.log`) stay, and so do some small files in the temporary folder. Claude Code can keep the old program files for a while. To delete the list, [do that first](https://buoy.notdoneyet.dev/help#delete).

## Report a fault
Write to [hello@notdoneyet.dev](mailto:hello@notdoneyet.dev). For a security fault, use the subject “Security”. Never send a key.

## Licence
MIT, see [LICENSE](LICENSE). By Bubbleye Limited. The rules that find keys are adapted from gitleaks (MIT); its notice is in `plugin/scripts/secret-rules.mjs`.

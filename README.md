# ClaudePulse

Discord messages for Claude Code sessions in Claude Desktop on Windows. You get one when Claude starts a request, finishes it, needs your approval, or hits an error.

It uses Claude Code's own hooks, the Windows PowerShell 5.1 that ships with Windows, and a Discord webhook. There is no server and nothing else to install.

| Message | Claude Code hook | When it is sent |
| :--- | :--- | :--- |
| 🚀 TASK STARTED | `UserPromptSubmit` | You send a request |
| ✅ TASK COMPLETED | `Stop` | Claude finishes responding |
| 🔐 APPROVAL REQUIRED | `PermissionRequest` | Claude is waiting for a permission, an answer or a plan review |
| ❌ TASK FAILED | `StopFailure` | The Claude API returned an error and the turn ended |
| ⚠️ TASK FAILED (tool error) | `PostToolUseFailure` | A command or tool failed; sent at most once per request |

Claude often recovers from a failed tool, so a tool error can be followed by TASK COMPLETED. You can switch off any kind of message: see [Choose which messages you get](docs/SETUP.md#choose-which-messages-you-get).

## What you need

- Windows 10 or 11
- Claude Desktop with the Code tab, or Claude Code in a terminal, version 2.1.145 or later
- A Discord channel where you can create a webhook

Administrator rights are not needed.

## Quick start

1. In Discord, open the channel's settings, then Integrations, then Webhooks. Create a webhook and copy its URL.
2. [Download the zip](https://github.com/NamanSharma1704/ClaudePulse/archive/refs/heads/main.zip) and extract all of it to a folder.
3. Double-click `Install.cmd` and paste the URL when asked.
4. Say whose messages these are: your Discord user ID to be @mentioned, or just a name. Press Enter to skip this if nobody else uses the channel.

The installer checks everything and posts four sample messages to your channel. To remove ClaudePulse, double-click `Uninstall.cmd`.

Several people can share one Discord channel. Each message can end with the person's name or a real @mention, such as "TASK COMPLETED in `my-project` for @sam", and Discord then pings only that person. See [Share a server with other people](docs/SETUP.md#share-a-server-with-other-people).

Each person installs it on their own PC with their own webhook and their own user ID. To change yours later, open a terminal in this folder and run, for example, `.\Install.cmd -User "Sam Lee"` with your own ID or name. Nothing in this folder contains a webhook or any personal setting, so you can pass it on as it is.

New to Discord? [docs/SETUP.md](docs/SETUP.md) explains every step, starting with creating an account. If something does not arrive, see [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Which sessions are covered

| Session | Covered | Why |
| :--- | :--- | :--- |
| Code tab, local folder | Yes | Runs Claude Code on this PC and reads your user settings |
| Code tab, local worktree | Yes | Same settings; the message shows the repository name |
| `claude` in a terminal | Yes, with one gap | Same settings. A one-shot `claude -p` can exit before its last message is sent |
| Code tab, cloud session | No | Cloud sessions do not read the settings file on this PC |
| Code tab, SSH session | No | Runs on the other machine, which does not have these hooks |
| Chat tab | No | Ordinary chat does not run Claude Code, so it has no hooks |
| Cowork tab | No | Cowork does not use the `.claude` folder |

## How it works

```
Claude Code session
   |  hook event, as JSON on stdin (runs in the background)
   v
notify.ps1  ->  picks the safe fields  ->  builds the message  ->  Discord
   |
   v
logs\claudepulse.log
```

- Hooks are registered with `async`, so Claude does not wait for them. The handler always exits 0 and prints nothing, so a failed delivery cannot block Claude or end up in its context.
- Deliveries retry up to three times on timeouts, rate limits and Discord server errors, for about half a minute at most.
- The webhook is read from storage on every event. A new webhook works at once, with no restart.
- A mention can only alert the user ID saved on that PC, and only for completed, approval and failed messages. Folder names and tool names can never mention anyone.
- Each request gets one started and one completed message, even if another Stop hook sends Claude back to work.

## What is sent

The status, the folder name, the first eight characters of the session ID, the time, and one fixed sentence, which can include a tool name, such as Bash, or a count of background tasks. If you set a user ID or name, that is included too.

The handler skips over prompts, replies, commands, file contents and error text. It does look at the start of a prompt to recognise turns that Claude started itself, and discards it straight after.

The webhook is encrypted with your Windows account (DPAPI) and kept in the user environment variable `CLAUDEPULSE_DISCORD_WEBHOOK`. Other Windows accounts cannot decrypt it. A program running as you could, as with any secret stored for your account.

## Files

```
Install.cmd               Double-click to install, check and test
Uninstall.cmd             Double-click to remove
Install.ps1               Installs or updates
Validate.ps1              Checks the installation, sends nothing
Test-Notifications.ps1    Sends the four sample events to your channel
Uninstall.ps1             Removes everything it added
src\notify.ps1            Hook handler
src\common.ps1            Webhook storage, HTTP and logging
src\settings.ps1          Edits settings.json safely
src\config.json           Default switches
tests\Run-Tests.ps1       Offline tests with a mock Discord
docs\                     Setup and troubleshooting
```

The installer copies the handler to `%USERPROFILE%\.claude\hooks\claudepulse`, so you can move this folder later.

## Tests

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

This takes about half a minute. It works in temporary folders and never touches your settings, your webhook or Discord.

Tested on Windows 11 with Claude Desktop 19.56994.1 and Claude Code 2.1.355. Windows 10 has the same PowerShell but has not been tested.

## License

[MIT](LICENSE)

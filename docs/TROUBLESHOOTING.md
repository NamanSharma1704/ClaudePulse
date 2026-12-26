# Troubleshooting

Start with the validator. It names the failing part and how to fix it. Run the commands on this page in a terminal opened in the ClaudePulse folder.

```powershell
powershell -ExecutionPolicy Bypass -File .\Validate.ps1
```

Then read the log, which has one line per event. It never contains the webhook, prompts or replies.

```powershell
Get-Content "$HOME\.claude\hooks\claudepulse\logs\claudepulse.log" -Tail 20
```

## What the log lines mean

| Log line | Meaning | What to do |
| :--- | :--- | :--- |
| `sent` | Discord accepted the message | Check that you are looking at the right channel, and its notification settings |
| `SKIPPED no valid webhook is stored` | The hook ran, but there is no usable webhook | `.\Install.cmd -ResetWebhook` |
| `FAILED status=404` or `401` | The webhook was deleted or its token is wrong | Create a new one, then `.\Install.cmd -ResetWebhook` |
| `FAILED status=429` | Discord was still rate limiting after the retries | Switch off some messages in `config.json` |
| `FAILED status=500` or higher | Discord had a problem | Wait; later events are sent as normal |
| `FAILED status=0 reason=NameResolutionFailure` | No internet or DNS | Check the connection |
| `FAILED status=0 reason=ConnectFailure` or `Timeout` | A firewall, VPN or proxy may be blocking discord.com | Allow `powershell.exe` to reach discord.com on port 443 |
| `handler error CryptographicException` | The webhook was encrypted by another Windows account, or your profile was reset | `.\Install.cmd -ResetWebhook` |
| `config.json is missing or invalid` | All messages are switched on until it is fixed | Correct the JSON, or delete the file and run `Install.cmd` |

## The installer stops

| Message | What to do |
| :--- | :--- |
| Extract the whole zip to a folder first | Right-click the zip, choose Extract All, then run `Install.cmd` from the new folder |
| `running scripts is disabled` or `not digitally signed` | You ran a `.ps1` file directly. Use `Install.cmd` |
| `needs 2.1.145 or later` | Update Claude Desktop, or run `claude update` if it names the claude command |
| `.claude does not exist` | Open Claude Desktop, start one Code session, then try again |
| `is not valid JSON, or has two names that differ only in upper and lower case` | Fix `settings.json` as described. Nothing was changed |
| `Group Policy ... blocks local scripts` | Your organization only allows signed scripts, so ClaudePulse cannot run on this PC |
| `Discord does not recognise that webhook` | Copy the URL again with Copy Webhook URL |

## The log has no line for my session

The hook did not run. Check these in order:

1. It must be a local session in the Code tab. Chat, Cowork, cloud and SSH sessions are not covered.
2. Start a new session. Open sessions normally notice the change, but not always.
3. Look for `disableAllHooks` in your user settings and in the project's `.claude\settings.json`.
4. On a work PC, an administrator may restrict hooks or unsigned scripts.

## I got no TASK COMPLETED

- You stopped Claude yourself. Claude Code does not run the Stop hook after an interruption.
- The turn ended with an API error, so you got TASK FAILED instead.
- Claude Desktop was closed, or a one-shot `claude -p` command ended, within a second or two of the reply. Background hooks are cancelled when Claude exits.

## I got no APPROVAL REQUIRED

It is sent only when Claude is waiting for you. In auto mode, Claude approves or denies most actions itself, and those send nothing.

## The name or mention is wrong

- `@unknown-user`, or a number instead of a name: the user ID is wrong, or that person is not on the server. Copy the ID again as described in [SETUP.md](SETUP.md#say-whose-messages-these-are).
- The name appears but does not ping you: it is a plain name, not a user ID. TASK STARTED and tool errors never ping.
- The mention looks right but you get no alert: check that you can see the channel, that the server is not muted, and that Discord allows notifications for @mentions.
- To change it, run `.\Install.cmd -User <your ID or name>`.

## There are too many messages

If you share a channel, set the server's notifications to **Only @mentions** in Discord, so you are alerted only about your own Claude.


Set `toolFailures` or `started` to `false` in `config.json`. See [SETUP.md](SETUP.md#choose-which-messages-you-get).

A request that starts background work can send TASK COMPLETED twice: once when Claude first replies, noting what is still running, and again after it reads the result.

## Messages arrive out of order

Each event is sent separately, so two that happen within a second can swap places. The time in the message is when the event happened.

## Restore my settings

Every change to `settings.json` leaves a backup beside it. List them, newest first:

```powershell
Get-ChildItem "$HOME\.claude\settings.json.claudepulse-*.bak" | Sort-Object LastWriteTime -Descending
```

Copy the one you want over `settings.json`. This also undoes any other settings changes made since that backup.

## The webhook URL leaked

Delete the webhook in Discord, which stops it working immediately. Then create a new one and run `.\Install.cmd -ResetWebhook`.

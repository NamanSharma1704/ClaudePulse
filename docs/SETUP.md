# Setup on Windows

You need Windows 10 or 11, Claude Code 2.1.145 or later (in Claude Desktop or a terminal), and a Discord server where you can manage webhooks. Use your normal Windows account; administrator rights are not needed.

## 1. Create the Discord webhook

1. In Discord, open the settings of the channel that should get the messages.
2. Go to Integrations, then Webhooks, and choose New Webhook.
3. Name it, for example ClaudePulse, and choose Copy Webhook URL.

Anyone who has this URL can post to your channel, so treat it like a password. Don't paste it into a Claude session.

A private channel is a good choice, because the messages include your folder names. If several people share a channel, the messages do not say whose PC they came from; give each person their own webhook with their name on it.

## 2. Install

1. [Download the zip](https://github.com/NamanSharma1704/ClaudePulse/archive/refs/heads/main.zip) and extract all of it to a folder. Running it from inside the zip does not work.
2. Double-click `Install.cmd`.
3. Paste the webhook URL when asked. It stays hidden as you type.

Windows may warn you about a file from the internet. The scripts are plain text, so you can open them in Notepad before you decide to continue.

The installer checks the webhook with Discord, sets everything up, runs its checks, and posts four sample messages to your channel. "ClaudePulse is ready" means that all of it worked.

The installer makes three changes:

- It copies the handler to `%USERPROFILE%\.claude\hooks\claudepulse`.
- It adds five hook entries to `%USERPROFILE%\.claude\settings.json`. Everything else in that file keeps its value, and the previous version is saved next to it as `settings.json.claudepulse-<time>.bak`.
- It stores the encrypted webhook in the user environment variable `CLAUDEPULSE_DISCORD_WEBHOOK`.

If `settings.json` is not valid JSON, the installer stops before changing anything.

## 3. Try it for real

Send any request in the Code tab. You should see TASK STARTED, then TASK COMPLETED. For APPROVAL REQUIRED, ask for something that needs permission while the session is set to ask first.

Sessions that are already open normally pick up the hooks on their next request. If one doesn't, start a new session.

## Choose which messages you get

Edit `%USERPROFILE%\.claude\hooks\claudepulse\config.json` and set any of these to `false`. Changes apply from the next event.

| Setting | Controls |
| :--- | :--- |
| `started` | TASK STARTED |
| `completed` | TASK COMPLETED |
| `approval` | APPROVAL REQUIRED |
| `failed` | TASK FAILED, for API errors |
| `toolFailures` | TASK FAILED (tool error) |

## Change the webhook

Open a terminal in the ClaudePulse folder and run:

```powershell
.\Install.cmd -ResetWebhook
```

No restart is needed. Delete the old webhook in Discord as well.

## Check it or send the samples again

Double-clicking `Install.cmd` again is safe and repeats every check. To run one part only:

```powershell
powershell -ExecutionPolicy Bypass -File .\Validate.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-Notifications.ps1 -Event Approval
```

The first contacts Discord to confirm that the webhook exists, but posts nothing. For the second, the types are `Started`, `Completed`, `Approval`, `Failed` and `All`.

## Update

Extract the new version and double-click its `Install.cmd`. It replaces the handler, keeps your `config.json` and stored webhook, and does not add the hooks twice.

## Uninstall

Double-click `Uninstall.cmd`. It removes the five hook entries, the handler folder with its logs, and the stored webhook. Your other hooks and settings stay. If you plan to reinstall, run `.\Uninstall.cmd -KeepWebhook` instead.

The `.bak` files stay in `%USERPROFILE%\.claude`; delete them when you no longer want them. To revoke the webhook itself, delete it in Discord.

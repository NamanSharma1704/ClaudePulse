# Setup guide

This guide takes you from nothing to working notifications. You don't need to have used Discord before, and you don't need to know any programming.

If you already have a Discord server, skip to [Step 3](#step-3-make-a-channel-for-the-messages).

## Contents

- [What you need](#what-you-need)
- [Words used in this guide](#words-used-in-this-guide)
- [Step 1: Get Discord](#step-1-get-discord)
- [Step 2: Make your own server](#step-2-make-your-own-server)
- [Step 3: Make a channel for the messages](#step-3-make-a-channel-for-the-messages)
- [Step 4: Create the webhook](#step-4-create-the-webhook)
- [Step 5: Turn on Discord notifications](#step-5-turn-on-discord-notifications)
- [Step 6: Get Claude ready](#step-6-get-claude-ready)
- [Step 7: Download ClaudePulse](#step-7-download-claudepulse)
- [Step 8: Install it](#step-8-install-it)
- [Step 9: Try it for real](#step-9-try-it-for-real)
- [What each message means](#what-each-message-means)
- [Choose which messages you get](#choose-which-messages-you-get)
- [Change the webhook](#change-the-webhook)
- [Check it or send the samples again](#check-it-or-send-the-samples-again)
- [Share a server with other people](#share-a-server-with-other-people)
- [Use it on another PC](#use-it-on-another-pc)
- [Update](#update)
- [Uninstall](#uninstall)
- [What the installer changes on your PC](#what-the-installer-changes-on-your-pc)

## What you need

- A PC with Windows 10 or 11. Your normal Windows account is enough; you don't need administrator rights.
- Claude Desktop with the Code tab, or Claude Code in a terminal. The Claude Code version must be 2.1.145 or later.
- A free Discord account. Step 1 covers this.

ClaudePulse reports on Claude Code sessions that run on your PC. It does not cover ordinary chats in the Chat tab, Cowork, or sessions that run in the cloud.

## Words used in this guide

| Word | What it means |
| :--- | :--- |
| Discord server | Your own space in Discord. It is free, and you don't have to host or run anything |
| Channel | One conversation inside a server. ClaudePulse posts its messages in a channel |
| Webhook | A private web address that lets a program post messages in one channel |
| Session | One conversation with Claude in the Code tab |
| Hook | A feature of Claude Code that runs a small program when something happens |

## Step 1: Get Discord

1. Go to [discord.com](https://discord.com) and create an account. You can use Discord in the browser or download the Windows app; both work the same way here.
2. Discord sends you an email to confirm your address. Open it and confirm.
3. If you want the messages on your phone, install the Discord app from your phone's app store and sign in with the same account.

Do steps 2 to 4 on your PC. The phone app may not have the webhook settings.

## Step 2: Make your own server

A server of your own keeps these messages away from everything else, and nobody can see it unless you invite them.

1. In Discord, look at the column of round icons on the far left. Click the **+** icon, called **Add a Server**.
2. Click **Create My Own**.
3. Discord asks who the server is for. Click **For me and my friends**, or skip the question.
4. Type a name, for example `Claude`, and click **Create**.

Your new server opens. It already has a text channel called `general`.

Discord changes its screens from time to time. If a button has a different name, look for the closest match, or see Discord's own page on [creating a server](https://support.discord.com/hc/en-us/articles/204849977).

## Step 3: Make a channel for the messages

On a new server of your own you can use `general` and skip this step. A separate channel is better if other people are on the server.

1. Click the server's name at the top left and choose **Create Channel**.
2. Pick **Text** as the type and give it a name, for example `claude-updates`.
3. If other people are on the server, turn on **Private Channel**. The messages include the names of your project folders, which you may not want to share.
4. Finish creating the channel.

## Step 4: Create the webhook

The webhook is the address that ClaudePulse sends its messages to.

1. Click the server's name at the top left and choose **Server Settings**.
2. In the list on the left, click **Integrations**.
3. Click **Create Webhook**. If you see **Webhooks** instead, click that, then **New Webhook**.
4. Discord creates a webhook with a name it made up. Click it to open its settings.
5. Change the name to `ClaudePulse`. This is the name you will see next to each message. Discord does not allow names that contain "discord" or "clyde".
6. Under **Channel**, choose the channel from step 3.
7. If a **Save Changes** button appears, click it.
8. Click **Copy Webhook URL**. The address is now on your clipboard, ready to paste in step 8.

A webhook URL looks like this, with a long number and a long mix of letters and digits at the end:

```
https://discord.com/api/webhooks/123456789012345678/AbCdEf...
```

**Treat this address like a password.** Anyone who has it can post in your channel. Don't put it in a screenshot, a channel or a Claude session. If it gets out, delete the webhook in Discord and create a new one.

If you don't see **Integrations**, you are on a server that belongs to someone else. Ask the owner to create a webhook for you, as described in [Share a server with other people](#share-a-server-with-other-people), or use your own server from step 2.

Discord's own page on this is [Intro to Webhooks](https://support.discord.com/hc/en-us/articles/228383668).

## Step 5: Turn on Discord notifications

Unless a message @mentions you, Discord only alerts you if it is set to alert you for every message.

1. Right-click your server's icon on the left and choose **Notification Settings**.
2. Select **All Messages**. If you share the channel with other ClaudePulse users, select **Only @mentions** instead, and enter your user ID in step 8.
3. Make sure **Mute** is off for the server.

On your phone, allow notifications when the Discord app asks. If you said no earlier, turn them on for Discord in the phone's own settings.

While you are using Discord on your PC, Discord may hold back notifications on your phone. If they arrive late or not at all, look in Discord's **User Settings**, under **Notifications**, for **Push Notification Inactive Timeout** and choose the shortest time.

## Step 6: Get Claude ready

ClaudePulse adds itself to Claude Code's settings, so Claude Code has to have run at least once.

1. Open Claude Desktop and sign in.
2. Open the **Code** tab.
3. Pick any folder on your PC, start a session, and send a short message such as `hello`.

If you have used the Code tab before, you can skip this step.

## Step 7: Download ClaudePulse

1. [Download the zip](https://github.com/NamanSharma1704/ClaudePulse/archive/refs/heads/main.zip). It is called `ClaudePulse-main.zip` and usually lands in your Downloads folder.
2. Right-click the zip and choose **Extract All**, then **Extract**.
3. Open the new `ClaudePulse-main` folder. You may find another folder with the same name inside it; open that one too.

You are in the right place when you see folders called `docs`, `src` and `tests`.

Don't run anything from inside the zip itself. The installer needs the other files next to it.

## Step 8: Install it

### Start the installer

Windows often hides the ends of file names, so you may see two files that are both called **Install**. Open the one whose type is **Windows Command Script**. With file name extensions showing, that is `Install.cmd`.

Double-click it.

Windows may warn you, because the file came from the internet. The scripts are plain text, so you can right-click any of them and open it in Notepad to see what it does. If you are happy to continue:

- If a box says "Windows protected your PC", click **More info**, then **Run anyway**.
- If a box asks whether you want to run or open the file, click **Run** or **Open**.
- If Windows blocks it and offers no way to continue, close the box. Right-click the zip from step 7, choose **Properties**, tick **Unblock**, click **OK**, and extract it again.

### Paste the webhook

A window with text opens:

```
Paste your Discord webhook URL. It stays hidden as you type.
Webhook URL:
```

Press **Ctrl+V** to paste, or right-click inside the window if that does nothing. You will see stars instead of the address, which is how it should be. Press **Enter**.

If you copied something else since step 4, go back to Discord and click **Copy Webhook URL** again first.

### Say whose messages these are

The installer then asks one more question:

```
Whose messages are these? This helps when several people share a Discord server.
Enter your Discord user ID to be @mentioned, or just a name. Press Enter to skip.
User ID or name:
```

If you are the only person on the server, press **Enter** to skip it.

If you share the server, use your Discord user ID. It is a long number, not your username, and it lets Discord ping you. Leave the installer open and get it like this:

1. In Discord, click the gear icon next to your name at the bottom left to open **User Settings**.
2. Click **Advanced** and turn on **Developer Mode**. This only adds a few menu entries for copying IDs.
3. Close the settings. Right-click your own name, in the member list or on a message you wrote, and click **Copy User ID**.
4. Go back to the installer, paste the number and press **Enter**.

You can also type a plain name, such as `Sam`. It appears in your messages but cannot ping you.

### Wait for the checks

The installer now does everything else. When it works, the window looks like this. The text in your window may name different folders and versions, and the INFO line is missing if you skipped the last question.

```
Webhook stored, encrypted for your Windows account, in CLAUDEPULSE_DISCORD_WEBHOOK.
Handler installed in C:\Users\You\.claude\hooks\claudepulse
Hooks registered. Previous settings saved as C:\Users\You\.claude\settings.json.claudepulse-20260101-120000-000.bak

Checking the installation...
[ OK ] Claude Desktop runs Claude Code 2.1.355
[ OK ] settings.json is valid
[ OK ] Hooks are not switched off
[ OK ] UserPromptSubmit hook is registered once
[ OK ] Stop hook is registered once
[ OK ] PermissionRequest hook is registered once
[ OK ] StopFailure hook is registered once
[ OK ] PostToolUseFailure hook is registered once
[ OK ] common.ps1 is installed and current
[ OK ] notify.ps1 is installed and current
[ OK ] config.json is valid
[INFO] Messages mention the Discord user 123456789012345678
[ OK ] Group Policy allows local scripts
[ OK ] A webhook is stored
[ OK ] The webhook can be read and is a Discord URL
[ OK ] Discord accepts the webhook

All checks passed.

Sending four sample messages to your Discord channel...
[ OK ] Started delivered
[ OK ] Approval delivered
[ OK ] Completed delivered
[ OK ] Failed delivered

ClaudePulse is ready.
Press any key to continue . . .
```

Look at your Discord channel. There should be four new messages. They are only samples, so the one that says TASK FAILED does not mean that anything is wrong.

Press any key to close the window. You can delete the zip and the extracted folder now, or keep the folder for changing the webhook or uninstalling later.

### If it stops with an error

Nothing is broken, and you can run `Install.cmd` as often as you like. These are the most common messages:

| Message | What to do |
| :--- | :--- |
| `That is not a Discord webhook URL` | Something else was on the clipboard. Click **Copy Webhook URL** in Discord and try again |
| `Discord does not recognise that webhook` | The webhook was deleted, or part of the address is missing. Copy it again |
| `.claude does not exist` | Do [Step 6](#step-6-get-claude-ready), then try again |
| `needs 2.1.145 or later` | Update Claude Desktop, then try again |
| `Extract the whole zip to a folder first` | You opened it from inside the zip. Go back to [Step 7](#step-7-download-claudepulse) |

Every other message is explained in [Troubleshooting](TROUBLESHOOTING.md#the-installer-stops).

## Step 9: Try it for real

1. In Claude Desktop, open the **Code** tab and start a new session.
2. Send a message, for example `What files are in this folder?`
3. In Discord you should see 🚀 **TASK STARTED** right away, and ✅ **TASK COMPLETED** when Claude finishes.
4. To see 🔐 **APPROVAL REQUIRED**, ask Claude: `Ask me a multiple choice question.` The message arrives when the question appears on your screen.

A message in the channel looks like this:

```
ClaudePulse
✅ TASK COMPLETED in my-project

  Claude finished responding.
  Project       Session
  my-project    3f2a9c1e
```

Discord adds the time below it. If nothing arrives, go to [Troubleshooting](TROUBLESHOOTING.md).

That's it. ClaudePulse now works in every local Claude Code session, including after you restart your PC. There is nothing to keep open.

## What each message means

| Message | What happened | What to do |
| :--- | :--- | :--- |
| 🚀 TASK STARTED | Claude received your request | Nothing |
| ✅ TASK COMPLETED | Claude finished its reply | Go and read it |
| 🔐 APPROVAL REQUIRED | Claude has stopped and is waiting for you | Open Claude and answer |
| ❌ TASK FAILED | Claude's service returned an error, such as a usage limit or an expired sign-in | Open Claude; the message says which kind of error it was |
| ⚠️ TASK FAILED (tool error) | One command or tool failed while Claude was working | Usually nothing. Claude often fixes this itself, and TASK COMPLETED follows |

If you entered a user ID or name, each message ends with it, for example "for @sam".

**Project** is the name of the folder Claude is working in. **Session** is a short code that tells sessions apart when you have several open.

If you stop Claude yourself, no completed message is sent.

Your prompts, Claude's replies, your code and your files are never sent to Discord.

## Choose which messages you get

You get all of them at first. To switch some off:

1. Press **Windows key + R**.
2. Paste this line and press **Enter**. The file opens in Notepad.

   ```
   notepad %USERPROFILE%\.claude\hooks\claudepulse\config.json
   ```

3. Change `true` to `false` for each message you don't want. Leave the quotes and commas as they are.
4. Save with **Ctrl+S** and close Notepad.

This example switches off the started and tool error messages:

```json
{
  "started": false,
  "completed": true,
  "approval": true,
  "failed": true,
  "toolFailures": false,
  "user": ""
}
```

| Setting | Controls |
| :--- | :--- |
| `started` | 🚀 TASK STARTED |
| `completed` | ✅ TASK COMPLETED |
| `approval` | 🔐 APPROVAL REQUIRED |
| `failed` | ❌ TASK FAILED |
| `toolFailures` | ⚠️ TASK FAILED (tool error) |
| `user` | Whose messages these are: a Discord user ID or a name, in quotes. Leave it empty for none |

The change applies from the next message. You don't need to restart anything.

## Change the webhook

Do this if you want to use another channel, or if someone else got hold of the address.

1. Create a new webhook as in [Step 4](#step-4-create-the-webhook) and copy its URL.
2. Open the ClaudePulse folder from step 7. Download it again if you deleted it.
3. Click the address bar at the top of the folder window, type `powershell` and press **Enter**. A blue or black window opens in that folder.
4. Paste this line and press **Enter**:

   ```powershell
   .\Install.cmd -ResetWebhook
   ```

5. Paste the new webhook URL when asked.
6. In Discord, open **Server Settings**, then **Integrations**, then the old webhook, and delete it.

You don't need to restart Claude.

If you only want the messages in a different channel of the same server, there is a shorter way. Open the webhook in Discord, pick another channel and save. The address stays the same, so there is nothing to change on your PC.

## Check it or send the samples again

Double-click `Install.cmd` again. It keeps your webhook and your choices, repeats every check, and sends the samples again.

To run only one part, open a window in the ClaudePulse folder as in [Change the webhook](#change-the-webhook), steps 2 and 3. This checks everything without posting a message:

```powershell
powershell -ExecutionPolicy Bypass -File .\Validate.ps1
```

This sends one sample. The choices are `Started`, `Completed`, `Approval`, `Failed` and `All`:

```powershell
powershell -ExecutionPolicy Bypass -File .\Test-Notifications.ps1 -Event Approval
```

## Share a server with other people

Several people can use ClaudePulse in the same Discord server, even in the same channel. Each message then says whose it is:

```
✅ TASK COMPLETED in my-project for @sam
✅ TASK COMPLETED in their-project for @alex
```

### If it is your server

1. Invite each person. Right-click the server's icon, choose **Invite People** (it may be called **Invite to Server**), and send them the link. The link can expire, so send a new one if it stops working.
2. If the channel is private, let each person in. Right-click the channel, choose **Edit Channel**, then **Permissions**, and use **Add members or roles**.
3. Create a separate webhook for each person, as in [Step 4](#step-4-create-the-webhook), all pointing to the same channel. Send each person only their own address, in a private message. If one gets out, you can then delete it without affecting anyone else.

People can also create their own webhook if you give them the Manage Webhooks permission. That permission lets them see the server's other webhooks and their addresses too, so only give it to people you trust.

### What each person does

1. Create a Discord account if you don't have one ([Step 1](#step-1-get-discord)), then open the invite link to join the server.
2. Follow [Step 5](#step-5-turn-on-discord-notifications), but select **Only @mentions**. You are then alerted only about your own Claude.
3. Follow steps 6 to 9 on your own PC. Paste your own webhook address, and enter your own Discord user ID when the installer asks. See [Say whose messages these are](#say-whose-messages-these-are).
4. If your address gets out, or you stop using ClaudePulse, ask the server's owner to delete your webhook.

### Who gets alerted and who can read the messages

With a user ID, Discord pings only that person, and only for TASK COMPLETED, APPROVAL REQUIRED and TASK FAILED. The other messages show the name without a ping.

Everyone who can see the channel can read the messages, including the names of your project folders. If you don't want that, give each person a private channel. Discord can only alert people who can see the channel.

### Change or remove the name

Open a window in the ClaudePulse folder as in [Change the webhook](#change-the-webhook), steps 2 and 3, and run this with your own ID or name:

```powershell
.\Install.cmd -User 123456789012345678
```

To remove it, use `-User " "`, with a space between the quotes.

## Use it on another PC

ClaudePulse is installed for one Windows account on one PC. Repeat steps 6 to 8 on each PC, and in each Windows account, that should send messages. Enter the same user ID each time if you want to be mentioned.

To see which PC a message came from, create a separate webhook for each one and name it in Discord, for example `ClaudePulse laptop`. That name appears as the sender.

## Update

1. Download and extract the new version as in [Step 7](#step-7-download-claudepulse).
2. Double-click its `Install.cmd`.

It keeps your webhook and your choices. If your old version did not ask whose messages these are, it asks once.

## Uninstall

1. Open the ClaudePulse folder from step 7. Download it again if you deleted it.
2. Double-click `Uninstall.cmd`. If you see two files called **Uninstall**, it is the one whose type is **Windows Command Script**.
3. In Discord, open **Server Settings**, then **Integrations**, then the webhook, and delete it. After that, the address no longer works for anyone.

Your other Claude settings stay as they are.

If you plan to install it again later, you can keep the stored webhook by running `.\Uninstall.cmd -KeepWebhook` in a window opened in that folder.

## What the installer changes on your PC

You don't need this part to use ClaudePulse. It is here so you know exactly what was added.

- It copies the program to `%USERPROFILE%\.claude\hooks\claudepulse`. Its log is in the `logs` folder there.
- It adds five entries to Claude's settings file, `%USERPROFILE%\.claude\settings.json`. Everything else in that file keeps its value. The previous version is saved next to it, with a name that ends in `.bak`.
- It stores the webhook in a Windows environment variable called `CLAUDEPULSE_DISCORD_WEBHOOK`, encrypted so that other Windows accounts cannot read it.

If the settings file is damaged, the installer stops before it changes anything.

Uninstalling removes all three, but leaves the `.bak` files. You can delete those when you no longer want them.

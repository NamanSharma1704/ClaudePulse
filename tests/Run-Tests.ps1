#Requires -PSEdition Desktop
<#
.SYNOPSIS
Offline tests for ClaudePulse. Uses temporary folders and a mock Discord on this computer.
.DESCRIPTION
Never touches your real Claude settings, your stored webhook or Discord. Takes about a minute.
.PARAMETER Part
Runs only the settings checks or only the handler checks. The two can run at the same time.
#>
param([ValidateSet('All', 'Settings', 'Handler')][string]$Part = 'All')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
. "$root\src\common.ps1"
. "$root\src\settings.ps1"
# The space, apostrophe, accent and Japanese letters stand in for other people's user names.
$temp = Join-Path ([IO.Path]::GetTempPath()) ("claudepulse-tests-$([Guid]::NewGuid().ToString('N').Substring(0, 8)) Zo$([char]0xEB) O'Neil & Co $([char]0x65E5)$([char]0x672C)")
[void][IO.Directory]::CreateDirectory($temp)
$utf8 = New-Object Text.UTF8Encoding($false)
$script:passed = 0
$script:failures = @()

function Assert([string]$Name, [scriptblock]$Check) {
    $ok = $false
    try { $ok = [bool](& $Check) } catch { }
    if ($ok) { $script:passed++; Write-Host "  pass  $Name" }
    else { $script:failures += $Name; Write-Host "  FAIL  $Name" -ForegroundColor Red }
}
function New-ClaudeDir([string]$Name, $Settings) {
    $dir = Join-Path $temp $Name
    [void][IO.Directory]::CreateDirectory($dir)
    if ($null -ne $Settings) { [IO.File]::WriteAllBytes("$dir\settings.json", [byte[]]$Settings) }
    $dir
}
function Get-Hash([string]$Path) { (Get-FileHash -LiteralPath $Path).Hash }
function Get-OurCount([string]$Dir) {
    $hooks = (Read-PulseSettings "$Dir\settings.json").Data.hooks
    ($PulseHookEvents | ForEach-Object { $name = $_; @($hooks.$name | ForEach-Object { $_.hooks } | Where-Object { $_ -and (Test-PulseHook $_) }).Count }) -join ','
}
function Install([string]$Dir) { & "$root\Install.ps1" -ClaudeDir $Dir -SkipWebhook *> "$temp\last.txt"; $LASTEXITCODE }
function Uninstall([string]$Dir) { & "$root\Uninstall.ps1" -ClaudeDir $Dir -KeepWebhook *> "$temp\last.txt"; $LASTEXITCODE }

$listener = $null; $server = $null
try {
if ($Part -ne 'Handler') {
# ---------------------------------------------------------------- installer
Write-Host 'Settings, install and uninstall'
$global:LASTEXITCODE = 0

$rich = @'
{
  "permissions": {
    "allow": [
      "Bash(git log --format='%h <%an>' && echo \"hi\")"
    ],
    "deny": []
  },
  "env": {},
  "ratio": 0.25,
  "big": 9007199254740991,
  "none": null,
  "greeting": "caf\u00e9 \u65e5\u672c \ud83d\ude80 tab\there",
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "[ ! -f \"C:\\\\x\" ] || echo it's",
            "timeout": 30
          }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          {
            "type": "command",
            "command": "lint"
          }
        ]
      }
    ]
  }
}
'@ -replace "`r", ''
# Real files hold the characters themselves, as Claude Code writes them.
$rich = $rich.Replace('\u00e9', [string][char]0xE9).Replace('\u65e5\u672c', "$([char]0x65E5)$([char]0x672C)").Replace('\ud83d\ude80', [char]::ConvertFromUtf32(0x1F680))

$layouts = [ordered]@{
    'LF'             = $utf8.GetBytes($rich)
    'CRLF, BOM, EOL' = [byte[]](0xEF, 0xBB, 0xBF) + $utf8.GetBytes($rich.Replace("`n", "`r`n") + "`r`n")
}
foreach ($layout in $layouts.Keys) {
    $dir = New-ClaudeDir "rich$($layout.Length)" $layouts[$layout]
    $file = "$dir\settings.json"
    $original = Get-Hash $file
    $code = Install $dir
    $data = (Read-PulseSettings $file).Data
    Assert "[$layout] install registers each hook once" { $code -eq 0 -and (Get-OurCount $dir) -eq '1,1,1,1,1' }
    Assert "[$layout] existing hooks and settings are kept" { @($data.hooks.Stop).Count -eq 2 -and $data.hooks.Stop[0].hooks[0].timeout -eq 30 -and
        $data.hooks.PostToolUse[0].hooks[0].command -eq 'lint' -and $data.big -eq 9007199254740991 -and $data.permissions.allow.Count -eq 1 }
    Assert "[$layout] a backup of the original is saved" { (Get-ChildItem "$file.claudepulse-*.bak" | ForEach-Object { Get-Hash $_.FullName }) -contains $original }
    $first = Get-Hash $file
    [IO.File]::WriteAllText("$dir\hooks\claudepulse\config.json", '{"started":false,"completed":true,"approval":true,"failed":true,"toolFailures":true}')
    [void](Install $dir)
    Assert "[$layout] installing again changes nothing" { (Get-Hash $file) -eq $first }
    Assert "[$layout] installing again keeps config.json" { [IO.File]::ReadAllText("$dir\hooks\claudepulse\config.json") -match '"started":false' }
    [IO.File]::WriteAllText("$dir\hooks\mine.ps1", 'x')
    $code = Uninstall $dir
    Assert "[$layout] uninstall restores the file byte for byte" { $code -eq 0 -and (Get-Hash $file) -eq $original }
    Assert "[$layout] uninstall removes only our folder" { -not (Test-Path "$dir\hooks\claudepulse") -and (Test-Path "$dir\hooks\mine.ps1") }
}

$dir = New-ClaudeDir 'fresh' $null
Assert 'install works with no settings.json' { (Install $dir) -eq 0 -and (Get-OurCount $dir) -eq '1,1,1,1,1' }
Assert 'uninstall twice is harmless' { (Uninstall $dir) -eq 0 -and (Uninstall $dir) -eq 0 -and -not (Test-Path "$dir\hooks") }

$dir = New-ClaudeDir 'user' $null
[void](Install $dir)
$config = "$dir\hooks\claudepulse\config.json"
[IO.File]::WriteAllText($config, '{"started":false,"completed":true,"approval":true,"failed":true,"toolFailures":true}')
& "$root\Install.ps1" -ClaudeDir $dir -SkipWebhook -User " Zo$([char]0xEB) " *> "$temp\last.txt"
Assert '-User saves the name and keeps the other choices' { $c = [IO.File]::ReadAllText($config) | ConvertFrom-Json; $c.user -ceq "Zo$([char]0xEB)" -and $c.started -eq $false -and $c.completed }
[void](Install $dir)
Assert 'updating keeps the name' { ([IO.File]::ReadAllText($config) | ConvertFrom-Json).user -ceq "Zo$([char]0xEB)" }

$dir = New-ClaudeDir 'empty' @()
Assert 'install works with an empty settings.json' { (Install $dir) -eq 0 -and (Get-OurCount $dir) -eq '1,1,1,1,1' }

$dir = New-ClaudeDir 'broken' ($utf8.GetBytes('{ "a": 1, // comment'))
$before = Get-Hash "$dir\settings.json"
Assert 'install refuses a broken settings.json and changes nothing' { (Install $dir) -eq 1 -and (Get-Hash "$dir\settings.json") -eq $before -and -not (Test-Path "$dir\hooks") }

$dir = New-ClaudeDir 'casing' ($utf8.GetBytes('{ "env": { "http_proxy": "a", "HTTP_PROXY": "b" } }'))
$casing = Get-Hash "$dir\settings.json"
Assert 'install refuses names that differ only in case and changes nothing' { (Install $dir) -eq 1 -and (Get-Hash "$dir\settings.json") -eq $casing }

$path = $env:PATH
try {
    [void][IO.Directory]::CreateDirectory("$temp\bin")
    $env:PATH = "$temp\bin;$path"
    $dir = New-ClaudeDir 'version' $null
    [IO.File]::WriteAllText("$temp\bin\claude.cmd", "@echo 2.1.138 (Claude Code)")
    Assert 'install refuses an outdated Claude Code and changes nothing' { (Install $dir) -eq 1 -and -not (Get-ChildItem -LiteralPath $dir) }
    [IO.File]::WriteAllText("$temp\bin\claude.cmd", "@echo 2.1.145 (Claude Code)")
    Assert 'install accepts the oldest supported Claude Code' { (Install $dir) -eq 0 -and (Get-OurCount $dir) -eq '1,1,1,1,1' }
} finally { $env:PATH = $path }

$dir = New-ClaudeDir 'dupes' $null
[void](Install $dir)
$settings = Read-PulseSettings "$dir\settings.json"
$settings.Data.hooks.Stop = @($settings.Data.hooks.Stop) * 3
[void](Save-PulseSettings $settings)
[void](Install $dir)
Assert 'install repairs duplicate registrations' { (Get-OurCount $dir) -eq '1,1,1,1,1' }

$settings = Read-PulseSettings "$dir\settings.json"
[IO.File]::WriteAllText("$dir\settings.json", '{"changed":true}')
$refused = $false
try { [void](Save-PulseSettings $settings) } catch { $refused = $true }
Assert 'a change made by Claude at the same moment is not overwritten' { $refused -and [IO.File]::ReadAllText("$dir\settings.json") -eq '{"changed":true}' }

$real = Join-Path $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { "$HOME\.claude" }) 'settings.json'
if (Test-Path -LiteralPath $real) {
    $dir = New-ClaudeDir 'real' ([IO.File]::ReadAllBytes($real))
    $settings = (Read-PulseSettings $real).Data
    Remove-PulseHooks $settings
    [void](Install $dir)
    $copy = (Read-PulseSettings "$dir\settings.json").Data
    Remove-PulseHooks $copy
    Assert 'a copy of your own settings.json keeps every value' { (ConvertTo-PulseJson $copy) -ceq (ConvertTo-PulseJson $settings) }
}

# ---------------------------------------------------------------- webhook
Write-Host 'Webhook storage'
$token = 'aB3_-' * 13 + 'xyz'
$sample = "https://discord.com/api/webhooks/123456789012345678/$token"
$protected = Protect-PulseUrl $sample
Assert 'the webhook survives encryption' { (Unprotect-PulseUrl $protected) -ceq $sample }
Assert 'the stored value does not contain the webhook' { $protected -like 'dpapi:*' -and -not $protected.Contains($token) -and $protected -notmatch 'discord' }
$bad = 'http://discord.com/api/webhooks/123456789012345678/' + $token, "https://discord.com.evil.test/api/webhooks/123456789012345678/$token",
    "https://evil.test/?https://discord.com/api/webhooks/123456789012345678/$token", "$sample?x=1", 'https://discord.com/api/webhooks/123/short', ''
Assert 'only Discord webhook URLs are accepted' { (Test-PulseUrl $sample) -and -not ($bad | Where-Object { Test-PulseUrl $_ }) }

}
if ($Part -ne 'Settings') {
# ---------------------------------------------------------------- mock Discord
$port = 0
$probe = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0)
$probe.Start(); $port = $probe.LocalEndpoint.Port; $probe.Stop()
$requests = [Collections.ArrayList]::Synchronized((New-Object Collections.ArrayList))
$listener = New-Object Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")
$listener.Start()
$server = [PowerShell]::Create().AddScript({
        param($listener, $requests)
        $held = @()
        while ($listener.IsListening) {
            try { $context = $listener.GetContext() } catch { break }
            $kind, $case = $context.Request.Url.AbsolutePath.Trim('/') -split '/'
            $body = (New-Object IO.StreamReader($context.Request.InputStream, [Text.Encoding]::UTF8)).ReadToEnd()
            [void]$requests.Add([pscustomobject]@{ Kind = $kind; Case = $case; Body = $body; Method = $context.Request.HttpMethod })
            if ($kind -eq 'hang') { $held += $context; continue }
            $seen = @($requests | Where-Object { $_.Case -eq $case }).Count
            $context.Response.StatusCode = switch ($kind) {
                'limit' { if ($seen -eq 1) { $context.Response.AddHeader('Retry-After', '0.5'); 429 } else { 200 } }
                'down' { 500 } 'gone' { 404 } 'moved' { $context.Response.AddHeader('Location', '/ok/followed'); 302 } default { 200 }
            }
            $context.Response.Close()
        }
    }).AddArgument($listener).AddArgument($requests)
[void]$server.BeginInvoke()

# ---------------------------------------------------------------- handler
# Runs the exact command that the installer registered. The copy looks for a webhook
# variable that does not exist, so a test can never reach your real channel.
function New-Handler([string]$Name) {
    $dir = New-ClaudeDir $Name $null
    [void](Install $dir)
    $common = "$dir\hooks\claudepulse\common.ps1"
    [IO.File]::WriteAllText($common, [IO.File]::ReadAllText($common).Replace('CLAUDEPULSE_DISCORD_WEBHOOK', 'CLAUDEPULSE_SELFTEST_UNSET'))
    $dir
}
function Start-Handler([string]$Dir, [string]$Url, $Payload) {
    $hook = (Read-PulseSettings "$Dir\settings.json").Data.hooks.Stop[0].hooks[0]
    $start = New-Object Diagnostics.ProcessStartInfo($hook.command, (($hook.args | ForEach-Object { "`"$_`"" }) -join ' '))
    $start.UseShellExecute = $false; $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true; $start.RedirectStandardOutput = $true; $start.RedirectStandardError = $true
    $start.EnvironmentVariables['CLAUDEPULSE_TEST_URL'] = $Url
    $process = [Diagnostics.Process]::Start($start)
    $text = if ($Payload -is [string]) { $Payload } else { $Payload | ConvertTo-Json -Depth 8 -Compress }
    $bytes = $utf8.GetBytes($text)
    try { $process.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length) } catch { }
    $process.StandardInput.Close()
    $process
}

$canary = 'CANARY' + [Guid]::NewGuid().ToString('N')
function New-Event([string]$Name, [hashtable]$Extra = @{}) {
    $event = @{
        session_id = [Guid]::NewGuid().ToString(); prompt_id = [Guid]::NewGuid().ToString(); hook_event_name = $Name
        cwd = 'D:\Work\my-project'; transcript_path = "C:\$canary.jsonl"; permission_mode = 'default'
        prompt = "$canary prompt"; last_assistant_message = "$canary reply"; error_details = "$canary details"; message = "$canary message"
        tool_input = @{ command = "$canary command"; content = "$canary source" }
    }
    foreach ($key in $Extra.Keys) { $event[$key] = $Extra[$key] }
    $event
}

$main = New-Handler 'handler'
$off = New-Handler 'handler-off'
[IO.File]::WriteAllText("$off\hooks\claudepulse\config.json", '{"started":false}')
$badConfig = New-Handler 'handler-badconfig'
[IO.File]::WriteAllText("$badConfig\hooks\claudepulse\config.json", '{oops')

# Three people who share one channel, and one who tries to be everyone
$sam = '123456789012345678'
$people = @{ id = "`"$sam`""; number = '987654321098765432'; name = '"@cool_sam_"'; hostile = '"@everyone` <@&1>"' }
$homes = @{}
foreach ($person in $people.Keys) {
    $homes[$person] = New-Handler "handler-$person"
    [IO.File]::WriteAllText("$($homes[$person])\hooks\claudepulse\config.json", "{`"user`":$($people[$person])}")
}

$twice = New-Event 'Stop'
$odd = '{"tool_input":{"a":1,"A":2,"":3,"hook_event_name":"Stop","text":"' + ('x' * 5MB) + '"},' + "`n  " + '"session_id":"odd-json","hook_event_name":"PermissionRequest","tool_name":"Write","cwd":"D:\\Work\\my-project"}'
$unicode = "D:\Work\$([char]0x65E5)$([char]0x672C) ``@everyone`` **x**"
$tasks = @{ id = '1'; status = 'running'; command = "$canary task" }, @{ id = '2'; status = 'completed' }, @{ id = '3'; status = 'running' }
$http = "http://localhost:$port"

# name, folder, URL, payload
$cases = @(
    , @('hang', $main, "$http/hang/hang", (New-Event 'Stop'))
    , @('started', $main, "$http/ok/started", (New-Event 'UserPromptSubmit'))
    , @('completed', $main, "$http/ok/completed", (New-Event 'Stop' @{ background_tasks = @() }))
    , @('approval', $main, "$http/ok/approval", (New-Event 'PermissionRequest' @{ tool_name = 'Bash' }))
    , @('failed', $main, "$http/ok/failed", (New-Event 'StopFailure' @{ error = 'rate_limit' }))
    , @('toolfail', $main, "$http/ok/toolfail", (New-Event 'PostToolUseFailure' @{ tool_name = 'Bash'; error = "Exit code 1 $canary"; is_interrupt = $false }))
    , @('unknownerror', $main, "$http/ok/unknownerror", (New-Event 'StopFailure' @{ error = "$canary code" }))
    , @('background', $main, "$http/ok/background", (New-Event 'Stop' @{ background_tasks = $tasks }))
    , @('wakeup', $main, "$http/ok/wakeup", (New-Event 'UserPromptSubmit' @{ prompt = "<task-notification>$canary" }))
    , @('question', $main, "$http/ok/question", (New-Event 'PermissionRequest' @{ tool_name = 'AskUserQuestion' }))
    , @('plan', $main, "$http/ok/plan", (New-Event 'PermissionRequest' @{ tool_name = 'ExitPlanMode' }))
    , @('mcp', $main, "$http/ok/mcp", (New-Event 'PermissionRequest' @{ tool_name = 'mcp__0a1b__send_mail' }))
    , @('interrupt', $main, "$http/ok/interrupt", (New-Event 'PostToolUseFailure' @{ tool_name = 'Bash'; is_interrupt = $true }))
    , @('other', $main, "$http/ok/other", (New-Event 'SessionStart'))
    , @('twice', $main, "$http/ok/twice", $twice)
    , @('twice', $main, "$http/ok/twice", $twice)
    , @('limit', $main, "$http/limit/limit", (New-Event 'Stop'))
    , @('down', $main, "$http/down/down", (New-Event 'Stop'))
    , @('gone', $main, "$http/gone/gone", (New-Event 'Stop'))
    , @('moved', $main, "$http/moved/moved", (New-Event 'Stop'))
    , @('refused', $main, 'http://127.0.0.1:9/ok/refused', (New-Event 'Stop' @{ session_id = 'refused1' }))
    , @('malformed', $main, "$http/ok/malformed", "{`"prompt`":`"$canary")
    , @('nothing', $main, "$http/ok/nothing", '')
    , @('odd', $main, "$http/ok/odd", $odd)
    , @('unicode', $main, "$http/ok/unicode", (New-Event 'Stop' @{ cwd = $unicode }))
    , @('worktree', $main, "$http/ok/worktree", (New-Event 'Stop' @{ cwd = 'D:\Work\shop\.claude\worktrees\brave-fox\src' }))
    , @('off', $off, "$http/ok/off", (New-Event 'UserPromptSubmit'))
    , @('offother', $off, "$http/ok/offother", (New-Event 'Stop'))
    , @('badconfig', $badConfig, "$http/ok/badconfig", (New-Event 'Stop'))
    , @('idstarted', $homes.id, "$http/ok/idstarted", (New-Event 'UserPromptSubmit'))
    , @('idcompleted', $homes.id, "$http/ok/idcompleted", (New-Event 'Stop'))
    , @('idapproval', $homes.id, "$http/ok/idapproval", (New-Event 'PermissionRequest' @{ tool_name = 'Bash' }))
    , @('idfailed', $homes.id, "$http/ok/idfailed", (New-Event 'StopFailure' @{ error = 'rate_limit' }))
    , @('idtool', $homes.id, "$http/ok/idtool", (New-Event 'PostToolUseFailure' @{ tool_name = 'Bash' }))
    , @('number', $homes.number, "$http/ok/number", (New-Event 'Stop'))
    , @('name', $homes.name, "$http/ok/name", (New-Event 'Stop'))
    , @('hostile', $homes.hostile, "$http/ok/hostile", (New-Event 'Stop'))
    , @('nowebhook', $main, 'https://example.com/ok/nowebhook', (New-Event 'Stop' @{ session_id = 'nowebhk1' }))
)
Write-Host "Handler ($($cases.Count) events, up to 8 at a time)"
$leaving = New-Handler 'handler-leaving'
$slow = Start-Handler $leaving "$http/down/leaving" (New-Event 'Stop')
while (-not ($requests | Where-Object { $_.Case -eq 'leaving' }) -and -not $slow.HasExited) { Start-Sleep -Milliseconds 50 }
[void](Uninstall $leaving)

$running = @($slow)
foreach ($case in $cases) {
    while (@($running | Where-Object { -not $_.HasExited }).Count -ge 8) { Start-Sleep -Milliseconds 50 }
    $running += Start-Handler $case[1] $case[2] $case[3]
}
$output = ''
$exits = foreach ($process in $running) {
    if (-not $process.WaitForExit(45000)) { $process.Kill(); 'timeout'; continue }
    $output += $process.StandardOutput.ReadToEnd() + $process.StandardError.ReadToEnd()
    $process.ExitCode
}

function Get-Sent([string]$Case) { , @($requests | Where-Object { $_.Case -eq $Case }) }
function Get-Message([string]$Case) { $found = Get-Sent $Case; if ($found.Count -eq 1) { $found[0].Body | ConvertFrom-Json } }
function Test-Message([string]$Case, [int]$Emoji, [string]$Title, [string]$Text) {
    $message = Get-Message $Case
    $time = [DateTimeOffset]::MinValue
    $message.content -ceq ('{0} **{1}** in `my-project`' -f [char]::ConvertFromUtf32($Emoji), $Title) -and $message.embeds[0].description -ceq $Text -and
        $message.embeds[0].fields[0].value -ceq '`my-project`' -and $message.embeds[0].fields[1].value -match '^`[0-9a-f-]{8}`$' -and
        [DateTimeOffset]::TryParse($message.embeds[0].timestamp, [Globalization.CultureInfo]::InvariantCulture, 'None', [ref]$time) -and
        [Math]::Abs(([DateTimeOffset]::UtcNow - $time).TotalMinutes) -lt 5
}
$log = [IO.File]::ReadAllText("$main\hooks\claudepulse\logs\claudepulse.log")

Assert 'TASK STARTED' { Test-Message 'started' 0x1F680 'TASK STARTED' 'Claude started working on a request.' }
Assert 'TASK COMPLETED' { Test-Message 'completed' 0x2705 'TASK COMPLETED' 'Claude finished responding.' }
Assert 'APPROVAL REQUIRED' { Test-Message 'approval' 0x1F510 'APPROVAL REQUIRED' 'Claude needs your permission to use Bash.' }
Assert 'TASK FAILED (API error)' { Test-Message 'failed' 0x274C 'TASK FAILED' 'A rate or usage limit was reached.' }
Assert 'TASK FAILED (tool error)' { Test-Message 'toolfail' 0x26A0 'TASK FAILED (tool error)' 'The Bash tool failed. Claude may recover and carry on.' }
Assert 'an unknown API error gets a generic text' { (Get-Message 'unknownerror').embeds[0].description -eq 'The Claude API returned an error.' }
Assert 'running background tasks are counted' { (Get-Message 'background').embeds[0].description -like '*2 background tasks are still running.' }
Assert 'a question and a plan get their own text' { (Get-Message 'question').embeds[0].description -like '*question*' -and (Get-Message 'plan').embeds[0].description -like '*plan*' }
Assert 'a connector tool shows its short name' { (Get-Message 'mcp').embeds[0].description -like '*use send_mail.' }
Assert 'background wake-ups, interrupts and other events send nothing' { -not ((Get-Sent 'wakeup') + (Get-Sent 'interrupt') + (Get-Sent 'other')) }
Assert 'the same completion is sent once' { (Get-Sent 'twice').Count -eq 1 }
Assert 'a worktree shows its repository name' { (Get-Message 'worktree').embeds[0].fields[0].value -eq '`shop`' }
$message = Get-Message 'unicode'
Assert 'a hostile folder name cannot mention or format' { $message.embeds[0].fields[0].value -ceq "``$([char]0x65E5)$([char]0x672C) @everyone **x**``" -and
    $message.allowed_mentions.PSObject.Properties['parse'] -and @($message.allowed_mentions.parse).Count -eq 0 }
function Get-Pinged([string]$Case) { $m = Get-Message $Case; if (@($m.allowed_mentions.parse).Count) { 'parse is not empty' } else { @($m.allowed_mentions.users) -join ',' } }
Assert 'a user ID is mentioned in every message' { @('idstarted', 'idcompleted', 'idapproval', 'idfailed', 'idtool' | Where-Object { (Get-Message $_).content.EndsWith(" in ``my-project`` for <@$sam>") }).Count -eq 5 }
Assert 'completed, approval and failed ping that user' { (Get-Pinged 'idcompleted') -ceq $sam -and (Get-Pinged 'idapproval') -ceq $sam -and (Get-Pinged 'idfailed') -ceq $sam }
Assert 'started and tool errors do not ping' { (Get-Pinged 'idstarted') -eq '' -and (Get-Pinged 'idtool') -eq '' }
Assert 'an ID written without quotes works' { (Get-Pinged 'number') -ceq '987654321098765432' -and (Get-Message 'number').content -like '*<@987654321098765432>' }
Assert 'a plain name is shown and pings nobody' { (Get-Message 'name').content.EndsWith(' for `cool_sam_`') -and (Get-Pinged 'name') -eq '' }
Assert 'a hostile name cannot mention anyone' { (Get-Message 'hostile').content.EndsWith(' for `everyone <@&1>`') -and (Get-Pinged 'hostile') -eq '' }
Assert 'without a user nothing is added' { (Get-Message 'completed').content.EndsWith(' in `my-project`') -and (Get-Pinged 'completed') -eq '' }
Assert 'a 5 MB event with unusual keys still works' { (Get-Message 'odd').embeds[0].description -like '*use Write.' }
Assert 'an event switched off in config.json is not sent' { (Get-Sent 'off').Count -eq 0 -and (Get-Sent 'offother').Count -eq 1 }
Assert 'a broken config.json falls back to defaults' { (Get-Sent 'badconfig').Count -eq 1 }
Assert 'rate limited: waits and retries' { (Get-Sent 'limit').Count -eq 2 }
Assert 'server error: three attempts' { (Get-Sent 'down').Count -eq 3 -and $log -match 'FAILED status=500' }
Assert 'deleted webhook: one attempt' { (Get-Sent 'gone').Count -eq 1 -and $log -match 'FAILED status=404' }
Assert 'redirects are not followed' { (Get-Sent 'moved').Count -eq 1 -and (Get-Sent 'followed').Count -eq 0 }
Assert 'no connection is logged' { $log -match 'session=refused1 FAILED status=0 reason=ConnectFailure' }
Assert 'no reply is logged as a timeout' { $log -match 'FAILED status=0 reason=Timeout' }
Assert 'no webhook, or a test URL outside this computer, sends nothing' { $log -match 'session=nowebhk1 SKIPPED' -and -not (Get-Sent 'nowebhook') }
Assert 'broken input is logged, not thrown' { $log -match 'handler error XmlException' -and -not ((Get-Sent 'malformed') + (Get-Sent 'nothing')) }
Assert 'the handler always exits 0' { -not ($exits | Where-Object { $_ -ne 0 }) }
Assert 'uninstalling during a delivery leaves nothing behind' { -not (Test-Path "$leaving\hooks") }
Assert 'the handler prints nothing' { $output -eq '' }
$everything = $log + $output + (($requests | ForEach-Object { $_.Body }) -join '') + ((Get-ChildItem "$main\hooks\claudepulse\state").Name -join '')
Assert 'no prompt, reply, command, source or error text leaks' { -not $everything.Contains($canary) }

}
} finally {
    if ($listener) { $listener.Close() }
    if ($server) { $server.Dispose() }
    Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "`n$script:passed passed, $($script:failures.Count) failed"
if ($script:failures) { $script:failures | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }; exit 1 }

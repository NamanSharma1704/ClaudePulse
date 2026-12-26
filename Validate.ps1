#Requires -PSEdition Desktop
<#
.SYNOPSIS
Checks the ClaudePulse installation. Sends no messages and never shows the webhook URL.
.PARAMETER Offline
Skips the check with Discord.
.PARAMETER ClaudeDir
Claude's settings folder. Defaults to CLAUDE_CONFIG_DIR, or .claude in your user folder.
#>
param([switch]$Offline, [string]$ClaudeDir)

. "$PSScriptRoot\src\common.ps1"
. "$PSScriptRoot\src\settings.ps1"
if (-not $ClaudeDir) { $ClaudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { "$HOME\.claude" } }
$target = Join-Path $ClaudeDir 'hooks\claudepulse'
$script:failed = 0

function Show-Check([string]$Name, [bool]$Ok, [string]$Help) {
    if ($Ok) { Write-Host "[ OK ] $Name" -ForegroundColor Green; return }
    $script:failed++
    Write-Host "[FAIL] $Name" -ForegroundColor Red
    if ($Help) { Write-Host "       $Help" }
}

# Claude Code itself
$versions = @(Get-ClaudeCodeVersion)
if (-not $versions) { Write-Host "[INFO] Claude Code version not found; ClaudePulse needs $PulseMinimum or later" }
foreach ($found in $versions) { Show-Check "$($found.Name) runs Claude Code $($found.Version)" ($found.Version -ge $PulseMinimum) "ClaudePulse needs $PulseMinimum or later. Update it." }

# Settings and hooks
$data = $null
try { $data = (Read-PulseSettings (Join-Path $ClaudeDir 'settings.json')).Data } catch { }
Show-Check 'settings.json is valid' ($null -ne $data) 'Fix the JSON, or restore a settings.json.claudepulse-*.bak file.'
if ($data) {
    Show-Check 'Hooks are not switched off' (-not $data.disableAllHooks) 'Remove disableAllHooks from settings.json.'
    foreach ($name in $PulseHookEvents) {
        $count = @($data.hooks.$name | ForEach-Object { $_.hooks } | Where-Object { $_ -and (Test-PulseHook $_) }).Count
        Show-Check "$name hook is registered once" ($count -eq 1) "Found $count. Run Install.cmd again."
    }
}

# Handler files
foreach ($file in 'common.ps1', 'notify.ps1') {
    $same = (Test-Path -LiteralPath "$target\$file") -and
        [IO.File]::ReadAllText("$target\$file") -ceq [IO.File]::ReadAllText("$PSScriptRoot\src\$file")
    Show-Check "$file is installed and current" $same 'Run Install.cmd again.'
}
$config = $null
try { $config = [IO.File]::ReadAllText("$target\config.json") | ConvertFrom-Json } catch { }
$expected = 'started', 'completed', 'approval', 'failed', 'toolFailures'
$bad = @($expected | Where-Object { $config.$_ -isnot [bool] })
Show-Check 'config.json is valid' ($config -and -not $bad) "Each of these must be true or false: $($expected -join ', ')"
if ($config.user -match '^\s*(<@!?)?\d{17,20}>?\s*$') { Write-Host "[INFO] Messages mention the Discord user $($config.user)" }
elseif ($config.user) { Write-Host "[INFO] Messages show the name $($config.user). Only a Discord user ID can ping you" }
$policy = @('MachinePolicy', 'UserPolicy' | ForEach-Object { Get-ExecutionPolicy -Scope $_ })
Show-Check 'Group Policy allows local scripts' (-not ($policy -match 'Restricted|AllSigned')) 'Your administrator blocks unsigned scripts.'

# Webhook
$stored = [Environment]::GetEnvironmentVariable($PulseVariable, 'User')
Show-Check 'A webhook is stored' ([bool]$stored) 'Run Install.cmd'
if ($stored) {
    $url = $null
    try { $url = Unprotect-PulseUrl $stored } catch { }
    $valid = $url -and (Test-PulseUrl $url)
    Show-Check 'The webhook can be read and is a Discord URL' $valid 'Run Install.cmd -ResetWebhook'
    if ($stored -notlike 'dpapi:*') { Write-Host '[WARN] The webhook is stored as plain text. Run Install.cmd -ResetWebhook to encrypt it.' -ForegroundColor Yellow }
    if ($valid -and -not $Offline) {
        $reply = Invoke-PulseRequest 'GET' $url
        Show-Check 'Discord accepts the webhook' ($reply.Status -eq 200) "Result: $($reply.Reason). See docs\TROUBLESHOOTING.md"
    }
}

if ($script:failed) { Write-Host "`n$script:failed check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host "`nAll checks passed." -ForegroundColor Green

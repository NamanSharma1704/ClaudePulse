#Requires -PSEdition Desktop
<#
.SYNOPSIS
Sends sample events through the installed handler to your real Discord channel.
.EXAMPLE
.\Test-Notifications.ps1
Sends all four event types.
.EXAMPLE
.\Test-Notifications.ps1 -Event Approval
Sends one event type.
#>
param(
    [ValidateSet('All', 'Started', 'Completed', 'Approval', 'Failed')][string]$Event = 'All',
    [string]$ClaudeDir
)

if (-not $ClaudeDir) { $ClaudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { "$HOME\.claude" } }
$target = Join-Path $ClaudeDir 'hooks\claudepulse'
if (-not (Test-Path -LiteralPath "$target\notify.ps1")) { Write-Host 'ClaudePulse is not installed. Run Install.cmd first.' -ForegroundColor Red; exit 1 }

$samples = [ordered]@{
    Started   = @{ hook_event_name = 'UserPromptSubmit'; prompt = 'sample' }
    Approval  = @{ hook_event_name = 'PermissionRequest'; tool_name = 'Bash' }
    Completed = @{ hook_event_name = 'Stop' }
    Failed    = @{ hook_event_name = 'StopFailure'; error = 'server_error' }
}
$powershell = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$log = "$target\logs\claudepulse.log"
$failed = 0
$OutputEncoding = New-Object Text.UTF8Encoding($false)

$config = try { [IO.File]::ReadAllText("$target\config.json") | ConvertFrom-Json } catch { $null }

foreach ($name in $samples.Keys) {
    if ($Event -notin 'All', $name) { continue }
    if ($config.$name -eq $false) { Write-Host "[SKIP] $name is switched off in config.json"; continue }
    $session = 't' + [Guid]::NewGuid().ToString('N').Substring(0, 7)
    $payload = $samples[$name] + @{ session_id = $session; prompt_id = [Guid]::NewGuid().ToString(); cwd = $PSScriptRoot }
    $payload | ConvertTo-Json -Compress | & $powershell -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "$target\notify.ps1"

    # The handler always exits 0, so its log is what says whether Discord accepted the message.
    $line = if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log | Where-Object { $_ -match "session=$session" } | Select-Object -Last 1 }
    if ($line -match ' sent$') { Write-Host "[ OK ] $name delivered" -ForegroundColor Green }
    else {
        $failed++
        $why = if ($line) { $line -replace '^\S+ ', '' } else { 'the handler wrote nothing to its log' }
        Write-Host "[FAIL] $name ($why)" -ForegroundColor Red
    }
}
if ($failed) { exit 1 }

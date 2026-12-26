#Requires -PSEdition Desktop
<#
.SYNOPSIS
Removes the ClaudePulse hooks, handler and stored webhook. Your other Claude settings stay as they are.
.PARAMETER KeepWebhook
Leaves the stored webhook in place for a later reinstall.
.PARAMETER ClaudeDir
Claude's settings folder. Defaults to CLAUDE_CONFIG_DIR, or .claude in your user folder.
#>
param([switch]$KeepWebhook, [string]$ClaudeDir)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\src\common.ps1"
. "$PSScriptRoot\src\settings.ps1"
if (-not $ClaudeDir) { $ClaudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { "$HOME\.claude" } }

try {
    # Unregister first, so Claude never points at a handler that is already gone.
    $path = Join-Path $ClaudeDir 'settings.json'
    if (Test-Path -LiteralPath $path) {
        $settings = Read-PulseSettings $path
        $before = ConvertTo-PulseJson $settings.Data
        Remove-PulseHooks $settings.Data
        if ((ConvertTo-PulseJson $settings.Data) -cne $before) {
            $backup = Save-PulseSettings $settings
            Write-Host "Hooks removed. Previous settings saved as $backup"
        } else { Write-Host 'No ClaudePulse hooks were registered.' }
    }

    $target = Join-Path $ClaudeDir 'hooks\claudepulse'
    if (Test-Path -LiteralPath "$target\notify.ps1") {
        Remove-Item -LiteralPath $target -Recurse -Force
        Write-Host "Removed $target"
        $parent = Split-Path $target
        if (-not (Get-ChildItem -LiteralPath $parent -Force)) { Remove-Item -LiteralPath $parent }
    }

    if (-not $KeepWebhook -and [Environment]::GetEnvironmentVariable($PulseVariable, 'User')) {
        [Environment]::SetEnvironmentVariable($PulseVariable, $null, 'User')
        Write-Host 'Removed the stored webhook. To revoke it fully, delete it in the Discord channel settings too.'
    }
    Write-Host 'ClaudePulse is uninstalled.'
} catch {
    Write-Host "Uninstall failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

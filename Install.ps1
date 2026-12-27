#Requires -PSEdition Desktop
<#
.SYNOPSIS
Installs ClaudePulse: Discord notifications for Claude Code sessions.
.DESCRIPTION
Safe to run again. It updates the handler, keeps your config.json and never adds a hook twice.
.PARAMETER ResetWebhook
Asks for a new webhook URL even if one is already stored.
.PARAMETER SkipWebhook
Installs the hooks without asking any questions. Nothing is sent until a webhook is stored.
.PARAMETER User
Whose messages these are: a Discord user ID, which mentions you, or a plain name. Use " " to remove it.
.PARAMETER ClaudeDir
Claude's settings folder. Defaults to CLAUDE_CONFIG_DIR, or .claude in your user folder.
#>
param([switch]$ResetWebhook, [switch]$SkipWebhook, [string]$User, [string]$ClaudeDir)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\src\common.ps1"
. "$PSScriptRoot\src\settings.ps1"
if (-not $ClaudeDir) { $ClaudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { "$HOME\.claude" } }

try {
    if (-not (Test-Path -LiteralPath $ClaudeDir)) {
        throw "$ClaudeDir does not exist. Open Claude Desktop, start one Code session, then run this again."
    }
    $ClaudeDir = (Resolve-Path -LiteralPath $ClaudeDir).ProviderPath
    $target = Join-Path $ClaudeDir 'hooks\claudepulse'

    # Read the settings first, so a broken file stops the install before anything changes.
    $settings = Read-PulseSettings (Join-Path $ClaudeDir 'settings.json')

    $versions = @(Get-ClaudeCodeVersion)
    foreach ($found in $versions) {
        if ($found.Version -lt $PulseMinimum) { throw "$($found.Name) runs Claude Code $($found.Version), but ClaudePulse needs $PulseMinimum or later. Update it first; nothing was changed." }
    }
    if (-not $versions) { Write-Warning "Could not tell which Claude Code version you have. ClaudePulse needs $PulseMinimum or later." }

    foreach ($scope in 'MachinePolicy', 'UserPolicy') {
        $policy = Get-ExecutionPolicy -Scope $scope
        if ($policy -in 'Restricted', 'AllSigned') { throw "Group Policy ($scope = $policy) blocks local scripts, so the hooks could not run." }
    }

    $stored = [Environment]::GetEnvironmentVariable($PulseVariable, 'User')
    if (-not $SkipWebhook -and ($ResetWebhook -or -not $stored)) {
        Write-Host 'Paste your Discord webhook URL. It stays hidden as you type.'
        $secure = Read-Host 'Webhook URL' -AsSecureString
        $url = (New-Object Net.NetworkCredential('', $secure)).Password.Trim()
        if (-not (Test-PulseUrl $url)) { throw 'That is not a Discord webhook URL. Expected https://discord.com/api/webhooks/<id>/<token>' }
        $reply = Invoke-PulseRequest 'GET' $url
        if ($reply.Status -in 401, 404) { throw 'Discord does not recognise that webhook. Copy it again from the channel settings.' }
        if ($reply.Status -ne 200) { Write-Warning "Could not check the webhook with Discord ($($reply.Reason)). Storing it anyway." }
        [Environment]::SetEnvironmentVariable($PulseVariable, (Protect-PulseUrl $url), 'User')
        Remove-Variable url, secure
        Write-Host "Webhook stored, encrypted for your Windows account, in $PulseVariable."
    }

    [void][IO.Directory]::CreateDirectory($target)
    foreach ($file in 'common.ps1', 'notify.ps1') {
        Copy-Item -LiteralPath "$PSScriptRoot\src\$file" -Destination $target -Force
        # A project downloaded as a zip carries a web marker that would block the script.
        Unblock-File -LiteralPath (Join-Path $target $file)
    }
    if (-not (Test-Path -LiteralPath "$target\config.json")) { Copy-Item -LiteralPath "$PSScriptRoot\src\config.json" -Destination $target }

    # Asked once. An empty answer is saved too, so updating does not ask again.
    $config = try { [IO.File]::ReadAllText("$target\config.json") | ConvertFrom-Json } catch { $null }
    $setUser = $PSBoundParameters.ContainsKey('User')
    if ($config -and -not $setUser -and -not $SkipWebhook -and $null -eq $config.user) {
        Write-Host "`nWhose messages are these? This helps when several people share a Discord server."
        Write-Host 'Enter your Discord user ID to be @mentioned, or just a name. Press Enter to skip.'
        $User = Read-Host 'User ID or name'
        $setUser = $true
    }
    if ($config -and $setUser) {
        $config | Add-Member -NotePropertyName user -NotePropertyValue $User.Trim() -Force
        [IO.File]::WriteAllText("$target\config.json", (ConvertTo-PulseJson $config).Replace("`n", "`r`n") + "`r`n")
    }

    Add-PulseHooks $settings.Data (Join-Path $target 'notify.ps1')
    $backup = Save-PulseSettings $settings

    Write-Host "Handler installed in $target"
    if ($backup) { Write-Host "Hooks registered. Previous settings saved as $backup" } else { Write-Host 'Hooks registered.' }
    if ($settings.Data.disableAllHooks) { Write-Warning 'disableAllHooks is on in settings.json, so Claude will not run any hooks.' }
    if ($SkipWebhook -and -not $stored) { Write-Warning 'No webhook is stored yet. Run Install.cmd to add one.' }
} catch {
    Write-Host "Install failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

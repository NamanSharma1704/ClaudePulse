# Edits Claude's settings.json without disturbing anything ClaudePulse does not own.
# Used by the installer, uninstaller and validator, never by the hook handler.

# Hooks with "args" need 2.1.139 and background task details need 2.1.145. An older version
# would ignore "args" and hand the event to PowerShell as commands, so it is refused.
$PulseMinimum = [version]'2.1.145'

function Get-ClaudeCodeVersion {
    # The newest version Claude Desktop has, and the version of the claude command if there is one.
    $folders = Get-ChildItem "$env:APPDATA\Claude\claude-code", "$env:LOCALAPPDATA\Claude-Data\*\claude-code" -Directory -ErrorAction SilentlyContinue
    $paths = @($folders | ForEach-Object { "$($_.FullName)\" }) + @(Get-Process claude -ErrorAction SilentlyContinue | ForEach-Object { $_.Path })
    $newest = $paths | ForEach-Object { if ($_ -match '\\claude-code\\(\d+\.\d+\.\d+)\\') { [version]$Matches[1] } } | Sort-Object | Select-Object -Last 1
    if ($newest) { [pscustomobject]@{ Name = 'Claude Desktop'; Version = $newest } }

    # An entry under WindowsApps would open the Desktop app instead of printing a version.
    $command = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Where-Object { $_.Source -notlike '*\WindowsApps\*' } | Select-Object -First 1
    if ($command) {
        $text = try { & $command.Source --version | Out-String } catch { '' }
        if ($text -match '(\d+\.\d+\.\d+)') { [pscustomobject]@{ Name = 'The claude command'; Version = [version]$Matches[1] } }
    }
}

function ConvertTo-PulseJson($Value, [string]$Indent = '') {
    # Writes the same layout Claude Code uses (two spaces, minimal escaping), so an
    # install followed by an uninstall gives back the original file.
    $inner = "$Indent  "
    if ($null -eq $Value) { return 'null' }
    if ($Value -is [bool]) { return $Value.ToString().ToLowerInvariant() }
    if ($Value -is [string]) {
        $text = New-Object Text.StringBuilder
        foreach ($char in $Value.ToCharArray()) {
            $code = [int]$char
            $part = switch ($code) {
                34 { '\"' } 92 { '\\' } 8 { '\b' } 9 { '\t' } 10 { '\n' } 12 { '\f' } 13 { '\r' }
                default { if ($code -lt 32) { '\u{0:x4}' -f $code } else { [string]$char } }
            }
            [void]$text.Append($part)
        }
        return '"' + $text.ToString() + '"'
    }
    if ($Value -is [double]) { return $Value.ToString('R', [Globalization.CultureInfo]::InvariantCulture) }
    if ($Value -is [int] -or $Value -is [long] -or $Value -is [decimal]) { return $Value.ToString([Globalization.CultureInfo]::InvariantCulture) }
    if ($Value -is [array]) {
        if ($Value.Count -eq 0) { return '[]' }
        $items = foreach ($item in $Value) { $inner + (ConvertTo-PulseJson $item $inner) }
        return "[`n" + ($items -join ",`n") + "`n$Indent]"
    }
    if ($Value -is [Management.Automation.PSCustomObject]) {
        $items = foreach ($property in $Value.PSObject.Properties) {
            $inner + (ConvertTo-PulseJson $property.Name) + ': ' + (ConvertTo-PulseJson $property.Value $inner)
        }
        if (-not $items) { return '{}' }
        return "{`n" + ($items -join ",`n") + "`n$Indent}"
    }
    throw "settings.json holds a value of type $($Value.GetType().Name) that cannot be written back safely."
}

function Read-PulseSettings([string]$Path) {
    # Keeps the raw bytes and layout details so the file can be written back the same way.
    if (-not (Test-Path -LiteralPath $Path)) {
        return @{ Path = $Path; Bytes = $null; Bom = $false; Crlf = $false; Newline = $true; Data = [pscustomobject]@{} }
    }
    $bytes = [IO.File]::ReadAllBytes($Path)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $text = [Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF)
    $data = $null
    if (-not $text.Trim()) { $data = [pscustomobject]@{} }
    else { try { $data = $text | ConvertFrom-Json } catch { } }
    if ($data -isnot [Management.Automation.PSCustomObject]) {
        throw "$Path is not valid JSON, or has two names that differ only in upper and lower case. Fix it first; nothing was changed."
    }
    if ($data.hooks -and $data.hooks -isnot [Management.Automation.PSCustomObject]) {
        throw "$Path has a 'hooks' value that is not an object. Fix it first; nothing was changed."
    }
    @{ Path = $Path; Bytes = $bytes; Bom = $bom; Crlf = $text.Contains("`r`n"); Newline = $text.EndsWith("`n"); Data = $data }
}

function Test-PulseHook($Hook) {
    # Recognises our entries by the handler path, wherever the Claude folder is.
    [bool](@($Hook.args) -match '[\\/]hooks[\\/]claudepulse[\\/]notify\.ps1$')
}

function Remove-PulseHooks($Data) {
    # Removes only our handlers, and only the containers that this leaves empty.
    if (-not $Data.hooks) { return }
    $removed = $false
    foreach ($event in @($Data.hooks.PSObject.Properties)) {
        $changed = $false
        $groups = @(foreach ($group in @($event.Value)) {
                $keep = @($group.hooks | Where-Object { -not (Test-PulseHook $_) })
                if ($keep.Count -eq @($group.hooks).Count) { $group; continue }
                $changed = $true
                if ($keep.Count) { $group.hooks = $keep; $group }
            })
        if (-not $changed) { continue }
        $removed = $true
        if ($groups.Count) { $event.Value = $groups } else { $Data.hooks.PSObject.Properties.Remove($event.Name) }
    }
    if ($removed -and -not @($Data.hooks.PSObject.Properties).Count) { $Data.PSObject.Properties.Remove('hooks') }
}

function Add-PulseHooks($Data, [string]$Handler) {
    # Always removes first, so running the installer again never registers a hook twice.
    Remove-PulseHooks $Data
    if (-not $Data.hooks) { $Data | Add-Member -NotePropertyName hooks -NotePropertyValue ([pscustomobject]@{}) -Force }
    foreach ($name in $PulseHookEvents) {
        $entry = [pscustomobject][ordered]@{
            hooks = @([pscustomobject][ordered]@{
                    type    = 'command'
                    command = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
                    args    = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'RemoteSigned', '-File', $Handler)
                    async   = $true
                    timeout = 30
                })
        }
        if ($Data.hooks.PSObject.Properties[$name]) { $Data.hooks.$name = @($Data.hooks.$name) + $entry }
        else { $Data.hooks | Add-Member -NotePropertyName $name -NotePropertyValue @($entry) }
    }
}

function Save-PulseSettings($Settings) {
    # Returns the backup path, or nothing when the file already matched.
    $path = $Settings.Path
    $json = ConvertTo-PulseJson $Settings.Data
    if ($Settings.Newline) { $json += "`n" }
    if ($Settings.Crlf) { $json = $json.Replace("`n", "`r`n") }
    $encoding = New-Object Text.UTF8Encoding($Settings.Bom)
    $new = [byte[]]($encoding.GetPreamble() + $encoding.GetBytes($json))

    $exists = Test-Path -LiteralPath $path
    $current = if ($exists) { [IO.File]::ReadAllBytes($path) } else { $null }
    if ([Convert]::ToBase64String([byte[]]@($current)) -cne [Convert]::ToBase64String([byte[]]@($Settings.Bytes))) {
        throw "$path changed while it was being edited. Nothing was written; run the script again."
    }
    if ($exists -and [Convert]::ToBase64String([byte[]]@($current)) -ceq [Convert]::ToBase64String($new)) { return }

    $temp = "$path.claudepulse.tmp"
    [IO.File]::WriteAllBytes($temp, $new)
    if (-not $exists) { [IO.File]::Move($temp, $path); return }
    $backup = "$path.claudepulse-$([DateTime]::Now.ToString('yyyyMMdd-HHmmss-fff')).bak"
    [IO.File]::Replace($temp, $path, $backup)
    $backup
}

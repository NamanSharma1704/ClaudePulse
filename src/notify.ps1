# ClaudePulse hook handler. Claude Code runs this in the background and sends the event as JSON on stdin.
# Rules: never write to stdout (Claude could read it as context) and always exit 0.

function Read-PulseEvent([byte[]]$Bytes) {
    # Reads only the fields listed here. Prompts, replies, tool input and error text are skipped, not stored.
    Add-Type -AssemblyName System.Runtime.Serialization
    $wanted = 'hook_event_name', 'session_id', 'prompt_id', 'cwd', 'tool_name', 'error', 'is_interrupt'
    $data = @{ running = 0; fromTask = $false }
    # The JSON reader rejects a byte order mark, so step over one if it is there.
    $skip = if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { 3 } else { 0 }
    $reader = [Runtime.Serialization.Json.JsonReaderWriterFactory]::CreateJsonReader(
        $Bytes, $skip, $Bytes.Length - $skip, [Text.Encoding]::UTF8, [Xml.XmlDictionaryReaderQuotas]::Max, $null)
    [void]$reader.MoveToContent()
    if (-not $reader.Read()) { return $data }
    while ($reader.NodeType -ne 'EndElement' -and -not $reader.EOF) {
        if ($reader.NodeType -ne 'Element') { [void]$reader.Read(); continue }
        $name = $reader.LocalName
        if ($name -eq 'prompt') {
            # Only checks who started the turn. The text goes no further.
            $data.fromTask = $reader.ReadElementContentAsString().StartsWith('<task-notification>')
        } elseif ($name -eq 'background_tasks') {
            $tasks = $reader.ReadSubtree()
            while ($tasks.Read()) {
                if ($tasks.NodeType -eq 'Element' -and $tasks.LocalName -eq 'status' -and $tasks.Depth -eq 2) {
                    if ($tasks.ReadString() -eq 'running') { $data.running++ }
                }
            }
            $tasks.Close()
            [void]$reader.Read()
        } elseif ($wanted -contains $name -and $reader.GetAttribute('type') -in 'string', 'boolean') {
            $data[$name] = $reader.ReadElementContentAsString()
        } else {
            $reader.Skip()
        }
    }
    $data
}

function Get-PulseConfig {
    $config = @{ started = $true; completed = $true; approval = $true; failed = $true; toolFailures = $true; user = '' }
    try {
        $file = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'config.json')) | ConvertFrom-Json
        foreach ($key in @($config.Keys)) { if ($file.$key -is [bool]) { $config[$key] = $file.$key } }
        $config.user = [string]$file.user
    } catch { Write-PulseLog 'config.json is missing or invalid; using defaults' }
    $config
}

function Get-SafeName([string]$Text, [int]$Max) {
    # Shown inside backticks, so a folder name cannot add formatting or mentions.
    $clean = ($Text -replace '[\x00-\x1f`]', '').Trim()
    if ($clean.Length -gt $Max) { $clean = $clean.Substring(0, $Max) }
    if ($clean) { $clean } else { 'unknown' }
}

function Get-UserId([string]$User) {
    # Accepts a copied ID (17 to 20 digits) or a copied mention such as <@123...>.
    if ($User.Trim() -match '^(<@!?)?(\d{17,20})>?$') { $Matches[2] }
}

function Get-UserLabel([string]$User) {
    # Discord turns an ID into a real mention. Any other text is shown as a plain name.
    $id = Get-UserId $User
    $name = $User.Trim().TrimStart('@')
    if ($id) { " for <@$id>" } elseif ($name) { " for ``$(Get-SafeName $name 32)``" } else { '' }
}

function Get-ProjectName($Data) {
    $path = if ($Data.cwd) { $Data.cwd } else { $env:CLAUDE_PROJECT_DIR }
    # Desktop worktrees live in <repo>\.claude\worktrees\<name>. Show the repo name.
    if ($path -match '^(.+?)[\\/]\.claude[\\/]worktrees[\\/]') { $path = $Matches[1] }
    Get-SafeName (($path -replace '[\\/]+$', '') -split '[\\/]')[-1] 80
}

function Get-Notification($Data) {
    # Returns the config key, title, emoji, colour and text, or nothing when the event is not worth sending.
    $tool = Get-SafeName (($Data.tool_name -split '__')[-1] -replace '[^\w .-]', '') 60
    switch ($Data.hook_event_name) {
        'UserPromptSubmit' {
            if ($Data.fromTask) { return }
            @{ Key = 'started'; Once = $true; Title = 'TASK STARTED'; Emoji = 0x1F680; Color = 0x3498DB; Text = 'Claude started working on a request.' }
        }
        'Stop' {
            $text = 'Claude finished responding.'
            if ($Data.running -eq 1) { $text += ' 1 background task is still running.' }
            if ($Data.running -gt 1) { $text += " $($Data.running) background tasks are still running." }
            @{ Key = 'completed'; Once = $true; Ping = $true; Title = 'TASK COMPLETED'; Emoji = 0x2705; Color = 0x2ECC71; Text = $text }
        }
        'PermissionRequest' {
            $text = switch ($Data.tool_name) {
                'AskUserQuestion' { 'Claude has a question for you.' }
                'ExitPlanMode' { 'Claude has a plan ready for you to review.' }
                default { "Claude needs your permission to use $tool." }
            }
            @{ Key = 'approval'; Ping = $true; Title = 'APPROVAL REQUIRED'; Emoji = 0x1F510; Color = 0xF1C40F; Text = $text }
        }
        'StopFailure' {
            $reasons = @{
                rate_limit             = 'A rate or usage limit was reached.'
                authentication_failed  = 'Sign-in failed or has expired.'
                oauth_org_not_allowed  = 'This organization is not allowed to use Claude Code.'
                account_on_hold        = 'The account is on hold.'
                billing_error          = 'There is a billing problem on the account.'
                invalid_request        = 'The API rejected the request as invalid.'
                model_not_found        = 'The selected model is not available.'
                server_error           = 'The Claude API had a server error or was overloaded.'
                max_output_tokens      = 'The response hit the output limit.'
                cloud_credential_error = 'Cloud provider credentials failed.'
            }
            $text = $reasons[[string]$Data.error]
            if (-not $text) { $text = 'The Claude API returned an error.' }
            @{ Key = 'failed'; Ping = $true; Title = 'TASK FAILED'; Emoji = 0x274C; Color = 0xE74C3C; Text = $text }
        }
        'PostToolUseFailure' {
            if ($Data.is_interrupt -eq 'true') { return }
            @{ Key = 'toolFailures'; Once = $true; Title = 'TASK FAILED (tool error)'; Emoji = 0x26A0; Color = 0xE67E22; Text = "The $tool tool failed. Claude may recover and carry on." }
        }
    }
}

function Test-FirstTime([string]$Key, $Data) {
    # One marker file per request and status. Stops repeats when another Stop hook sends Claude back to work.
    if (-not $Data.prompt_id -or -not [IO.Directory]::Exists($PSScriptRoot)) { return $true }
    $dir = Join-Path $PSScriptRoot 'state'
    [void][IO.Directory]::CreateDirectory($dir)
    foreach ($old in [IO.Directory]::GetFiles($dir)) {
        if ([IO.File]::GetLastWriteTimeUtc($old) -lt [DateTime]::UtcNow.AddDays(-2)) { try { [IO.File]::Delete($old) } catch { } }
    }
    $marker = Join-Path $dir (($Data.prompt_id -replace '[^\w-]', '') + ".$Key")
    try { [IO.File]::Open($marker, 'CreateNew').Close(); $true } catch [IO.IOException] { $false }
}

function Send-Notification([string]$Url, [string]$Json, [string]$Label) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    foreach ($attempt in 1..3) {
        $reply = Invoke-PulseRequest 'POST' ($Url + '?wait=true') $Json
        if ($reply.Status -ge 200 -and $reply.Status -lt 300) { Write-PulseLog "$Label sent"; return }
        $retry = $reply.Status -eq 0 -or $reply.Status -eq 429 -or $reply.Status -ge 500
        $wait = [Math]::Max($attempt, $reply.RetryAfter)
        if (-not $retry -or $attempt -eq 3 -or $clock.Elapsed.TotalSeconds + $wait -gt 25) { break }
        [Threading.Thread]::Sleep([int]($wait * 1000))
    }
    Write-PulseLog "$Label FAILED status=$($reply.Status) reason=$($reply.Reason) attempts=$attempt"
}

try {
    $ErrorActionPreference = 'Stop'
    $time = [DateTime]::UtcNow.ToString('o')
    # A PowerShell 7 module path inherited from a parent process would break the 5.1 modules.
    $env:PSModulePath = Join-Path $PSHOME 'Modules'
    . (Join-Path $PSScriptRoot 'common.ps1')

    $buffer = New-Object IO.MemoryStream
    [Console]::OpenStandardInput().CopyTo($buffer)
    $data = Read-PulseEvent $buffer.ToArray()
    $note = Get-Notification $data
    $config = Get-PulseConfig
    if (-not $note -or -not $config[$note.Key]) { exit 0 }

    $session = Get-SafeName ($data.session_id -replace '[^\w-]', '') 8
    $label = "$($data.hook_event_name) session=$session"
    $url = Get-PulseUrl
    if (-not $url) { Write-PulseLog "$label SKIPPED no valid webhook is stored"; exit 0 }
    if ($note.Once -and -not (Test-FirstTime $note.Key $data)) { exit 0 }

    $project = Get-ProjectName $data
    $body = @{
        content          = '{0} **{1}** in `{2}`{3}' -f [char]::ConvertFromUtf32($note.Emoji), $note.Title, $project, (Get-UserLabel $config.user)
        # Only the person this PC belongs to can be alerted, and only when it matters.
        allowed_mentions = @{ parse = @(); users = @(if ($note.Ping) { Get-UserId $config.user }) }
        embeds           = @(@{
                description = $note.Text
                color       = $note.Color
                timestamp   = $time
                fields      = @(
                    @{ name = 'Project'; value = "``$project``"; inline = $true }
                    @{ name = 'Session'; value = "``$session``"; inline = $true }
                )
            })
    }
    Send-Notification $url ($body | ConvertTo-Json -Depth 6 -Compress) $label
} catch {
    # Log the type and line only. The message could quote part of the event.
    try { Write-PulseLog "handler error $($_.Exception.GetBaseException().GetType().Name) at line $($_.InvocationInfo.ScriptLineNumber)" } catch { }
}
exit 0

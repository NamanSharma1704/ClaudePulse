# Shared by the hook handler, installer, validator and test scripts.
# ASCII only: Windows PowerShell 5.1 misreads UTF-8 scripts that have no BOM.

$PulseVariable = 'CLAUDEPULSE_DISCORD_WEBHOOK'
$PulseHookEvents = 'UserPromptSubmit', 'Stop', 'PermissionRequest', 'StopFailure', 'PostToolUseFailure'

function Test-PulseUrl([string]$Url) {
    # Discord hosts only, so a mistyped or tampered value can never send data elsewhere.
    $Url -cmatch '^https://(ptb\.|canary\.)?discord(app)?\.com/api/(v\d+/)?webhooks/\d{15,22}/[A-Za-z0-9_-]{40,120}$'
}

function Protect-PulseUrl([string]$Url) {
    Add-Type -AssemblyName System.Security
    $bytes = [Text.Encoding]::UTF8.GetBytes($Url)
    'dpapi:' + [Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect($bytes, $null, 'CurrentUser'))
}

function Unprotect-PulseUrl([string]$Value) {
    # A plain URL set by hand also works; Validate.ps1 warns about it.
    if ($Value -notlike 'dpapi:*') { return $Value.Trim() }
    Add-Type -AssemblyName System.Security
    $bytes = [Convert]::FromBase64String($Value.Substring(6))
    [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect($bytes, $null, 'CurrentUser'))
}

function Get-PulseUrl {
    # Tests may redirect delivery, but only to this computer.
    if ($env:CLAUDEPULSE_TEST_URL -match '^http://(localhost|127\.0\.0\.1):\d+/') { return $env:CLAUDEPULSE_TEST_URL }

    # Read the stored user variable first. The copy a process inherits goes stale
    # when the webhook changes while Claude Desktop is running.
    $value = [Environment]::GetEnvironmentVariable($PulseVariable, 'User')
    if (-not $value) { $value = [Environment]::GetEnvironmentVariable($PulseVariable, 'Process') }
    if (-not $value) { return $null }
    $url = Unprotect-PulseUrl $value
    if (Test-PulseUrl $url) { $url } else { $null }
}

function Write-PulseLog([string]$Message) {
    # Uninstalled while this was still running: do not bring the folder back.
    if (-not [IO.Directory]::Exists($PSScriptRoot)) { return }
    $dir = Join-Path $PSScriptRoot 'logs'
    $file = Join-Path $dir 'claudepulse.log'
    $line = '{0} {1}' -f [DateTime]::Now.ToString('s'), ($Message -replace 'webhooks/\S+', 'webhooks/[redacted]')
    foreach ($attempt in 1..5) {
        try {
            [void][IO.Directory]::CreateDirectory($dir)
            if ([IO.File]::Exists($file) -and (New-Object IO.FileInfo $file).Length -gt 256KB) {
                [IO.File]::Copy($file, "$file.old", $true)
                [IO.File]::Delete($file)
            }
            [IO.File]::AppendAllText($file, "$line`r`n")
            return
        } catch { [Threading.Thread]::Sleep(40 * $attempt) }
    }
}

function Invoke-PulseRequest([string]$Method, [string]$Url, [string]$Json, [int]$TimeoutMs = 8000) {
    # Returns Status (0 when there was no HTTP response), Reason, RetryAfter and Body.
    # Reason is a status name, never an exception message, so it cannot contain the URL.
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    [Net.ServicePointManager]::Expect100Continue = $false
    $result = @{ Status = 0; Reason = ''; RetryAfter = 0; Body = '' }
    $response = $null
    try {
        $request = [Net.HttpWebRequest][Net.WebRequest]::Create($Url)
        $request.Method = $Method
        $request.UserAgent = 'ClaudePulse/1.0'
        $request.Timeout = $TimeoutMs
        $request.ReadWriteTimeout = $TimeoutMs
        $request.AllowAutoRedirect = $false
        if ($Json) {
            $bytes = [Text.Encoding]::UTF8.GetBytes($Json)
            $request.ContentType = 'application/json; charset=utf-8'
            $request.ContentLength = $bytes.Length
            $stream = $request.GetRequestStream()
            $stream.Write($bytes, 0, $bytes.Length)
            $stream.Close()
        }
        $response = $request.GetResponse()
    } catch {
        $web = $_.Exception
        while ($web -and $web -isnot [Net.WebException]) { $web = $web.InnerException }
        if ($web) { $response = $web.Response; $result.Reason = [string]$web.Status } else { $result.Reason = $_.Exception.GetType().Name }
    }
    if ($response) {
        try {
            $result.Status = [int]$response.StatusCode
            $result.Reason = [string]$response.StatusCode
            $seconds = 0.0
            if ([double]::TryParse($response.Headers['Retry-After'], 'Float', [Globalization.CultureInfo]::InvariantCulture, [ref]$seconds)) { $result.RetryAfter = $seconds }
            $result.Body = (New-Object IO.StreamReader($response.GetResponseStream(), [Text.Encoding]::UTF8)).ReadToEnd()
        } catch { } finally { $response.Close() }
    }
    $result
}

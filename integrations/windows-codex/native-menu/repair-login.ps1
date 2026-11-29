param([string]$AppDirectory, [switch]$NoBrowser, [switch]$CheckOnly)
$ErrorActionPreference = 'Stop'

function Test-TokenBotsAccess([string]$Key) {
    Add-Type -AssemblyName System.Net.Http
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $handler = New-Object Net.Http.HttpClientHandler
    $handler.AllowAutoRedirect = $false
    $client = New-Object Net.Http.HttpClient($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(20)
    try {
        $client.DefaultRequestHeaders.Authorization = New-Object Net.Http.Headers.AuthenticationHeaderValue('Bearer', $Key)
        $reply = $client.GetAsync('https://pilot.tokenbots.top/v1/usage').GetAwaiter().GetResult()
        try { return [int]$reply.StatusCode } finally { $reply.Dispose() }
    } catch { return 0 } finally { $client.Dispose(); $handler.Dispose() }
}

function Get-TokenBotsAccess([string]$Directory) {
    if (-not (Test-Path -LiteralPath (Join-Path $Directory '.tokenbots-custom-copy'))) { throw 'Not a TokenBots installation.' }
    $value = [IO.File]::ReadAllText((Join-Path $Directory 'resources\tokenbots-native.json')) | ConvertFrom-Json
    if ($value.origin.TrimEnd('/') -cne 'https://pilot.tokenbots.top' -or $value.testOnlyLocalOrigin -or
        $value.key -notmatch '^sk-tb-[a-f0-9]{64}$') { throw 'Unrecognized access configuration.' }
    $hash = [Security.Cryptography.SHA256]::Create()
    try { $fingerprint = ([BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($value.key)))).Replace('-','').Substring(0,16).ToLowerInvariant() }
    finally { $hash.Dispose() }
    return @{key=$value.key; fingerprint=$fingerprint; suffix=$value.key.Substring($value.key.Length-6)}
}

function Repair-TokenBotsLogin([string]$Directory, [switch]$ReadOnly) {
    $access = Get-TokenBotsAccess $Directory
    $report = [ordered]@{schema=1; fingerprint=$access.fingerprint; keySuffix=$access.suffix; httpStatus=0; result=''; configurationChanged=$false;
        recoveryUrl=('https://tokenbots.top/console#setup&recover='+$access.fingerprint)}
    $report.httpStatus = Test-TokenBotsAccess $access.key
    if ($report.httpStatus -eq 401) { $report.result='key_rejected'; return $report }
    if ($report.httpStatus -ne 200) { $report.result='service_or_network_unavailable'; return $report }
    $nativeHome = Join-Path $env:USERPROFILE ('.tokenbots-native-homes\'+$access.fingerprint)
    $configPath = Join-Path $nativeHome 'config.toml'
    if (-not (Test-Path -LiteralPath $configPath)) { $report.result='existing_profile_not_found'; return $report }
    $old = [IO.File]::ReadAllText($configPath)
    # Only repair the existing provider credentials, never switch homes/models or rewrite history.
    if ($old.Contains('"""') -or $old.Contains("'''")) { $report.result='configuration_needs_review'; return $report }
    $root = [regex]::Split($old, '(?m)^[ \t]*\[')[0]
    if ($root -notmatch '(?m)^[ \t]*model_provider[ \t]*=[ \t]*"tokenbots_partner_20261016"[ \t]*(?:#[^\r\n]*)?\r?$') {
        $report.result='configuration_needs_review'; return $report
    }
    $blocks = [regex]::Matches($old, '(?ms)^\[model_providers\.tokenbots_partner_20261016\][ \t]*\r?\n(?:(?!^[ \t]*\[).)*')
    if ($blocks.Count -ne 1) { $report.result='configuration_needs_review'; return $report }
    $block = $blocks[0].Value
    foreach ($field in @('base_url','experimental_bearer_token')) {
        if ([regex]::Matches($block, ('(?m)^[ \t]*'+$field+'[ \t]*=')).Count -ne 1) { $report.result='configuration_needs_review'; return $report }
    }
    $newBlock = [regex]::Replace($block, '(?m)^[ \t]*base_url[ \t]*=[^\r\n]*', 'base_url = "https://pilot.tokenbots.top/v1"')
    $newBlock = [regex]::Replace($newBlock, '(?m)^[ \t]*experimental_bearer_token[ \t]*=[^\r\n]*', ('experimental_bearer_token = "'+$access.key+'"'))
    if ($newBlock -ceq $block) { $report.result='key_and_configuration_valid'; return $report }
    if ($ReadOnly) { $report.result='configuration_repair_available'; return $report }
    $exe = Join-Path $Directory 'ChatGPT.exe'
    if (@(Get-Process ChatGPT,Codex -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe -or $_.Path -eq (Join-Path $Directory 'Codex.exe') }).Count) {
        $report.result='close_app_and_retry'; return $report
    }
    $backup = $configPath + '.before-login-repair-' + [guid]::NewGuid().ToString('N')
    Copy-Item -LiteralPath $configPath -Destination $backup
    $updated = $old.Substring(0,$blocks[0].Index) + $newBlock + $old.Substring($blocks[0].Index+$blocks[0].Length)
    $temporary = $configPath + '.login-repair-' + [guid]::NewGuid().ToString('N')
    [IO.File]::WriteAllText($temporary,$updated,(New-Object Text.UTF8Encoding($false)))
    Move-Item -LiteralPath $temporary -Destination $configPath -Force
    $report.configurationChanged=$true; $report.result='existing_configuration_repaired'
    return $report
}

if ($MyInvocation.InvocationName -ne '.') {
    try {
        $base = Join-Path $env:LOCALAPPDATA 'TokenBots\Codex-native'
        if (-not $AppDirectory) {
            $current = Join-Path $base 'current-copy.txt'
            if (Test-Path -LiteralPath $current) { $AppDirectory = [IO.File]::ReadAllText($current).Trim() }
            else { throw 'Open the installed TokenBots Codex or select its installation directory.' }
        }
        $result = Repair-TokenBotsLogin $AppDirectory -ReadOnly:$CheckOnly
        $output = Join-Path $PSScriptRoot 'TokenBots-login-report.json'
        [IO.File]::WriteAllText($output,($result | ConvertTo-Json),(New-Object Text.UTF8Encoding($false)))
        Write-Host ('Result: ' + $result.result)
        Write-Host ('This device Key suffix: ' + $result.keySuffix + ' | Fingerprint: ' + $result.fingerprint)
        Write-Host ('HTTP status: ' + $result.httpStatus)
        Write-Host 'Your Key, project files and chat history are not included in this report.'
        if ($result.result -eq 'key_rejected') {
            Write-Host 'Sign in to the website. It will locate this exact Key. Restore it only if it was disabled by mistake.'
            Write-Host 'After restoring, run this tool again and reopen the original TokenBots shortcut.'
            if (-not $NoBrowser) { Start-Process $result.recoveryUrl }
        }
        if ($result.result -eq 'close_app_and_retry') { Write-Host 'Save your tasks, fully exit TokenBots Codex, then run this tool again.' }
        if ($result.configurationChanged) { Write-Host 'Original configuration backed up. Reopen the original TokenBots shortcut.' }
        Write-Host ('Report: ' + $output)
    } catch {
        # Exceptions may contain paths or credential-bearing configuration. Never print them.
        Write-Host '[REPAIR_STOPPED] Could not inspect this installation. No new Key was created. Contact TokenBots.'
        exit 1
    }
}

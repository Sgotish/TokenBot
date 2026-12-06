$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -ne 'Desktop') { throw 'Run with Windows PowerShell 5.1, not PowerShell 7.' }
$root = Split-Path $PSScriptRoot -Parent
$source = Join-Path $root 'integrations\model-catalog\codex-models.json'
$bytes = [IO.File]::ReadAllBytes($source)
$utf8 = [Text.Encoding]::UTF8.GetString($bytes)
$expected = $utf8 | ConvertFrom-Json
$report = @{ powershell = $PSVersionTable.PSVersion.ToString(); codePages = @() }
foreach ($codePage in @(936,950,1252)) {
    $legacyText = [Text.Encoding]::GetEncoding($codePage).GetString($bytes)
    $failed = $false
    try { $null = $legacyText | ConvertFrom-Json } catch { $failed = $true }
    $report.codePages += @{ codePage = $codePage; legacyParseFailed = $failed; legacyTextChanged = ($legacyText -cne $utf8) }
}
$temp = Join-Path $env:TEMP ('tb-model-encoding-' + [guid]::NewGuid().ToString('N'))
$app = Join-Path $temp 'app'
# Non-ASCII paths and existing text must also survive the update unchanged.
$profile = Join-Path $temp ([string][char]0x6D4B + [char]0x8BD5 + ' profile')
New-Item -ItemType Directory -Force $app,$profile | Out-Null
New-Item -ItemType File (Join-Path $app '.tokenbots-custom-copy') | Out-Null
$config = Join-Path $profile 'config.toml'
$original = "model = `"gpt-6.1-sol`"`r`n# $([char]0x6D4B)$([char]0x8BD5)`r`n[model_providers.fixture]`r`nbase_url = `"http://127.0.0.1/v1`"`r`n"
[IO.File]::WriteAllText($config,$original,(New-Object Text.UTF8Encoding($false)))
$auth = Join-Path $profile 'auth.json'
$history = Join-Path $profile 'existing-chat.jsonl'
[IO.File]::WriteAllText($auth,'{"fixture":"not-a-real-key"}')
[IO.File]::WriteAllText($history,'{"fixture":"preserve-conversation"}')
$authHash = (Get-FileHash $auth).Hash
$historyHash = (Get-FileHash $history).Hash
try {
    # Emulate a GBK ANSI default at the exact old Get-Content boundary without
    # changing the CI machine's locale or requiring an administrator/reboot.
    function Get-Content {
        param([switch]$Raw,[string]$LiteralPath)
        [Text.Encoding]::GetEncoding(936).GetString([IO.File]::ReadAllBytes($LiteralPath))
    }
    & (Join-Path $root 'integrations\windows-codex\native-menu\enable-models.ps1') -AppDirectory $app -ProfileDirectory $profile -CatalogPath $source
    $destination = Join-Path $profile 'tokenbots-models.json'
    if ((Get-FileHash $source).Hash -ne (Get-FileHash $destination).Hash) { throw 'Catalog bytes changed with the ANSI code page.' }
    $catalog = [IO.File]::ReadAllText($destination) | ConvertFrom-Json
    foreach ($slug in @('gpt-6.2-sol','gpt-6.2-astra')) { if ($catalog.models.slug -notcontains $slug) { throw '6.2 model missing.' } }
    $after = [IO.File]::ReadAllText($config)
    if (-not $after.EndsWith($original)) { throw 'Existing config or model selection changed.' }
    if ($after -notmatch '(?m)^model_catalog_json = ') { throw 'Catalog not configured.' }
    if ((Get-FileHash $auth).Hash -ne $authHash -or (Get-FileHash $history).Hash -ne $historyHash) { throw 'Credential or history changed.' }
    $before = (Get-FileHash $config).Hash
    & (Join-Path $root 'integrations\windows-codex\native-menu\enable-models.ps1') -AppDirectory $app -ProfileDirectory $profile -CatalogPath $source
    if ((Get-FileHash $config).Hash -ne $before) { throw 'Repeated repair changed config.' }
    $report.fixedCatalogByteExact = $true
    $report.authAndHistoryPreserved = $true
    $report.repeatedRepairStable = $true
    New-Item -ItemType Directory -Force (Join-Path $root 'reports') | Out-Null
    $report | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $root 'reports\model-encoding.json')
    $report | ConvertTo-Json -Depth 8 | Write-Host
} finally {
    Remove-Item Function:\Get-Content -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $temp -Recurse -Force
}

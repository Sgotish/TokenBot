$ErrorActionPreference='Stop'
New-Item -ItemType Directory -Force reports | Out-Null
$output=@(& ./integrations/windows-codex/native-menu/install.ps1 -PrepareOnly)
$app=$output[-1]
$key='fixture-only-not-a-real-key'
$id=([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($key)))).Replace('-','').Substring(0,16).ToLowerInvariant()
$profile=Join-Path $env:USERPROFILE ('.tokenbots-native-homes\'+$id)
New-Item -ItemType Directory -Force $profile | Out-Null
$env:CODEX_HOME=$profile
@'
model = "gpt-6.1-sol"
model_provider = "tokenbots_partner_20261016"
[model_providers.tokenbots_partner_20261016]
name = "TokenBots partner"
base_url = "http://127.0.0.1:18791/v1"
wire_api = "responses"
experimental_bearer_token = "fixture-only-not-a-real-key"
requires_openai_auth = false
'@ | Set-Content -Encoding ASCII (Join-Path $profile 'config.toml')
'{"OPENAI_API_KEY":"fixture-only-not-a-real-key"}' | Set-Content -Encoding ASCII (Join-Path $profile 'auth.json')
# The shipped browser installer validates the production origin locally. No
# request is made with this synthetic key; model requests stay on loopback.
'{"origin":"https://pilot.tokenbots.top","key":"fixture-only-not-a-real-key"}' | Set-Content -Encoding ASCII (Join-Path $app 'resources\tokenbots-native.json')
'{"electron-persisted-atom-state":{"electron:onboarding-projectless-completed":true}}' | Set-Content -Encoding ASCII (Join-Path $profile '.codex-global-state.json')
$sentinel=Join-Path $profile 'sessions\2026\12\04\existing-chat.jsonl'
New-Item -ItemType Directory -Force (Split-Path $sentinel -Parent) | Out-Null
[IO.File]::WriteAllText($sentinel,'{"synthetic":"preserve existing conversation"}')
$historyHash=(Get-FileHash $sentinel).Hash
$authHash=(Get-FileHash (Join-Path $profile 'auth.json')).Hash
$launcher="`$env:CODEX_HOME = '$($profile.Replace("'","''"))'`r`nStart-Process -FilePath (Join-Path `$PSScriptRoot 'ChatGPT.exe') -WorkingDirectory `$PSScriptRoot"
[IO.File]::WriteAllText((Join-Path $app 'launch-tokenbots.ps1'),$launcher)
$base=Join-Path $env:LOCALAPPDATA 'TokenBots\Codex-native'
[IO.File]::WriteAllText((Join-Path $base 'current-copy.txt'),$app)
$ota=Join-Path $app 'tokenbots-ota'
New-Item -ItemType Directory -Force $ota | Out-Null
[IO.File]::WriteAllText((Join-Path $ota 'installed'),'2026111501')
# Reproduce a pre-6.2 catalog without overwriting it inside the UI test later.
$oldCatalog=Get-Content -Raw integrations/model-catalog/codex-models.json | ConvertFrom-Json
$oldCatalog.models=@($oldCatalog.models | Where-Object { $_.slug -notmatch '^gpt-6\.2-' })
$oldCatalogPath=Join-Path $profile 'tokenbots-models.json'
[IO.File]::WriteAllText($oldCatalogPath,($oldCatalog|ConvertTo-Json -Depth 100),(New-Object Text.UTF8Encoding($false)))
$cfg=Join-Path $profile 'config.toml'
[IO.File]::WriteAllText($cfg,('model_catalog_json = '+(ConvertTo-Json -Compress $oldCatalogPath)+"`r`n"+[IO.File]::ReadAllText($cfg)))
$package=Join-Path $env:RUNNER_TEMP 'same-base-update'
New-Item -ItemType Directory -Force $package | Out-Null
foreach($name in @('enable-ota.ps1','ota-client.cjs','update-existing.ps1')) { Copy-Item (Join-Path 'integrations/windows-codex/native-menu' $name) $package }
Copy-Item tests/fixtures/menu-ota-2026120501.json (Join-Path $package 'ota-seed.json')
node tests/ota-candidate-asset.cjs tests/fixtures/menu-ota-2026120501.json (Join-Path $package 'browser-asset.json')
if($LASTEXITCODE-ne 0){throw 'Candidate signature failed'}
$asset=Get-Content -Raw (Join-Path $package 'browser-asset.json')|ConvertFrom-Json
curl.exe --fail --silent --show-error --max-time 180 $asset.url -o (Join-Path $package 'browser-tools.zip')
if($LASTEXITCODE-ne 0){throw 'Browser runtime download failed'}
# Exercise the previous shipped updater, without installing the new one first.
# Downloads are the verified candidate plus its unchanged public browser asset.
$oldUpdater=git show '659525e:integrations/windows-codex/native-menu/ota-client.cjs'
[IO.File]::WriteAllText((Join-Path $app 'ota-client.cjs'),($oldUpdater -join "`n"),(New-Object Text.UTF8Encoding($false)))
$node=Join-Path $app 'resources\cua_node\bin\node.exe'
& $node tests/ota-existing-prepare.cjs $app $package
if($LASTEXITCODE-ne 0){throw 'Previous shipped updater could not stage candidate'}
& $node (Join-Path $app 'ota-client.cjs') apply $app
if($LASTEXITCODE-ne 0){throw 'Previous shipped updater could not apply candidate'}
if((Get-Content -Raw (Join-Path $ota 'installed')).Trim()-ne '2026120501'){throw 'New release was not applied'}
if(@(Get-ChildItem (Join-Path $ota 'assets') -Filter '*.msix').Count){throw 'Same base was unnecessarily downloaded'}
if((Get-FileHash $sentinel).Hash-ne $historyHash -or (Get-FileHash (Join-Path $profile 'auth.json')).Hash-ne $authHash){throw 'Authentication or conversation changed'}
$catalog=Get-Content -Raw $oldCatalogPath|ConvertFrom-Json
foreach($slug in @('gpt-6.2-sol','gpt-6.2-astra')){if($catalog.models.slug-notcontains $slug){throw '6.2 catalog did not reach the existing profile'}}
if(-not([IO.File]::ReadAllText($cfg).Contains('model = "gpt-6.1-sol"'))){throw 'Existing model choice was changed'}
@{sameBaseDownloadSkipped=$true;catalogApplied=$true;authPreserved=$true;historyPreserved=$true;customerDeviceTested=$false;release=2026120501}|ConvertTo-Json|Set-Content reports/ota-existing.json
# Route only the usage-menu fixture to loopback after the real update completed.
# Leave the upgraded catalog, auth, history and config untouched.
'{"origin":"http://127.0.0.1:18791","key":"fixture-only-not-a-real-key","testOnlyLocalOrigin":true}' | Set-Content -Encoding ASCII (Join-Path $app 'resources\tokenbots-native.json')
./tests/windows-native-runtime.ps1 -AppDirectory $app -ExistingProfile

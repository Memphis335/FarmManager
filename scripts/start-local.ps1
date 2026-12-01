# Starts local Supabase (Auth, Postgres, Storage, Inbucket) and writes
# env/dart_defines.json for the Flutter app.
$ErrorActionPreference = 'Stop'

$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$backend = Join-Path $root 'backend'
$webPort = if ($env:WEB_PORT) { $env:WEB_PORT } else { '8080' }
$appUrl = "http://localhost:$webPort"

Write-Host "Starting Supabase from $backend"
Push-Location $backend
try {
  npx --yes supabase start
  if ($LASTEXITCODE -ne 0) { throw "supabase start failed ($LASTEXITCODE)" }

  $statusRaw = npx --yes supabase status -o env
  if ($LASTEXITCODE -ne 0) { throw "supabase status failed ($LASTEXITCODE)" }
}
finally {
  Pop-Location
}

$values = @{}
foreach ($line in ($statusRaw -split "`r?`n")) {
  if ($line -match '^\s*([A-Z0-9_]+)=(.*)$') {
    $val = $Matches[2].Trim().Trim('"')
    $values[$Matches[1]] = $val
  }
}

$apiUrl = $values['API_URL']
$anonKey = $values['ANON_KEY']
if (-not $anonKey) { $anonKey = $values['PUBLISHABLE_KEY'] }
if (-not $apiUrl -or -not $anonKey) {
  throw "Could not read API_URL and ANON_KEY from supabase status."
}

$defines = [ordered]@{
  SUPABASE_URL         = $apiUrl
  SUPABASE_ANON_KEY    = $anonKey
  INVITE_BASE_URL      = $appUrl
  APP_URL              = $appUrl
  TASK_PROOFS_BUCKET   = 'task-proofs'
}

$envDir = Join-Path $root 'env'
New-Item -ItemType Directory -Force -Path $envDir | Out-Null
$definesPath = Join-Path $envDir 'dart_defines.json'
$defines | ConvertTo-Json | Set-Content -Path $definesPath -Encoding utf8

Write-Host ""
Write-Host "Supabase API: $apiUrl"
Write-Host "Studio:       $($values['STUDIO_URL'])"
Write-Host "Inbucket:     $($values['INBUCKET_URL'])"
Write-Host "Wrote $definesPath"
Write-Host ""
Write-Host "Run the app:"
Write-Host "  flutter run -d chrome --web-port=$webPort --dart-define-from-file=env/dart_defines.json"

# One-command setup for a new machine. Clones the parent with submodules, installs each app,
# and creates .env.local files from the examples. It never fills in secrets.
# Usage:  powershell -ExecutionPolicy Bypass -File scripts/bootstrap.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'Node 24 is required (https://nodejs.org).' }
$major = [int](node -p "process.versions.node.split('.')[0]")
if ($major -lt 24) { Write-Warning "Node $major found; the apps use Node 24 (see .nvmrc)." }

git submodule update --init --recursive

foreach ($app in 'launcher', 'schedule', 'beverage', 'website') {
  $dir = Join-Path $root "apps/$app"
  Write-Host "== $app" -ForegroundColor Cyan
  Push-Location $dir
  npm ci
  $example = Join-Path $dir '.env.example'
  $target = Join-Path $dir $(if ($app -eq 'beverage') { '.env' } else { '.env.local' })
  if ((Test-Path $example) -and -not (Test-Path $target)) { Copy-Item $example $target; Write-Host "created $target (fill in values)" }
  Pop-Location
}
Write-Host "`nNext: build the database (database/README.md), fill in the .env files, then 'npm run dev' in each app." -ForegroundColor Green

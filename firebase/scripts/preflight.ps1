param(
  [string]$ProjectId = ""
)

$ErrorActionPreference = 'Stop'

function Require-Command([string]$name) {
  $cmd = Get-Command $name -ErrorAction SilentlyContinue
  if (-not $cmd) {
    throw "Missing required command: $name"
  }
}

Write-Output "== E-Voting Firebase preflight =="
Write-Output "Time: $(Get-Date -Format o)"
Write-Output ""

Require-Command node
Require-Command npm
Require-Command firebase

Write-Output "node: $(node --version)"
Write-Output "npm:  $(npm --version)"
Write-Output "firebase: $(firebase --version)"
Write-Output ""

if (-not (Test-Path "$PSScriptRoot\..\functions\package.json")) {
  throw "Expected firebase/functions/package.json not found. Run from repo checkout."
}

Push-Location (Join-Path $PSScriptRoot "..")
try {
  if (-not $ProjectId) {
    Write-Output "Tip: pass -ProjectId <id> to validate selected project."
  } else {
    Write-Output "ProjectId provided: $ProjectId"
  }

  Write-Output ""
  Write-Output "Checking Firebase auth status..."
  firebase login:list | Out-String | Write-Output

  if ($ProjectId) {
    Write-Output "Checking project access..."
    firebase projects:list | Select-String $ProjectId | Out-String | Write-Output
  }

  Write-Output ""
  Write-Output "Installing Functions dependencies (if needed)..."
  Push-Location "functions"
  try {
    npm install | Out-String | Write-Output
  } finally {
    Pop-Location
  }

  Write-Output ""
  Write-Output "Preflight checklist (manual):"
  Write-Output "- Confirm Firestore + Auth + (optional) FCM enabled"
  Write-Output "- Confirm config set: app.voter_secret"
  Write-Output "- Deploy rules/indexes/functions"
  Write-Output "- Bootstrap first admin (then rotate/remove app.bootstrap_secret)"
  Write-Output ""
  Write-Output "Preflight complete."
} finally {
  Pop-Location
}

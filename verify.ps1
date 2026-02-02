param(
  [Parameter(Mandatory=$true)]
  [string]$Src
)

$ErrorActionPreference = "Stop"

function Resolve-AbsolutePath {
  param([string]$Path)
  if ([string]::IsNullOrWhiteSpace($Path)) { throw "Path is empty." }
  return (Resolve-Path -LiteralPath $Path).Path
}

$scriptRoot = $PSScriptRoot
$patchesDir = Join-Path $scriptRoot "patches"
$srcPath = Resolve-AbsolutePath $Src

if (-not (Test-Path -LiteralPath $srcPath)) {
  throw "Chromium src path not found: $srcPath"
}

if (-not (Test-Path -LiteralPath (Join-Path $srcPath ".git"))) {
  throw "Not a git repository: $srcPath"
}

if (-not (Test-Path -LiteralPath $patchesDir)) {
  throw "Patches directory not found: $patchesDir"
}

Write-Host "Verifying Chromium source at $srcPath" -ForegroundColor Cyan
Push-Location $srcPath
try {
  $baseCommit = "607658e92b3e7"
  $headCommit = (git rev-parse HEAD).Trim()
  $isOnBase = $headCommit.StartsWith($baseCommit)

  if (-not $isOnBase) {
    Write-Host "WARNING: HEAD is not base commit $baseCommit (current: $headCommit)" -ForegroundColor Yellow
  } else {
    Write-Host "OK: HEAD is base commit $baseCommit" -ForegroundColor Green
  }

  $patches = Get-ChildItem -LiteralPath $patchesDir -Filter "*.patch" | Sort-Object Name
  if ($patches.Count -eq 0) {
    throw "No patch files found in $patchesDir"
  }

  $appliedOk = $true
  foreach ($patch in $patches) {
    Write-Host "Checking $($patch.Name)" -ForegroundColor Yellow
    git apply --check --allow-empty $patch.FullName
    if ($LASTEXITCODE -ne 0) {
      git apply --reverse --check --allow-empty $patch.FullName
      if ($LASTEXITCODE -ne 0) {
        $appliedOk = $false
        break
      } else {
        Write-Host "Already applied: $($patch.Name)" -ForegroundColor DarkYellow
      }
    }
  }

  if ($appliedOk) {
    Write-Host "OK: All patches can be applied cleanly." -ForegroundColor Green
  } else {
    Write-Host "FAILED: One or more patches cannot be applied cleanly." -ForegroundColor Red
    exit 1
  }
}
finally {
  Pop-Location
}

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

Write-Host "Applying patches to Chromium at $srcPath" -ForegroundColor Cyan
Push-Location $srcPath
try {
  $rebaseApply = Join-Path $srcPath ".git\rebase-apply"
  $rebaseMerge = Join-Path $srcPath ".git\rebase-merge"
  if ((Test-Path -LiteralPath $rebaseApply) -or (Test-Path -LiteralPath $rebaseMerge)) {
    throw "A previous git apply/am/rebase is in progress. Please run 'git am --abort' or 'git rebase --abort' in $srcPath and retry."
  }

  $patches = Get-ChildItem -LiteralPath $patchesDir -Filter "*.patch" | Sort-Object Name
  if ($patches.Count -eq 0) {
    throw "No patch files found in $patchesDir"
  }

  foreach ($patch in $patches) {
    Write-Host "Applying $($patch.Name)" -ForegroundColor Yellow

    $hasDiff = Select-String -LiteralPath $patch.FullName -Pattern "^diff --git |^GIT binary patch" -Quiet
    if (-not $hasDiff) {
      Write-Host "Skipping empty patch (no diff content): $($patch.Name)" -ForegroundColor DarkYellow
      continue
    }

    git apply --3way --allow-empty --check $patch.FullName
    if ($LASTEXITCODE -ne 0) {
      git apply --reverse --check --allow-empty $patch.FullName
      if ($LASTEXITCODE -eq 0) {
        Write-Host "Already applied: $($patch.Name)" -ForegroundColor DarkYellow
        continue
      }
      throw "Failed to apply patch: $($patch.Name). Check for conflicts."
    }

    git apply --3way --allow-empty $patch.FullName
    if ($LASTEXITCODE -ne 0) {
      throw "Failed to apply patch: $($patch.Name)."
    }
  }

  Write-Host "All patches applied." -ForegroundColor Green
}
finally {
  Pop-Location
}

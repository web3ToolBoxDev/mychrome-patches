@'
param(
  [string]$Src="C:\chromium\src"
)

Write-Host "Applying patches to Chromium at $Src"
Set-Location $Src

git am --3way C:\mychrome-patches\patches\*.patch

Write-Host "All patches applied."
'@ | Out-File -Encoding UTF8 C:\mychrome-patches\apply.ps1

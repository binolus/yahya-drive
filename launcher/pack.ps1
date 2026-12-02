# Packs a Flutter Windows release build into one portable YahyaDrive.exe.
#
#   powershell -ExecutionPolicy Bypass -File pack.ps1 [-AppDir <build\windows\x64\runner\Release>] [-Out <exe>]
param(
  [string] $AppDir = (Join-Path $PSScriptRoot '..\build\windows\x64\runner\Release'),
  [string] $Out = (Join-Path $PSScriptRoot '..\YahyaDrive.exe')
)
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot
$Work = Join-Path $Here 'build'
New-Item -ItemType Directory -Force $Work | Out-Null

if (-not (Test-Path (Join-Path $AppDir 'YahyaDriveApp.exe'))) { throw "No YahyaDriveApp.exe in $AppDir" }

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
Import-Module (Join-Path $vs 'Common7\Tools\Microsoft.VisualStudio.DevShell.dll')
Enter-VsDevShell -VsInstallPath $vs -SkipAutomaticLocation -DevCmdArguments '-arch=x64 -host_arch=x64' | Out-Null

Copy-Item (Join-Path $Here '..\branding\app_icon.ico') (Join-Path $Here 'app_icon.ico') -Force
Push-Location $Here
try {
  & rc.exe /nologo /fo "$Work\launcher.res" launcher.rc
  if ($LASTEXITCODE) { throw 'rc failed' }
  & cl.exe /nologo /O2 /MT /EHsc /std:c++17 /W4 /DUNICODE /D_UNICODE "/Fo$Work\\" launcher.cpp "$Work\launcher.res" `
    /link /SUBSYSTEM:WINDOWS /MANIFEST:EMBED /MANIFESTINPUT:launcher.manifest `
    user32.lib gdi32.lib shell32.lib ws2_32.lib "/OUT:$Work\launcher.exe"
  if ($LASTEXITCODE) { throw 'cl failed' }
} finally { Pop-Location }

$Zip = Join-Path $Work 'payload.zip'
if (Test-Path $Zip) { Remove-Item $Zip }
& "$env:SystemRoot\System32\tar.exe" -a -cf $Zip -C $AppDir *
if ($LASTEXITCODE) { throw 'tar failed' }

# The version is the payload's own hash, so any change unpacks afresh.
$Version = (Get-FileHash $Zip -Algorithm SHA256).Hash.Substring(0, 16).ToLower()
$PayloadSize = (Get-Item $Zip).Length

$tmp = "$Out.tmp"
Copy-Item "$Work\launcher.exe" $tmp -Force
$fs = [IO.File]::Open($tmp, 'Append')
try {
  $in = [IO.File]::OpenRead($Zip)
  try { $in.CopyTo($fs) } finally { $in.Dispose() }
  $trailer = [Text.Encoding]::ASCII.GetBytes($Version) + [BitConverter]::GetBytes([uint64]$PayloadSize) + [Text.Encoding]::ASCII.GetBytes('YDPAYLD1')
  $fs.Write($trailer, 0, $trailer.Length)
} finally { $fs.Dispose() }
Move-Item $tmp $Out -Force
Write-Host ("Built {0} ({1:N1} MB), payload version {2}" -f $Out, ((Get-Item $Out).Length / 1MB), $Version)

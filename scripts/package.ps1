# Builds "Little Companion" for Windows and a zip ready to attach to a GitHub Release.
#   powershell -ExecutionPolicy Bypass -File scripts\package.ps1 [version]
#     -> dist\Little Companion\LittleCompanion.exe, dist\LittleCompanion-<version>-windows-<arch>.zip
# Builds for this machine's processor. Not code-signed: a downloaded copy shows SmartScreen's warning once.
param([string]$Version = "dev")
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

Write-Host "building release..."
# A windowed program (no console), still started by Swift's ordinary main.
swift build -c release --product LittleCompanion -Xlinker /SUBSYSTEM:WINDOWS -Xlinker /ENTRY:mainCRTStartup
if ($LASTEXITCODE -ne 0) { throw "swift build failed" }
$bin = swift build -c release --show-bin-path

$app = "dist\Little Companion"
if (Test-Path $app) { Remove-Item $app -Recurse -Force }
New-Item $app -ItemType Directory -Force | Out-Null
Copy-Item "$bin\LittleCompanion.exe" $app
$art = Get-ChildItem $bin -Directory | Where-Object Name -Match '^LittleCompanion_LittleCompanion\.(bundle|resources)$'   # the name depends on Swift's build system
if (-not $art) { throw "the pets' pictures are missing from $bin" }
Copy-Item $art.FullName $app -Recurse
Copy-Item LICENSE "$app\LICENSE.txt"

# The Swift runtime and Microsoft's C++ runtime go beside the program, so there's nothing else to install.
$runtime = Split-Path (Get-Command swiftCore.dll).Source
Get-ChildItem "$runtime\*.dll" | Where-Object Name -NotMatch "Testing|XCTest" | Copy-Item -Destination $app
foreach ($dll in "vcruntime140.dll", "vcruntime140_1.dll", "msvcp140.dll") {
  $path = Join-Path $env:SystemRoot "System32\$dll"
  if (Test-Path $path) { Copy-Item $path $app } else { Write-Warning "$dll not found" }
}

$arch = if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { "arm64" } else { "x64" }
$zip = "dist\LittleCompanion-$Version-windows-$arch.zip"
if (Test-Path $zip) { Remove-Item $zip }
Compress-Archive -Path $app -DestinationPath $zip
Write-Host "done: $app"
Write-Host "      $zip  (attach this to a GitHub Release)"

# Installs, updates and uninstalls the installer in dist for real. For GitHub's machine: it uninstalls any copy you have.
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")
$setup = (Get-Item "dist\LittleCompanion-Setup*.exe").FullName
$dir = "$env:LOCALAPPDATA\Programs\Little Companion"; $exe = "$dir\LittleCompanion.exe"
$link = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Little Companion.lnk"
$run = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$saves = "$env:LOCALAPPDATA\LittleCompanion"
function Check($what, $ok) { if (-not $ok) { throw "FAILED: $what" }; Write-Host "ok: $what" }
function LoginEntry { if (Test-Path $run) { (Get-ItemProperty $run).'Little Companion' } }   # a new account has no Run key yet
function Setup($options) {
    $p = Start-Process $setup "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG=dist\setup.log $options" -PassThru -Wait
    if ($p.ExitCode -ne 0) { Get-Content dist\setup.log -Tail 40; throw "setup exited with $($p.ExitCode)" }
}

$env:LC_PET = "ollie"   # straight to a pet: test-garden.ps1 tests the first launch
Setup
Check "the app is installed for this user" (Test-Path $exe)
Check "it's in the Start menu" (Test-Path $link)
Check "open at login is off unless asked for" (-not (LoginEntry))

$pet = Start-Process $exe -PassThru
Start-Sleep 10
Check "the installed app runs" (-not $pet.HasExited)
Setup '/TASKS="openatlogin"'
Check "updating quits a running pet" $pet.HasExited
Check "it quit by itself, not by force (exit code $($pet.ExitCode))" ($pet.ExitCode -eq 0)
Check "open at login is on when asked for" ((LoginEntry) -eq "`"$exe`"")
Setup
Check "another update leaves open at login on" ((LoginEntry) -eq "`"$exe`"")
Check "the pet was saved" (Get-ChildItem "$saves\state*.json" -ErrorAction SilentlyContinue)

$pet = Start-Process $exe -PassThru
Start-Sleep 5
Start-Process "$dir\unins000.exe" "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART" -Wait
Start-Sleep 5   # the uninstaller finishes from a copy of itself
Check "uninstalling quits a running pet" $pet.HasExited
Check "the app is gone" (-not (Test-Path $dir))
Check "it's gone from the Start menu" (-not (Test-Path $link))
Check "it no longer opens at login" (-not (LoginEntry))
Check "the saved pet is still there" (Get-ChildItem "$saves\state*.json")

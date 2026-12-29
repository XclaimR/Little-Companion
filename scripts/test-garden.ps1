# A first launch for real, playing itself: the garden opens, Moth is chosen and named, flies home and is saved. Leaves pictures in dist\garden.png.
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
$saves = Join-Path $env:TEMP "lc-garden-$PID"
$env:LC_SAVES = $saves; $env:LC_GARDEN = "moth:Luna"; $env:LC_TOP = "1"
$pet = Start-Process "dist\Little Companion\LittleCompanion.exe" -PassThru
$b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $w = [int]($b.Width / 2); $h = [int]($b.Height / 2)
$sheet = New-Object Drawing.Bitmap ($w * 4), ($h * 4); $g = [Drawing.Graphics]::FromImage($sheet)
for ($i = 0; $i -lt 16; $i++) {   # half a minute
    Start-Sleep -Milliseconds 1900
    $shot = New-Object Drawing.Bitmap $b.Width, $b.Height
    [Drawing.Graphics]::FromImage($shot).CopyFromScreen(0, 0, 0, 0, $b.Size)
    $g.DrawImage($shot, ($i % 4) * $w, [math]::Floor($i / 4) * $h, $w - 4, $h - 4); $shot.Dispose()
}
$sheet.Save("$PWD\dist\garden.png")
$gone = $pet.HasExited; if (-not $gone) { Stop-Process $pet; $pet.WaitForExit() }
if ($gone) { throw "FAILED: it stopped by itself, exit code $($pet.ExitCode)" }
if ((Get-Content "$saves\current") -ne "moth") { throw "FAILED: Moth isn't the pet at home" }
if ((Get-Content "$saves\friends.json" | ConvertFrom-Json).moth.name -ne "Luna") { throw "FAILED: the name wasn't saved" }
if (-not (Test-Path "$saves\state-moth.json")) { throw "FAILED: Moth's life wasn't saved" }
Remove-Item $saves -Recurse
Write-Host "ok: chosen, named, home and saved"

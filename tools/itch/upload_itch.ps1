# Upload the exported game to itch.io, so that the game's update pop-up and the itch app see the new version.
# Run from the project folder in PowerShell:   powershell -ExecutionPolicy Bypass -File tools\itch\upload_itch.ps1
# Once before the first time: put butler.exe (https://itchio.itch.io/butler) in tools\itch and run  tools\itch\butler.exe login
# Every time: export "Windows Desktop" in Godot first (Realmlings.exe, here or in the build folder).
$ErrorActionPreference = "Stop"

$cfg = Get-Content "data\update.json" -Raw | ConvertFrom-Json
if ($cfg.page -notmatch '^https://([A-Za-z0-9_-]+)\.itch\.io/([A-Za-z0-9_-]+)/?$') {
    Write-Host "data\update.json has no itch.io page yet (https://<name>.itch.io/<game>)." -ForegroundColor Red; exit 1
}
$target = ("{0}/{1}:{2}" -f $Matches[1], $Matches[2], $cfg.channel).ToLower()

$line = Select-String -Path "project.godot" -Pattern '^config/version="([0-9.]+)"' | Select-Object -First 1
$version = $line.Matches[0].Groups[1].Value

$butler = "tools\itch\butler.exe"
if (-not (Test-Path $butler)) {
    if (Get-Command butler -ErrorAction SilentlyContinue) { $butler = "butler" }
    else { Write-Host "butler.exe isn't in tools\itch: download it from https://itchio.itch.io/butler" -ForegroundColor Red; exit 1 }
}

# the newest Realmlings.exe of the two places it may be exported to
$exe = @("Realmlings.exe", "build\Realmlings.exe") | Where-Object { Test-Path $_ } | Get-Item | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $exe) { Write-Host "No Realmlings.exe found: export Windows Desktop in Godot first." -ForegroundColor Red; exit 1 }
$has = $exe.VersionInfo.FileVersion
if ($has -and $has -ne "$version.0") {
    Write-Host "$($exe.FullName) is version $has, but the project is $version. Export it again first." -ForegroundColor Red; exit 1
}

# a folder with only the game in it is what gets uploaded
$dir = "build\itch"
if (Test-Path $dir) { Remove-Item "$dir\*" -Recurse -Force } else { New-Item -ItemType Directory $dir | Out-Null }
Copy-Item $exe.FullName "$dir\Realmlings.exe"

Write-Host "Uploading Realmlings $version (made $($exe.LastWriteTime)) to $target ..."
& $butler push $dir $target --userversion $version
if ($LASTEXITCODE -ne 0) { Write-Host "The upload failed (see above)." -ForegroundColor Red; exit 1 }
Write-Host "Done. Testers with an older version see 'Update available' the next time they start the game." -ForegroundColor Green

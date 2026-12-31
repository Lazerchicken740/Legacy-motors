# Legacy Motors: builds the release zip. The layout is the one 6Mods installs for a VISE mod and the
# same one a player unpacks by hand into the game's folder (the one with vise_core.dll):
#   scripts\legacymotors.luau               the app
#   scripts\lib\legacymotors_*.luau         its own libraries (VISE's as legacymotors_udj_*)
#   scripts\legacymotors_assets\*           the tile's icon and the lettering
#   plugins\legacymotors_garage.asi         makes the cars the app brings (garage-plugin\)
#   HOW TO INSTALL.txt                      for people unpacking by hand (6Mods skips .txt files)
# No "packages" folder (6Mods drops those). Needs only VISE.
param([string]$Version = '1.0.0', [string]$Luau)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object Text.UTF8Encoding($false)
$root = $PSScriptRoot
$src = "$root\src"
$out = "$root\out\$Version"
if (Test-Path -LiteralPath $out) { throw "$out is there already: bump the version or remove it" }

# the car photos are kept as one file on GitHub (368 pictures)
$photos = "$src\scripts\legacymotors_assets\cars"
if (Test-Path "$root\car-photos.zip") { Expand-Archive "$root\car-photos.zip" $photos -Force }

if ($Luau) { & "$root\tools\test.ps1" -Luau $Luau }

$tree = "$out\tree"
New-Item -ItemType Directory -Force $tree | Out-Null
Copy-Item -Path "$src\scripts" -Destination $tree -Recurse
# the garage plugin, built fresh
cmd /c "`"$env:USERPROFILE\.cargo\bin\cargo.exe`" build --release --quiet --manifest-path `"$root\garage-plugin\Cargo.toml`" 2>nul"
if ($LASTEXITCODE -ne 0) { throw 'the garage plugin does not build' }
New-Item -ItemType Directory -Force "$tree\plugins" | Out-Null
Copy-Item "$root\garage-plugin\target\release\legacymotors_garage.dll" "$tree\plugins\legacymotors_garage.asi"

# Checks: every require names a file in the zip (or the GTA 5 Cars loader's list, which may be absent),
# every picture named is in the zip, nothing of Sahara Flex's is left, no packages folder.
$s = "$tree\scripts"
foreach ($m in (Get-ChildItem $s -Recurse -Filter *.luau | Select-String -Pattern 'require, "@?/?([a-z_0-9]+)"|require\("@?/?([a-z_0-9]+)"\)' -AllMatches)) {
    foreach ($g in $m.Matches) {
        $n = if ($g.Groups[1].Success) { $g.Groups[1].Value } else { $g.Groups[2].Value }
        if ($n -eq 'gta5cars_installed' -or $n -eq 'name') { continue }
        if (-not (Test-Path "$s\lib\$n.luau")) { throw "$($m.Filename) needs $n.luau, not in the zip" }
    }
}
foreach ($m in (Get-ChildItem $s -Recurse -Filter *.luau | Select-String -Pattern '"(legacymotors_assets/[A-Za-z_0-9\-]+\.(png|wav))"' -AllMatches)) {
    foreach ($g in $m.Matches) { if (-not (Test-Path "$s\$($g.Groups[1].Value)")) { throw "missing $($g.Groups[1].Value)" } }
}
# every car of the catalogue: its four pictures and its description
$descs = Get-Content "$s\lib\legacymotors_descriptions.luau" -Raw
foreach ($m in (Select-String -Path "$s\lib\legacymotors_catalog.luau" -Pattern 'model = "([a-z0-9]+)_gta5"' -AllMatches)) {
    $car = $m.Matches[0].Groups[1].Value
    foreach ($part in '', '_s', '_paint', '_gloss') {
        if (-not (Test-Path "$s\legacymotors_assets\cars\$car$part.png")) { throw "$car has no picture $car$part.png" }
    }
    if ($descs -notmatch "(?m)^\s*$car = `"") { throw "$car has no description" }
}
$left = Get-ChildItem $s -Recurse -Filter *.luau | Select-String -Pattern 'saharaflex|flex_[a-z]+"'
if ($left) { throw "left over: $($left[0].Filename):$($left[0].LineNumber)" }
if (Get-ChildItem $tree -Recurse -Directory | ? Name -eq 'packages') { throw 'a packages folder would be dropped by 6Mods' }

[IO.File]::WriteAllText("$tree\HOW TO INSTALL.txt", @"
Legacy Motors ${Version}: buy the GTA 5 cars of the "GTA 5 Cars" packs from your phone. Needs VISE only.

6Mods: press Install. That is all.

By hand: unpack this zip into the game's folder (the one with vise_core.dll), saying yes to merging folders.
  scripts\legacymotors.luau                  the app
  scripts\lib\legacymotors_*.luau            what it needs
  scripts\legacymotors_assets\...            its icon, lettering and car photos
  plugins\legacymotors_garage.asi            makes the cars the app brings to you
To remove it by hand, delete those files again (your purchases are kept in VISE's saved data).

Open it from the "Legacy Motors" tile on your phone. If other apps fill the first page, the tile is on the next one
(Down on the bottom row); or, with the phone's home screen up, press L, or LB and RB together. The Store lists the cars by class with their prices; a car
whose pack is not installed is greyed out and its page tells you which pack to install. Choose a colour and pay
from your bank balance: the car is yours at once, and its first delivery is included. Put the phone away and it
is brought to the road nearest you.

The Garage (LB/RB, or Q/E) keeps every car you bought, by its own name, with its colour and the parts you have
fitted since. For a small fee it is brought to you again, as you had it, also after you wrecked it. A car that is
out has a red car icon on the map; Return to Garage, on its page, puts it back for free. Sell, on the page of a
car that is in the garage, sells it for 60% of its price. The garage holds 68 cars. The app
keeps this record itself: these cars are not in Scooter Brothers.

Works with any of the GTA 5 Cars packs installed, all of them, or none (then every car is greyed out).
"@.Replace("`n", "`r`n"), $utf8)

Add-Type -AssemblyName System.IO.Compression.FileSystem
$zipPath = "$out\Legacy Motors $Version.zip"
$zip = [IO.Compression.ZipFile]::Open($zipPath, 'Create')
try {
    foreach ($f in Get-ChildItem $tree -Recurse -File) {
        $rel = $f.FullName.Substring($tree.Length + 1).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $rel, 'Optimal')
    }
} finally { $zip.Dispose() }
$n = @(Get-ChildItem $tree -Recurse -File).Count
"zip: $zipPath ($n files, $([math]::Round((Get-Item $zipPath).Length / 1KB)) KB)"

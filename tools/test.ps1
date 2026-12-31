# Legacy Motors: compiles every script, then runs tools\mock_test.luau (paint chart and a whole
# delivery against a pretend game). Needs luaucheck.exe (a Luau built with the mlua crate).
param([Parameter(Mandatory)][string]$Luau)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$src = "$root\src\scripts"
& $Luau compile (Get-ChildItem $src -Recurse -Filter *.luau | % FullName)
if ($LASTEXITCODE -ne 0) { throw 'a script does not compile' }

# the app's own modules, and pretend VISE libraries
$fakes = @{
    legacymotors_udj_world_nav = @'
return {
    player_coords = function() return true, 100, 200, 10 end,
    dist2d = function(ax, ay, bx, by) return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) end,
    BlipTracker = { new = function() return {
        tick = function() end,
        add_coord_blip = function(_, x, y, z, o)
            if NO_BLIP_YET then return nil end
            BLIPS = BLIPS or {}
            NEXT_BLIP = (NEXT_BLIP or 0) + 1
            BLIPS[NEXT_BLIP] = { x = x, y = y, z = z, o = o }
            return NEXT_BLIP
        end,
        set_blip_coords = function(_, id, x, y, z) assert(BLIPS[id], "a marker that is gone was moved"); BLIPS[id].x, BLIPS[id].y = x, y; return true end,
        remove_blip = function(_, id) BLIPS[id] = nil; return true end,
    } end },
    COLORS = { RED = 1 },
    offset_from_heading = function(x, y, z, h, f, r) return x + (r or 0), y + f, z end,
    resolve_ground_z = function(x, y, hint) return hint - 2, true end,
}
'@
    legacymotors_udj_vise_helpers = @'
return {
    debit_bank_account = function(n) local t = vise.native.call("VISE::_BANK_DEBIT", "i64->i64", n); return true, t end,
    credit_bank_account = function(n) local t = vise.native.call("VISE::_BANK_CREDIT", "i64->i64", n); return true, t end,
    set_petrol_level_fraction = function() return true end,
    set_vehicle_petrol_tank_health = function() return true end,
    current_vehicle = function() return DRIVING end,
    player_ped = function() return "PLAYER_PED_16BYT" end,
    entity_heading = function() return true, 0 end,
    teleport_entity = function(v, x, y, z, h) PUT = { vehicle = v, x = x, y = y, z = z, heading = h }; return true end,
}
'@
    legacymotors_udj_game_ui = @'
return { map = {
    sprite = function(name, o) assert(#o.rgba == o.width * o.height * 4, "the icon is not whole: " .. #o.rgba); return 77 end,
    style = function(name, o) assert(o.sprite == 77 and o.parent, "a style without the icon"); return 78 end,
} }
'@
    legacymotors_udj_vehicle_helpers = 'return { current_vehicle = function() return nil end }'
}
# VISE gives scripts no os, io or debug: neither do the mock runs (os.time once froze the app)
$noStd = 'os = nil; io = nil; debug = nil'
$bad = Get-ChildItem $src -Recurse -Filter *.luau | Select-String -Pattern '\b(os|io|debug)\.[a-z]+\(' | ? { $_.Line -notmatch '^\s*--' }
if ($bad) { throw "VISE has no os/io/debug: $($bad[0].Filename):$($bad[0].LineNumber)" }
$sb = New-Object Text.StringBuilder
[void]$sb.AppendLine($noStd)
[void]$sb.AppendLine('MODULES = {}')
foreach ($f in Get-ChildItem "$src\lib" -Filter 'legacymotors_*.luau') {
    if ($f.BaseName -in 'legacymotors_view', 'legacymotors_phone', 'legacymotors_tile') { continue }
    [void]$sb.AppendLine("MODULES[`"$($f.BaseName)`"] = function()`n$([IO.File]::ReadAllText($f.FullName))`nend")
}
foreach ($k in $fakes.Keys) { [void]$sb.AppendLine("MODULES[`"$k`"] = function()`n$($fakes[$k])`nend") }
[void]$sb.AppendLine([IO.File]::ReadAllText("$PSScriptRoot\mock_test.luau"))
$t = Join-Path ([IO.Path]::GetTempPath()) 'legacymotors-mock.luau'
[IO.File]::WriteAllText($t, $sb.ToString())
& $Luau run $t
if ($LASTEXITCODE -ne 0) { throw 'the mock run failed' }

# the whole app against a pretend phone (mock_app.luau brings its own pretend VISE libraries)
$sb = New-Object Text.StringBuilder
[void]$sb.AppendLine($noStd)
[void]$sb.AppendLine('MODULES = {}')
foreach ($f in Get-ChildItem "$src\lib" -Filter 'legacymotors_*.luau') {
    [void]$sb.AppendLine("MODULES[`"$($f.BaseName)`"] = function()`n$([IO.File]::ReadAllText($f.FullName))`nend")
}
[void]$sb.AppendLine("MODULES[`"legacymotors`"] = function()`n$([IO.File]::ReadAllText("$src\legacymotors.luau"))`nend")
[void]$sb.AppendLine([IO.File]::ReadAllText("$PSScriptRoot\mock_app.luau"))
$t = Join-Path ([IO.Path]::GetTempPath()) 'legacymotors-mock-app.luau'
[IO.File]::WriteAllText($t, $sb.ToString())
& $Luau run $t
if ($LASTEXITCODE -ne 0) { throw 'the app mock run failed' }

# every slot the car pack uses is one the app saves
$pack = "C:\gta 6\vodka-win64\scripts\lib\gta5cars_parts.luau"
if (Test-Path -LiteralPath $pack) {
    $specs = Get-Content -LiteralPath "$(Split-Path $PSScriptRoot)\src\scripts\lib\legacymotors_specs.luau" -Raw
    $slots = @(Select-String -LiteralPath $pack -Pattern "\{ (0x[0-9A-F]{8}), 0x" | ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique)
    $lost = @($slots | Where-Object { -not $specs.Contains("{ $_, ") })
    if ($lost.Count) { throw "slots the car pack uses that are not saved: $lost" }
    "car pack: all $($slots.Count) slots are saved"
}

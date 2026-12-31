# Legacy Motors: copies VISE's own Luau libraries into src\scripts\lib as legacymotors_udj_*, so this app
# never shares (or fights over) a copy with another mod. Taken from Sahara Flex's copies (saharaflex_udj_*),
# the versions proven in game with the phone screen. Run once, or again to take newer copies.
param([string]$From = 'C:\gta 6\vodka-win64\scripts')
$ErrorActionPreference = 'Stop'
$utf8 = New-Object Text.UTF8Encoding($false)
$root = Split-Path $PSScriptRoot
$lib = "$root\src\scripts\lib"
$assets = "$root\src\scripts\legacymotors_assets"
$LIBS = 'ui_kit_draw', 'ui_kit_font', 'ui_kit_input', 'ui_kit_game', 'game_ui', 'game_ui_native', 'prompt_helpers',
    'list_menu_helpers', 'world_nav', 'vise_helpers', 'vehicle_helpers'
foreach ($n in $LIBS) {
    $t = [IO.File]::ReadAllText("$From\lib\saharaflex_udj_$n.luau")
    $t = $t.Replace('saharaflex_udj_', 'legacymotors_udj_').Replace('saharaflex_assets/atlas.png', 'legacymotors_assets/atlas.png').Replace('saharaflex_ui_kit_atlas', 'legacymotors_ui_kit_atlas')
    if ($t -match 'saharaflex') { throw "$n still names saharaflex" }
    [IO.File]::WriteAllText("$lib\legacymotors_udj_$n.luau", $t, $utf8)
}
Copy-Item "$From\saharaflex_assets\atlas.png" "$assets\atlas.png" -Force
Copy-Item "$From\saharaflex_assets\Roboto-saharaflex.txt" "$assets\Roboto-legacymotors.txt" -Force
Copy-Item "$From\saharaflex_assets\VISE-Luau-library-MIT-saharaflex.txt" "$assets\VISE-Luau-library-MIT-legacymotors.txt" -Force
"vendored $($LIBS.Count) libraries"

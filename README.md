# Legacy Motors

A car dealership app for the phone in GTA 6. Buy the cars of the "GTA 5 Cars" packs, have them delivered, modify them, and get them back as you left them. Needs VISE, with its ViceHook.

This is the full source of version 1.10.0.

## Where the source of `legacymotors_garage.asi` is

`garage-plugin/src/lib.rs` is all of it: one Rust file, no outside crates.

The plugin does one job: it makes the car the app is delivering. The app sends the event `legacymotors:make` with a model, a position and a direction. The plugin calls ViceHook's `spawnVehicle` and answers with `legacymotors:made`. It has no code for the internet, for files, or for starting other programs.

## Build the .asi

Install [Rust](https://rustup.rs) for Windows (MSVC), then:

```
cd garage-plugin
cargo build --release
```

This makes `garage-plugin/target/release/legacymotors_garage.dll`. The release zip has this same file, renamed to `legacymotors_garage.asi`. A build made with another Rust version or in another folder may differ in some bytes.

`cargo test` runs the plugin's own tests.

## Build the whole mod

In PowerShell, from the top folder:

```
.\build.ps1 -Version 1.10.0
```

This makes the release zip in `out\1.10.0`.

## What is in each folder

| Folder | What it is |
| --- | --- |
| `garage-plugin` | Source of `legacymotors_garage.asi` (Rust) |
| `src/scripts` | The phone app (Luau, run by VISE) |
| `src/scripts/lib/legacymotors_udj_*` | Copies of VISE's own Luau libraries (MIT) |
| `src/scripts/legacymotors_assets` | Icon and lettering |
| `car-photos.zip` | The store's 368 car pictures, in one file; `build.ps1` unpacks them |
| `tools` | Tests, and the scripts that made the pictures and lists |

## Credits

- VISE's Luau libraries: MIT License, in `src/scripts/legacymotors_assets/VISE-Luau-library-MIT-legacymotors.txt`
- Roboto lettering: Google, Apache License 2.0
- Car photos in the store: from Grand Theft Auto V by Rockstar Games; six are screenshots of the pack cars in GTA 6
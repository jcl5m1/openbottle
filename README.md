# OpenBottle

Run Windows programs on Apple Silicon Macs using open source parts:

- **Wine 11.23** (LGPL) runs Windows programs
- **DXMT 0.81** (LGPL) translates Direct3D 10/11 to Metal
- **A patched Wine Mac driver** connects the two (`patches/`)
- **`bin/openbottle`** manages bottles and Steam

## Build

Needs Xcode, Rosetta and `brew install bison`. Uses about 4 GB in `vendor/`.

    scripts/fetch.sh              # download pinned, checksummed components
    scripts/build-driver.sh       # build only the two patched files
    scripts/assemble-runtime.sh   # create runtime/
    tests/run.sh                  # Direct3D 11 test, 64- and 32-bit

## Use

    bin/openbottle create games
    bin/openbottle run games /path/to/program.exe
    bin/openbottle install-steam games
    bin/openbottle steam games
    bin/openbottle play games 2929250

Bottles live in `~/Library/Application Support/OpenBottle/bottles`.
Per-bottle settings go in `openbottle.env` inside the bottle.

## Why the patches

Stock Wine hides the Mac driver functions DXMT needs, and Wine 11 changed the
window data layout DXMT expects. `dxmt.c` exports a `macdrv_functions` table that
gives DXMT a managed client surface and keeps it in step with window changes.

Wine also can't show drawing done by a separate GPU process, which leaves Steam's
sign-in window black. The second patch adds `OPENBOTTLE_APPEND_ARGS`, for example
`steamwebhelper.exe=--in-process-gpu`, which the Steam commands set automatically.

## Limits

- Direct3D 12 isn't supported. Direct3D 9 uses Wine's own, slower path.
- Everything here is Intel code and depends on Rosetta.
- Kernel-level anti-cheat won't work.

## Mac app icons

`openbottle make-app <bottle> <app-id> <exe> <name> <icon.ico> [args]` makes an app in `~/Applications`.
Opening it starts Steam in the background if needed, waits for sign-in, then starts the game.
The app calls this checkout of OpenBottle, so make it again if you move the folder.

## Performance overlay

Put `MTL_HUD_ENABLED=1` in the bottle's `openbottle.env` to show Apple's Metal
overlay. Hide or show it while playing with Shift+F9 (add fn on a MacBook), or
by holding both stick clicks (L3 + R3) on a controller for half a second.

## Keeping bottles on another drive

Wine needs links and ownership that ExFAT lacks, so use an APFS disk image on
the drive. Move `bottles` (from `~/Library/Application Support/OpenBottle`),
`runtime` and `vendor` into it, leave symlinks behind, and put the image's path
in `~/Library/Application Support/OpenBottle/disk`. The image is then opened
when needed, and `launch` keeps the last 10 save backups on the Mac.

## License

OpenBottle is under the [Apache License 2.0](LICENSE), except for `patches/`.
The patches modify Wine, so they are under Wine's license, the
[GNU LGPL 2.1](patches/LICENSE) or any later version.

Wine, DXMT and llvm-mingw are not included. `scripts/fetch.sh` downloads them,
and each keeps its own license. Not affiliated with Wine, CodeWeavers or Valve.

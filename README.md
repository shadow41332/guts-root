# Jollys Loader

Combined mod injector for Meta Quest by **Jolly** / Null Meridian Interactive

Discord: https://discord.gg/F9hGKcV5e

## Download

**[jollys-loader.apk](jollys-loader.apk)** (23.5 MB)

frida-inject arm64 bundled. Fully self-contained, no extra setup needed.

## Features

### Gilla Mods
- Staff/Dev role spoof (owner permissions)
- All cosmetics unlocked (staff exclusives included)
- Free shop (0 cost)
- Unkillable / God mode
- Become monster
- Anti-ban / anti-report
- Root hide + app safety bypass
- **Owner Menu**: mod room access, bypass all restrictions, infinite currency, kick/ban/give commands

### Orion Drift Mods
- Entitlement bypass
- All cosmetics unlocked
- Free shop / infinite Driftium
- Admin role (panel + God Mic + Dev Cam)
- God mode, fly, noclip, infinite boost, invisible, slow motion
- Admin commands: spawn/remove ball, reset arena, force goals, end match

## How It Works

1. Sideload `jollys-loader.apk` onto rooted Quest
2. Open app, grant SU
3. Select game (Orion Drift or Gilla)
4. Tap INJECT
5. For Gilla: persistent watcher daemon auto-injects every time Gilla launches
6. Boot service auto-starts watcher on reboot
7. Toggle mods live from the app UI

## Requirements

- Rooted Meta Quest (Magisk or KernelSU)

## Source

Full source code in [`jollys-loader-src/`](jollys-loader-src/)

Build with Android SDK:
```bash
cd jollys-loader-src
bash build.sh
```

## Also In This Repo

- `GUTS-Gilla-v4.apk` / `GUTS-OD-Loader-v4.apk` - older GUTS loaders
- `project-comp-files/` - Comp Build project files
- `voice-files/` - extracted game audio

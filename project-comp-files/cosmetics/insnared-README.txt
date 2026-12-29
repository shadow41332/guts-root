# insnared cosmetics — v0.3.0, game build 97375166

For Orion Drift Quest **97375166 / 1.0.78384**. The default build follows the supplied
`UnlockAllCosmetics_All` patch, using **all 1,179 cosmetic IDs from this game's catalog**.
It replaces only `UI/WBP_CosmeticsUI` and `UI/WBP_Customization`: no pawn replacement,
custom menu, ESP, movement feature, DLL or native injection is included.

## Current game update and disconnect scope

This version uses `Downloads/97375166` for the matching SDK, the verified
`main.97375166.com.AnotherAxiom.A2.obb` for the actual catalog/assets, and the native
library pulled read-only from the matching installed 1.0.78384 APK. It adds `PatternCozy`
to all 1,178 previous cosmetic IDs. The current kiosk files are byte-identical to the
previous base, and current native signatures and all 30 serialized slot enum entries
were checked. Retoc extraction and final import resolution now use the new game's
containers rather than the old build's global data.

The creator clarified that avoiding kicks is preventative: no existing kick/disconnect
was reported. This is a matching-build compatibility update, **not a kick-blocking hook
or a guarantee that servers will accept inventory/equip requests**. The reference's
network behavior is unchanged. No moderation, validation, login, heartbeat or
disconnect handling is suppressed. No room-join/disconnect gameplay test was performed.
If a disconnect occurs, capture its actual reason using `scripts/collect_logs.py`.

## Recovered reference behavior

When either stock kiosk widget refreshes its slot options:

1. Check that the widget's local `VRPawn` is valid.
2. For each cosmetic whose native quantity is exactly zero, call
   `AddItemToInventoryById(id)`, then `Server_AddItemToInventoryById(id)`.
3. Call `ClientWriteInventoryPersistentDataThrottled()` once after the scan.
4. Continue the original kiosk population, filtering and equip logic unchanged.

This is reconstructed cooked Blueprint bytecode, not recovered original editor graphs.
The generator reproduces both supplied reference prefixes **byte-for-byte**, and proves
that the rest of each refresh function is the stock code with only absolute branch addresses relocated.
The three native inventory functions were also checked against the current ARM64 binary.

The reference lists 1,116 IDs. The new build keeps its 1,056 IDs that still exist in the current
catalog, adds the 123 current cosmetic IDs it lacks, and omits 60 absent/misspelled old IDs.
All exact catalog spellings are preserved, including `ColroPresetDazzleEmissive`.
The three currency rows and three bundle rows are not included.

## Local equip/rig refresh

The previous build updated the local inventory but left the stock equip handler unchanged.
The connected Quest's logs confirm v0.2.0 mounted and native equip events occurred. Current native
code separately validates appearance changes against the server's inventory; local additions and
an equipped thumbnail do not establish server ownership or a rendered outfit update.

After the stock equip **or unequip** handler finishes, the retained v0.2.2 fix reads all 29 native equipped slots,
copies only those actual IDs into the local player's entity cosmetic snapshot, then invokes the
native `OnRep_CosmeticsFragment` refresh. Invalid pawn/entity references are skipped. Other cosmetic
fields are retained. Stock slot/ownership checks, equip/unequip calls and UI logic remain in place.
This is a **local visual synchronization fix**, not a new server grant or promise of remote visibility.
The fix has not yet been verified by wearing an item on the headset.

### v0.2.2 crash correction

The user-provided captures reproduce a v0.2.1 GameThread SIGSEGV at `0x90` while initializing
the local visual snapshot. That build put an object context around a struct-member expression,
but Unreal evaluates the struct operand against `Stack.Object`, not that outer context.
This incorrectly accessed an entity property on the kiosk widget and produced the invalid array
address `0x88`. v0.2.2 puts the entity context directly on the struct-property read instead.
Regression tests reject the actual shipped v0.2.1 bytecode and validate the corrected ordering.
An unchanged selected slot now also skips the notification, avoiding repeated OnRep delegate
notifications if kiosk selection callbacks re-enter. See `analysis/reports/equip-crash-root-cause.md`.

**Do not reinstall the old v0.2.1 dated ZIP.** The corrected build has not yet had a headset run;
passing the bytecode/context checks is not proof that no other runtime issue remains.

**Gameplay, server acceptance, remote visibility and persistence are unverified.** The patch issues
the same native requests as the reference; successful packaging does not establish that a game
server will accept them or that every catalog row is usable. No headset installation or live-server
request is performed by the build tools.

## Build

Requires Python 3.11+, the configured retoc with its Oodle decoder, and the local game/reference
files in `project.json`. The default build edits already-cooked widgets: no Unreal editor compile
or Android recook is needed.

```powershell
python scripts/analyze.py
python -m unittest discover -s tests -v
python scripts/build.py
```

`build/latest.json` identifies the dated ZIP, hashes and verification results.
`build/insnared_cosmetics_reference_unlock.zip` is a convenience copy of the latest reference-style build.
`build/insnared_cosmetics_equip_fix.zip` is the same latest build, with a distinct filename for updating v0.2.0.
`build/insnared_cosmetics_crash_fix.zip` includes the retained v0.2.2 crash correction.
**`build/insnared_cosmetics_97375166.zip` is the version-specific v0.3.0 package for this update.**
Each dated build includes recovered reference behavior, instruction listings, catalog comparison,
native API verification, tests and a byte-exact unpack/repack check of the final IoStore containers.
The ZIP also includes `cosmetic-ids.json` and `build-info.json`.

To extract and inspect the reference independently: `python scripts/decompile.py`.
To search the current catalog: `python scripts/catalog.py --search helmet`.

## Install and use

Import the built ZIP using Patchbay's local ZIP installation. Remove the original
`UnlockAllCosmetics_All` patch and other overrides of these two kiosk widgets first; do not stack them.
Replace the previous 96906324-targeted cosmetics package; install this only on game 97375166 / 1.0.78384.
Remove the previous v0.1 `insnared cosmetics (owned items only)` patch when switching to this build.
Restart the game and use its normal cosmetics/customization kiosk. The refresh runs the unlock scan;
select and equip cosmetics using the stock interface. See `TESTING.md` for verification steps.

This package does not replace `BP_VRPawn`. That removes the previous build's pawn-asset collision,
but compatibility with other mods still depends on what they change and has not been gameplay-tested.

## Preserved previous implementation and provenance

The previous owned-item audit/equip component and C++ sources remain in `unreal/`.
Use `python scripts/build.py --mode owned-items` or `python scripts/build_owned.py` to build that
separate, old pawn-patch variant; `outfit` and `refreshInventoryOnStart` apply only to it.
It is not bundled in the default reference-style ZIP.

The original supplied unlocker is untouched. Its author/license were not established from the
containers; the recovered sequence is attributed to that supplied reference, not claimed as original.
`pawnpatch.py` retains its provenance from Boosterfrank's Every Ending tools and is reused only as
a cooked-package table reader/writer by the default build. A dated source-backup ZIP in `build/`
preserves this project's files from before the reference-style changes. Nothing is published.

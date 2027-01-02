# Programming and Maintenance Guide

This document describes the current implementation and the decisions a future contributor should understand before changing it. It reflects the source in this repository; if the code changes, update this guide with it.

## Project layout

All runtime GSC code is under `scripts\sp\zom\`.

| File | Responsibility |
| --- | --- |
| `main.gsc` | Entry point, save-mode configuration, round threshold, connection listener, and spawn gating. |
| `listeners\save_listener.gsc` | Per-player save/load lifecycle, periodic and manual saves, temporary power-up guards, downed/death snapshot cleanup, startup cleanup, and game-over cleanup. |
| `save_game.gsc` | Captures player state for memory snapshots and serializes statistics, perks, weapons, and map equipment into the open save file. |
| `load_data_files.gsc` | Reads the active per-player save file and parses its `LP`, `LPe`, `LW`, and optional `LM` rows. |
| `file_reader.gsc` | Shared parsers and older file/cache helper routines. The active per-player loader calls its line parsers. |
| `listeners\listener_statistics.gsc` | Applies loaded score and statistics to the player. |
| `listeners\listener_weapons.gsc` | Rebuilds the player's inventory and ammunition, including special map grenades, mines, and the optional third weapon. |
| `listeners\listener_perks.gsc` | Restores perks in saved acquisition order (unified across Solo and Co-op) and removes perks on down. |

`missingasset.csv` is not part of the save/load lifecycle. `.gitignore` excludes runtime `scriptdata` contents and `games_mp.log`; do not commit player save files or runtime logs.

## Startup and player lifecycle

### Map initialization

`main::init()` starts `waitForZombiesMatch()`. That worker waits for the map's `begin_spawning` flag before initializing the save system. It then:

1. Sets server timeout values and player backward/strafe speed scales.
2. Sets `level.save_load_file = 0`, `level.save_load_telemetry = 1`, `level.savedataRoundThreshold = 0`, and `level.secondsAutosaveThreshold = 5`.
3. Calls `savedataInitializeSession()` once to decide whether this session should load old data.
4. Starts one level-level connection listener and one level-level game-over cleanup listener.

`level.save_load_file` selects the persistence mode: `1` enables the file-backed save/load flow and its cleanup; `0` disables save-file reads, writes, and deletion, using only in-memory snapshots. The checked-in value is currently `0` (memory only). Memory-only mode starts with an empty cache and does not import old disk saves.

`level.save_load_telemetry` controls savedata diagnostic output: `1` enables the gated `LogPrint` telemetry and `0` disables it. It is currently enabled in `main.gsc`. The helper logs capture-time perk checks and weapon classifications, serialized snapshots and parsed loads, each restore request, perk give results, and weapon/equipment inventory and ammo checks. Search `games_mp.log` for `Savedata telemetry:`. The setting is initialized when the map reaches `begin_spawning`; change it in `main.gsc` before starting a match.

`savedataInitializeSession()` clears the tracked save-path array and in-memory snapshot cache, then resets the session flags. It uses `level.round_number` when defined and otherwise treats the round as 1. If the starting round is less than the threshold, it sets `level.savedataSkipLoadThisSession = true`; otherwise loading remains enabled.

**Important current configuration:** the checked-in round threshold is **0**, and the per-player autosave interval is **5 seconds**. The authoritative assignments are in `main.gsc`. Change them there if the intended policy changes; fresh-session load behavior and automatic-save eligibility depend on the round threshold, and file cleanup applies only in file mode.

`level.savedataStartupCleanupComplete` is currently set to `true` immediately during session initialization. There is no asynchronous startup-cleanup worker. The flag remains as a gate used by manual and automatic save paths.

### Player connection and spawn

`main::onPlayerConnect()` waits for each `connected` event. For each player it:

1. Freezes controls and sets client timeout dvars.
2. Calls `savedataInitializePlayer()`.
3. Starts `main::onPlayerSpawned()`.

Player initialization resolves the persistent name from `player.playername`, falling back to the entity GUID only if the name is missing. In file mode, it registers `<name>.txt` in `level.savedataFilePaths` once and performs fresh-session file cleanup when required. It then initializes per-player status flags (including `player.savedataPerkOrder = []`) and starts the player's spawn, manual-save, periodic-save, downed-state, and final-death listeners.

If file mode starts below the threshold, the exact `<playername>.txt` path is checked and removed synchronously during player initialization. This deliberately avoids relying on `fs_listfiles("*.txt")` for the startup case; that API returned zero files in the tested environment even when a player's save existed. Memory-only mode does not inspect or delete disk files.

The spawn listener waits for `spawned_player`, then for `savedataLoadComplete`. `main::onPlayerSpawned()` also waits for load completion, waits two seconds, calls `EnableWeapons()` as a safety net, unfreezes controls, and displays the mod's loaded message.

### Load behavior

`savedataWatchPlayerSpawned()` waits for the player's first `spawned_player` event and calls `savedataLoadPlayer()` after a short 0.1-second delay.

The loader:

1. Resolves the player name and constructs `<name>.txt`.
2. In file mode, if `savedataSkipLoadThisSession` is true, it ends loading as a new game without checking memory or disk.
3. Otherwise, gets the current map from `GetDvar("mapname")` and checks `level.savedataCache[map_name][player_name]`.
4. If a valid cache entry exists, it uses that snapshot. On a cache miss, file mode requires file I/O, reads the `LP` header, checks the saved player name, and parses the file. Memory-only mode never consults the filesystem; if the cache misses, it completes loading without restoring saved data.
5. Rejects incomplete data or snapshots whose stored map differs from the current map.
6. Stores a validated disk snapshot in the in-memory cache, seeds `self.savedataPerkOrder` from the loaded perks so subsequent captures preserve the restored order, applies position and angles only when both were saved, and restores statistics. It restores perks and weapons only when the snapshot contains at least one of them; otherwise the game's normal spawn/default handling is left untouched.
7. During `savedataRestorePerksAndWeapons()`, calls `DisableWeapons()` before perk restoration so the player's hands/viewmodel remain hidden while perks are applied and during the 2-second wait, then calls `EnableWeapons()` immediately before restoring weapons.
8. Restores Moon equipment after the primary and third-weapon restore sequence when the snapshot has an `LM` record.
9. Removes the disk file after successful application when the snapshot came from disk. A cache hit is not removed and marks loading complete.

In file mode, the disk file is consumed after a successful disk load, but the validated in-memory snapshot remains available for reconnects during the current level session unless the session is marked as a new game below the threshold. A player- or map-mismatched save is left untouched and is not applied. A missing, unreadable, or invalid save does not prevent load completion; the spawn gate can then release the player. Older saves without a map field are rejected rather than loaded. The cache is initialized with the save system and is not durable across a server/process restart or a script-level reset. When a new session starts below the threshold, file mode skips all loading for that session; memory-only mode can restore cache entries created later in that same session.

The function name `load_data_files` is historical. The implementation is a generic parser, but Kino, Verrückt, and Moon are the primary maps tested so far. Do not infer full cross-map compatibility from the function name or its current behavior.

## Saving behavior

### Manual save

`savedataWatchPlayerSaveCommand()` registers the player command `save_game` through `NotifyOnPlayerCommand`. It refuses the request until loading is complete and `level.savedataStartupCleanupComplete` is true. It then invokes `savedataSavePlayer(player, true)`, which prints success/failure feedback.

Manual saves are **not gated by the round threshold**. This differs from automatic saves.

### Automatic save

`savedataWatchPeriodicSave()` waits `level.secondsAutosaveThreshold` (currently 5 seconds) per player, then checks:

- The player's load has completed.
- The session startup-cleanup flag is true.
- The player is neither downed nor in the final-death state.
- The player is not holding an active Death Machine power-up (`savedataIsUsingDeathMachine()`).
- `level.round_number` is defined and at least `level.savedataRoundThreshold`.

Only then does it call `savedataSavePlayer(player, false)`. `savedataSavePlayer()` repeats the downed/dead and Death Machine guards so manual saves and saves racing with a state change are rejected too. While downed, no new periodic/manual snapshot is captured until revival or respawn. `savedataWatchPlayerDowned()` uses the `player_downed` and `player_revived` notifications; it also clears the downed flag on the next `spawned_player`.

### Temporary power-up weapons (Death Machine & Call of the Dead Wunderwaffe)

Temporary power-up weapons replace or hide the player's normal firearm inventory while active. To prevent saving temporary weapons or overwriting valid loadouts with empty slots, `listeners\save_listener.gsc` handles two cases without adding extra threads:

- **Death Machine (`savedataIsUsingDeathMachine`):** Checks whether the player holds `minigun_zm` or has `player.zombie_vars["zombie_powerup_minigun_on"]` enabled. While active, both periodic autosaves and manual `save_game` commands are skipped, leaving the last valid snapshot untouched until the power-up expires.
- **Call of the Dead Wunderwaffe (`savedataIsUsingCotdWunderwaffe` -> `savedataSavePlayerPreservingWeapons`):** On `zombie_coast`, defeating George Romero grants a `tesla_gun_zm` power-up with no fixed timer (it lasts until ammo is depleted). Because players can carry it across multiple rounds, `savedataIsUsingDeathMachine()` explicitly excludes this case so saving is not paused. Instead, `savedataSavePlayer()` routes to `savedataSavePlayerPreservingWeapons()`, which captures live statistics, perks, position/angles, and map equipment while preserving `prev_snapshot[2]` (the weapon array from the last valid snapshot) in both memory and disk modes. If no prior snapshot exists yet, the partial save is skipped to avoid writing empty weapon slots.

### Downed and final-death snapshot cleanup

Both downed and final-death cleanup share a unified pipeline in `listeners\save_listener.gsc`: `savedataUpdatePlayerSnapshot(player, mode)` (`"downed"` or `"death"`), backed by `savedataApplySnapshotCleanup(savedata, mode, player)`, `savedataSyncSnapshotStats(savedata, mode, player)`, and `savedataWriteSnapshotToDisk(path, player_name, savedata)`.

- **Statistics synchronization (`savedataSyncSnapshotStats`):** Before applying cleanup, live player statistics are captured so kills, score, and downs from the last seconds before going down or dying are preserved. In `"downed"` mode, the `downs` counter is guaranteed to increment by at least `+1` (handling same-frame engine timing); in `"death"` mode, the higher value between saved and live `downs` is retained to avoid double-counting.
- **Downed (`savedataWatchPlayerDowned` -> `savedataClearPlayerPerksOnDowned`):** Immediately clears `self.savedataPerkOrder`, removes active perks with `UnsetPerk()`, pauses autosaves, and updates the saved snapshot (in memory and on disk in file mode) to clear all 8 perk slots (`none`) and the Mule Kick third weapon (`weapons[15..17]`). The first two primary weapons, equipment, position/angles, and synchronized statistics remain intact so a player who disconnects while downed rejoins without perks or a third weapon.
- **Final death (`savedataWatchPlayerDeath` -> `savedataClearPlayerLoadoutOnDeath`):** Listens for `death` and `bled_out`, marks the player dead, clears `self.savedataPerkOrder`, and clears all 8 perk slots (`none`), all weapon slots/ammo, Moon equipment (`none`), and position/angles (absent). Synchronized statistics and map validation metadata remain available. On load, absent position/angles cause the mod to skip `SetOrigin` and `SetPlayerAngles`; absent perks or weapons cause it to skip those restore helpers so the game's default spawn/loadout behavior is preserved.

In file mode, both cleanup modes validate the existing save by player owner and parse it before rewriting with `savedataWriteSnapshotToDisk()`. Invalid or mismatched files are left untouched and an error is reported. Disabled file I/O or a failed rewrite is logged/reported rather than treated as success. The death flag is cleared when `spawned_player` occurs after death; saving can resume after respawn. A `player_revived` notification does not clear saved data.

Immediately before the first eligible automatic save attempt, the first ready player sets `level.savedataAutosaveActivated` and broadcasts `Autosave activated` to connected players. The message appears once per session; in file mode it requires `scr_allowFileIo`, while memory-only mode does not. The interval is per player and begins when that player's listener starts; it is not a single synchronized level-wide timer, so the first autosave can be delayed by up to one interval after the threshold is reached.

### File handling and failure behavior

In file mode, `savedataSavePlayer()` requires file I/O to be enabled and a valid player entity. It opens `<playername>.txt` in `"write"` mode, writes the `LP`, `LPe`, `LW`, and `LM` rows, and closes the handle. Each failed row write closes the handle and returns failure; a failed open is reported and does not masquerade as success. After a successful write, the script reads and validates the saved rows through the existing loader and updates `level.savedataCache[map_name][player_name]`. If the file write succeeds but the cache refresh fails, the disk save remains valid and a diagnostic is printed.

In memory-only mode, `savedataSavePlayer()` captures stats, position, perks, weapons, ammo, and map directly from the player, then stores the structured snapshot without opening a file. The same manual command and periodic save interval are used in both modes.

The cache stores the parsed snapshot rather than a serialized text blob. Its entry includes the player name, map name, and parsed data. The map and player are both checked on cache lookup. Manual and periodic saves refresh the cache; a disk-loaded snapshot is cached before the file is consumed. Each successful cache write logs the player name and equivalent `LP`, `LPe`, `LW`, and `LM` rows to `games_mp.log` via `savedataMemorySnapshotText()`, which safely serializes absent death-cleared transforms as `none|none`. The cache is deliberately cleared at session initialization and game-over cleanup. It adds no threads and is not a substitute for the disk save: data not yet captured by a successful save can be up to one autosave interval out of date.

The storage API uses paths relative to Plutonium's script-data area. A save is named after the player's resolved name, so changing a player name can make the old file inaccessible under the new name. The GUID fallback is only used when the player name is unavailable.

### Game-over cleanup

`savedataDeleteOnGameOver()` waits for either `end_game` or `intermission`, then clears the in-memory cache. In file mode it also runs file cleanup once, trying registered player paths and `fs_listfiles("*.txt")`. Before deleting an enumerated candidate it:

1. Checks that the file exists.
2. Opens and reads its first row, then closes the handle.
3. Requires a valid `LP` row and requires the filename to match the player name in that row.
4. Calls `fs_remove()` and verifies the file is gone.

This validation is intended to avoid deleting unrelated `.txt` files. The file-list API was unreliable in the tested startup scenario, so registered player paths are important. Cleanup details use `LogPrint` in `games_mp.log`; there is no separate `savedata_startup_cleanup.log`.

## Save-file schema

New files write four pipe-delimited rows. `LP`, `LPe`, and `LW` remain required; `LM` is the map-equipment row and may be absent in older saves. Do not change field counts, markers, or meanings without updating the writer, parser, cleanup validation, and any scripts that consume the data.

### `LP` — player state and statistics

```text
LP|player_name|score_total|score|kills|downs|headshots|revives|character_id|x,y,z|pitch,yaw,roll|map_name
```

The parser reads the first 11 fields as before and the active save loader requires the twelfth `map_name` field to match `GetDvar("mapname")` before applying any saved state. Position and angles are written as integer comma-separated triples and parsed back to vectors. A death-cleared snapshot writes `none|none` in these two fields; the parser returns an empty position array and the loader does not apply a transform. The map name remains required for map validation. The character/entity ID is retained in the row; the active loader currently applies the saved position and angles, not that ID.

### `LPe` — perks

```text
LPe|player_name|perk_1|perk_2|perk_3|perk_4|perk_5|perk_6|perk_7|perk_8
```

The writer stores up to **8** perks (covering all Black Ops 1 Zombies perks, including bonus perks earned via Easter Eggs or map rewards), using `HasPerk` IDs rather than bottle weapon names or HUD shader names. The parser in `file_reader.gsc` continues to accept legacy 4-perk rows (`tokens.size >= 6`) for backward compatibility and pads any missing slots up to 8 with `"none"`.

The tracked perk IDs are `specialty_flakjacket` (PhD Flopper), `specialty_deadshot` (Deadshot Daiquiri), `specialty_longersprint` (Stamin-Up), `specialty_armorvest` (Juggernog), `specialty_fastreload` (Speed Cola), `specialty_rof` (Double Tap), `specialty_quickrevive` (Quick Revive), and `specialty_additionalprimaryweapon` (Mule Kick). Bottle weapon IDs such as `zombie_perk_bottle_deadshot` are consumables and are not saved as perks.

**Acquisition order preservation:** `savedata_capture_perks()` maintains per-player `p.savedataPerkOrder` without adding extra threads. On each capture, it retains previously tracked perks that are still active (so stolen or lost perks are removed while remaining perks keep their order) and appends any newly acquired perks at the end. `p.savedataPerkOrder` is seeded from the loaded snapshot on rejoin and reset on connect, downed, and final death. `listeners\listener_perks.gsc::add_perks()` restores all perks strictly in the saved `LPe` order with identical behavior for both Solo and Co-op.

### `LW` — weapon inventory and ammunition

```text
LW|player_name|primary_1|primary_2|lethal|special_grenade|mine|melee|clip_1|stock_1|clip_2|stock_2|special_grenade_clip|primary_3|clip_3|stock_3
```

The writer stores up to three primary firearms and their normal clip/reserve counts. It does not save or restore ammunition for alternate/attachment weapons. The known M16 launcher pair is handled directionally: `m16_gl_upgraded_zm` is the primary firearm, while `gl_m16_upgraded_zm` does not consume a primary slot. The special-grenade slot accepts `zombie_cymbal_monkey`, `zombie_black_hole_bomb`, `zombie_nesting_dolls`, and `zombie_quantum_bomb`; it stores the selected ID and its clip count in the existing `special_grenade` and `special_grenade_clip` positions. Restoration dynamically resolves the map setup functions `player_give_cymbal_monkey`, `player_give_black_hole_bomb`, `player_give_nesting_dolls`, or `player_give_quantum_bomb` from their corresponding `_zombiemode_weap_*` scripts, calls the function only if it resolves, then reapplies the saved clip. Do not replace these setup functions with plain `GiveWeapon`: they initialize map-specific equipment behavior.

`frag_grenade_zm`, `sticky_grenade_zm`, and `stielhandgranate` (WaW classic maps) are stored as lethal grenades so they do not consume primary weapon slots. `claymore_zm`, `spikemore_zm`, and `mine_bouncing_betty` are stored as mine equipment. `bowie_knife_zm` and `sickle_knife_zm` (Call of the Dead) are stored in the `melee` slot:
- **Melee weapons (`bowie_knife_zm`, `sickle_knife_zm`, fallback `knife_zm`):** During `savedata_give_weapons()`, if the saved melee slot is `"none"` or empty, it falls back to `knife_zm`. Both `GiveWeapon()` and `set_player_melee_weapon()` are called so upgraded melee weapons register properly as the active melee weapon after `TakeAllWeapons()`. Transient melee animation states (`zombie_bowie_flourish`, `zombie_sickle_flourish`, and `zombie_knuckle_crack`) are excluded during capture.
- **Lethal grenades (`frag_grenade_zm`, `sticky_grenade_zm`, `stielhandgranate`):** Restoration removes any different lethal grenade currently registered via `get_player_lethal_grenade()` and calls `set_player_lethal_grenade()` before `GiveWeapon()`. Updating the native lethal registration ensures round-start grenade refills only replenish the saved lethal type (preventing Semtex players from receiving both `sticky_grenade_zm` and `frag_grenade_zm` on round change). When both `frag_grenade_zm` and `sticky_grenade_zm` are present at capture time, sticky takes priority; restoring sticky gives its maximum ammo, removes `frag_grenade_zm`, and starts a bounded 20-second check (every 0.25 seconds) to remove a frag re-added by map initialization while sticky remains held.
- **Mines (`claymore_zm`, `spikemore_zm`, `mine_bouncing_betty`):**
  - Standard claymores use `claymore_setup()`.
  - Spikemore is restored with `GiveWeapon`, action slot 4, and maximum ammo.
  - Bouncing Betties (`mine_bouncing_betty`) dynamically resolve `bouncing_betty_setup` (or `give_betty`) from `maps/_zombiemode_betty` via `getFunction()` so proximity detonation and round-start refills work properly, falling back to `GiveWeapon`, action slot 4, and `GiveMaxAmmo` if unavailable.

The current row has 16 tokens. The parser continues to accept the prior 19-token and 22-token experimental layouts; only normal firearm ammunition is restored from them. **Mule Kick guard:** `savedata_give_third_weapon()` verifies `self HasPerk("specialty_additionalprimaryweapon")` before granting a saved third primary weapon; if the perk is missing, the third weapon is skipped to prevent Black Ops 1's native anti-cheat (Samantha's laugh) from stripping the player's weapons and points. Loading is sequential: weapons/viewmodel are hidden via `DisableWeapons()`, perks are restored first, followed by a two-second delay, `EnableWeapons()` is called, then the melee weapon, the first two firearms, lethal/special grenade and mine equipment, the saved third firearm (if Mule Kick is active), and finally optional Moon equipment. `savedataLoadComplete` remains false until this sequence finishes. Some equipment values are reconstructed with fixed game logic rather than saved as independent state: frag grenades and `stielhandgranate` are restored with two, while sticky grenades, Spikemore, and Bouncing Betties are restored with their maximum ammo.

### `LM` — map-specific optional equipment

```text
LM|player_name|map_name|equipment
```

`LM` stores the optional Moon equipment value `equip_gasmask_zm`, `equip_hacker_zm`, or `none`. The writer emits the row on every map, with `none` outside Moon; an item is captured only on `zombie_moon`. If both items are in the inventory, Hacker takes priority. P.E.S. and Hacker are excluded from `LW` primary weapon classification. The loader accepts saves without an `LM` row for backward compatibility; in that case, Moon equipment restoration is skipped and the map-provided item is left alone. When an `LM` row is present on Moon, `savedataRestoreMoonEquipment()` dynamically resolves `equipment_take` and `equipment_give` from `maps/_zombiemode_equipment` via `getFunction()` so the map's native equipment handlers (oxygen/suit logic and Hacker triggers) are initialized properly, falling back to `TakeWeapon`/`GiveWeapon` and action slot 1 if the native API is unavailable. `none` skips restoration. The `LM` parser validates the equipment ID and map name.

To trace restoration in `games_mp.log`, search for `Savedata telemetry: capture classified`, `Savedata telemetry: capture Moon equipment`, `Savedata telemetry: restore begin`, `Savedata telemetry: weapon status`, `Savedata telemetry: Moon equipment`, and `Savedata telemetry: third weapon result`. Inventory stage lines show whether weapons and equipment are present after restore; special grenade status includes the observed clip count.

## Thread and performance design

The current design uses a small number of event-driven listeners rather than polling every frame:

- **Level scope:** one connection listener and one game-over cleanup listener.
- **Per player:** spawn/load watcher, command watcher, periodic-save watcher, downed-state watcher, final-death watcher, and the spawn-control handler. A successful load can also start a short-lived restoration thread for perks and the third weapon.
- The recurring per-player loops wait on events or sleep for 5 seconds between save checks; they do not scan zombies or player state every frame.
- Player listeners use `endon("disconnect")`; player and level listeners also end on the relevant game-end/intermission signals. The game-over cleanup listener performs its action once and returns.

When adding work, prefer doing it within an existing lifecycle listener instead of starting another permanent thread. Any new loop should have an explicit termination signal, a sensible wait interval, and no per-frame file access.

## Important constraints before changing code

1. **Keep the round threshold consistent.** The current value is 0 in `main.gsc`; the session load decision and autosave eligibility both use it.
2. **Preserve file-handle closure.** Every successful `fs_fopen()` must have a matching `fs_fclose()` on success and all early-return/error paths.
3. **Keep load completion truthful.** The spawn handler waits for `savedataLoadComplete`; every loader exit path must set it, or the player may remain frozen. Always pair `DisableWeapons()` with `EnableWeapons()`.
4. **Do not accidentally load a new-game save.** Fresh-session logic must keep `savedataSkipLoadThisSession` and the synchronous per-player cleanup aligned.
5. **Account for name-based identity.** Save paths are derived from the player name (GUID only as a fallback). A rename means a different filename.
6. **Keep deletion validation.** Game-over enumeration should continue validating the `LP` header and filename before deleting a candidate.
7. **Never grant a third primary weapon without Mule Kick.** `savedata_give_third_weapon()` must keep its `specialty_additionalprimaryweapon` check to avoid triggering the game's anti-cheat.
8. **Register melee and lethal equipment natively.** Always pair `GiveWeapon()` with `set_player_melee_weapon()` for melee weapons and `set_player_lethal_grenade()` for lethal grenades so upgraded melee attacks and round-start grenade refills behave properly.
9. **Do not treat this as a world checkpoint.** Round number, zombie state, map state, and other world entities are not serialized.
10. **Test map-specific restoration.** Weapon availability, perks, coordinates, and game events can differ across maps.
11. **Update documentation with code changes.** In particular, keep the current threshold, save schema, command, file paths, and cleanup behavior accurate.

## Suggested in-game verification

1. Start below the configured threshold with a matching `<playername>.txt` present. Verify that loading is skipped and `LogPrint` reports the exact-file cleanup attempt.
2. Confirm that the player is not released from the spawn freeze until loading is complete and the two-second post-load delay has passed, and that hands/weapons stay hidden during perk restoration and reappear when weapons are restored.
3. At or above the threshold, load a valid file and verify score/statistics, position, perks, weapons, and ammunition. Confirm the file is removed after a successful load.
4. After load completion, invoke `save_game`; in file mode, verify the file contains valid `LP`, `LPe`, `LW`, and `LM` rows and that each handle is closed.
5. Wait across at least one 5-second interval below and above the threshold to verify automatic-save gating.
6. Save on one map, then start another map with loading enabled. Verify that the saved map is reported as a mismatch, no player state is applied, and the mismatched file is not removed by the loader.
7. End a match through both normal end-game and intermission paths. Verify that the cleanup logs its work and removes only validated player save files.
8. Load a valid disk save, confirm the file is consumed, then reconnect during the same session and verify the snapshot is restored from memory.
9. Save again and confirm both manual and periodic saves refresh the memory snapshot, including the optional `LM` value.
10. Restart the server or map and verify memory-only mode has no old snapshot, while file mode can fall back to a valid disk save.
11. Repeat on each target map before describing it as tested.
12. On Moon, save once with the P.E.S. and once with the Hacker; verify the `LM` value, that only the saved item is restored via `equipment_give`, and that it functions normally in-game (oxygen/hacking).
13. On WaW maps (e.g., Verrückt), verify `stielhandgranate` is classified as `lethal` (not `primary`), Mule Kick holds 3 primary weapons without overflow, and restored `mine_bouncing_betty` mines detonate when triggered by zombies.
14. On maps with each supported special grenade, verify its ID and clip are written in `LW`, then verify the matching map `player_give_*` function restores it and its saved clip.
15. On a map with Semtex, verify sticky wins capture when normal frags are also in the inventory, that delayed map initialization does not leave both grenade types equipped, and that advancing to the next round refills only `sticky_grenade_zm` (not `frag_grenade_zm`).
16. Wait for an autosave with perks and Mule Kick (3 weapons), then go down and disconnect. Verify that on rejoin, perks and the 3rd weapon are cleared, the first 2 weapons and equipment restore without triggering anti-cheat, and the `downs` counter incremented by 1.
17. Die fully and verify perks/weapons and position/angles are cleared from the current-map cache and, in file mode, from the owned save file. Confirm statistics (including `downs`, without double-counting) still load, the game chooses the respawn position, and default perks/weapons are not disturbed by empty restore calls.
18. Acquire more than 4 perks (e.g., 5–8 perks via map rewards or Easter Eggs) in a specific purchase order, waiting for a save between purchases. Disconnect and rejoin (in both Solo and Co-op) and verify all 8 `LPe` slots are preserved and restored in the exact same HUD order.
18. Pick up a Death Machine power-up and verify that both periodic and manual (`save_game`) saves are skipped until it expires, leaving the previous weapon snapshot intact.
19. On Call of the Dead (`zombie_coast`), pick up George Romero's Wunderwaffe power-up after an initial snapshot exists. Verify that periodic and manual saves continue updating score, stats, perks, and position while preserving the previous weapons (`LW`), and that reconnecting restores the prior weapons rather than `tesla_gun_zm`.
20. On Call of the Dead (`zombie_coast`), buy the Sickle (`sickle_knife_zm`), wait for a save, disconnect, and rejoin. Verify `sickle_knife_zm` is stored in the `melee` slot, `zombie_sickle_flourish` is excluded, and melee attacks use the Sickle after restoration.

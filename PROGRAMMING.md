# Programming and Maintenance Guide

This document describes the current implementation and the decisions a future contributor should understand before changing it. It reflects the source in this repository; if the code changes, update this guide with it.

## Project layout

All runtime GSC code is under `scripts\sp\zom\`.

| File | Responsibility |
| --- | --- |
| `main.gsc` | Entry point, shared dvar setup, round threshold, connection listener, spawn gating, initial score fallback. |
| `listeners\save_listener.gsc` | Per-player save/load lifecycle, periodic and manual saves, startup cleanup, game-over cleanup. |
| `save_game.gsc` | Serializes player statistics, perks, and weapons into the open save file. |
| `load_data_files.gsc` | Reads the active per-player save file and parses its `LP`, `LPe`, and `LW` rows. |
| `file_reader.gsc` | Shared parsers and older file/cache helper routines. The active per-player loader calls its line parsers. |
| `listeners\listener_statistics.gsc` | Applies loaded score and statistics to the player. |
| `listeners\listener _weapons.gsc` | Rebuilds the player's inventory and ammunition, including the optional third weapon. |
| `listeners\listener_perks.gsc` | Restores perks and handles solo Quick Revive behavior. |

`missingasset.csv` is not part of the save/load lifecycle. `.gitignore` excludes runtime `scriptdata` contents and `games_mp.log`; do not commit player save files or runtime logs.

## Startup and player lifecycle

### Map initialization

`main::init()` starts `waitForZombiesMatch()`. That worker waits for the map's `begin_spawning` flag before initializing the save system. It then:

1. Sets server timeout values and player backward/strafe speed scales.
2. Sets `level.savedataRoundThreshold = 2` and `level.secondsAutosaveThreshold = 10`.
3. Calls `savedataInitializeSession()` once to decide whether this session should load old data.
4. Starts one level-level connection listener and one level-level game-over cleanup listener.

`savedataInitializeSession()` clears the tracked save-path array and resets the session flags. It uses `level.round_number` when defined and otherwise treats the round as 1. If the starting round is less than the threshold, it sets `level.savedataSkipLoadThisSession = true`; otherwise loading remains enabled.

**Important current configuration:** the checked-in threshold is **2**, not 10. The authoritative assignment is in `main.gsc`. Change it there if the intended policy changes; both fresh-game cleanup and automatic-save eligibility depend on it.

`level.savedataStartupCleanupComplete` is currently set to `true` immediately during session initialization. There is no asynchronous startup-cleanup worker. The flag remains as a gate used by manual and automatic save paths.

### Player connection and spawn

`main::onPlayerConnect()` waits for each `connected` event. For each player it:

1. Freezes controls and sets client timeout dvars.
2. Calls `savedataInitializePlayer()`.
3. Starts `main::onPlayerSpawned()`.

Player initialization resolves the persistent name from `player.playername`, falling back to the entity GUID only if the name is missing. It registers `<name>.txt` in `level.savedataFilePaths` once, initializes per-player status flags, then starts the player's spawn, manual-save, and periodic-save listeners.

If the session started below the threshold, the exact `<playername>.txt` path is checked and removed synchronously during player initialization. This deliberately avoids relying on `fs_listfiles("*.txt")` for the startup case; that API returned zero files in the tested environment even when a player's save existed.

The spawn listener waits for `spawned_player`, then for `savedataLoadComplete`. `main::onPlayerSpawned()` also waits for load completion, waits two seconds, then unfreezes controls. If no save was loaded, it assigns 11,000 score once. This initial score is not assigned over a loaded save.

### Load behavior

`savedataWatchPlayerSpawned()` waits for the player's first `spawned_player` event and calls `savedataLoadPlayer()` after a short 0.1-second delay.

The loader:

1. Resolves the same player name and constructs `<name>.txt`.
2. If `savedataSkipLoadThisSession` is true, marks loading complete, reports “New game,” and does not read a save.
3. Requires `scr_allowFileIo == 1` and `fs_testfile(path)` to continue.
4. Gets the current map from `GetDvar("mapname")`.
5. Calls `load_data_files::load_data_files()` and rejects incomplete data or saves whose stored map differs from the current map.
6. Applies position and angles, statistics, weapons, and perks only after the map matches.
7. Removes the file after successful application and marks loading complete.

The save is therefore **single-use on successful load**. A player must save again to create another checkpoint. A map-mismatched save is left untouched and is not applied. A missing, unreadable, or invalid save does not prevent load completion; the spawn gate can then release the player. Older saves without a map field are rejected rather than loaded.

The function name `load_data_files` is historical. The implementation is a generic parser, but Kino is the only map tested. Do not infer cross-map compatibility from the function name or its current behavior.

## Saving behavior

### Manual save

`savedataWatchPlayerSaveCommand()` registers the player command `save_game` through `NotifyOnPlayerCommand`. It refuses the request until loading is complete and `level.savedataStartupCleanupComplete` is true. It then invokes `savedataSavePlayer(player, true)`, which prints success/failure feedback.

Manual saves are **not gated by the round threshold**. This differs from automatic saves.

### Automatic save

`savedataWatchPeriodicSave()` waits 10 seconds per player, then checks:

- The player's load has completed.
- The session startup-cleanup flag is true.
- `level.round_number` is defined and at least `level.savedataRoundThreshold`.

Only then does it call `savedataSavePlayer(player, false)`. Immediately before the first eligible automatic save attempt, the first ready player sets `level.savedataAutosaveActivated` and broadcasts `Autosave activated` to connected players. The message appears once per session and only when `scr_allowFileIo` is enabled. The interval is per player and begins when that player's listener starts; it is not a single synchronized level-wide timer, so the first autosave can be delayed by up to one interval after the threshold is reached.

### File handling and failure behavior

`savedataSavePlayer()` requires file I/O to be enabled and a valid player entity. It opens `<playername>.txt` in `"write"` mode, writes all three rows, and closes the handle. Each failed row write closes the handle and returns failure; a failed open is reported and does not masquerade as success.

The storage API uses paths relative to Plutonium's script-data area. A save is named after the player's resolved name, so changing a player name can make the old file inaccessible under the new name. The GUID fallback is only used when the player name is unavailable.

### Game-over cleanup

`savedataDeleteOnGameOver()` waits for either `end_game` or `intermission`, then runs cleanup once. Cleanup tries registered player paths and `fs_listfiles("*.txt")`. Before deleting an enumerated candidate it:

1. Checks that the file exists.
2. Opens and reads its first row, then closes the handle.
3. Requires a valid `LP` row and requires the filename to match the player name in that row.
4. Calls `fs_remove()` and verifies the file is gone.

This validation is intended to avoid deleting unrelated `.txt` files. The file-list API was unreliable in the tested startup scenario, so registered player paths are important. Cleanup details use `LogPrint` in `games_mp.log`; there is no separate `savedata_startup_cleanup.log`.

## Save-file schema

Each file contains three pipe-delimited rows. Do not change their order, field count, markers, or meanings without updating the writer, parser, cleanup validation, and any scripts that consume the data.

### `LP` — player state and statistics

```text
LP|player_name|score_total|score|kills|downs|headshots|revives|character_id|x,y,z|pitch,yaw,roll|map_name
```

The parser reads the first 11 fields as before and the active save loader requires the twelfth `map_name` field to match `GetDvar("mapname")` before applying any saved state. Position and angles are written as integer comma-separated triples and parsed back to vectors. The character/entity ID is retained in the row; the active loader currently applies the saved position and angles, not that ID.

### `LPe` — perks

```text
LPe|player_name|perk_1|perk_2|perk_3|perk_4
```

The parser requires at least 6 tokens. The writer checks a fixed perk list (`specialty_armorvest`, `specialty_fastreload`, `specialty_rof`, `specialty_quickrevive`, `specialty_additionalprimaryweapon`) and stores at most four. If all five are present, the fixed ordering determines which four are saved.

### `LW` — weapon inventory and ammunition

```text
LW|player_name|primary_1|primary_2|lethal|tactical|claymore|melee|clip_1|stock_1|clip_2|stock_2|monkey_clip|primary_3|clip_3|stock_3
```

The parser requires at least 16 tokens (the marker, name, and 14 values). The writer can store up to three firearm slots plus the listed equipment. The third weapon is restored only when the player has `specialty_additionalprimaryweapon` after perk restoration. Some equipment values are reconstructed with fixed game logic rather than saved as independent state; for example, lethal grenade ammunition is set to two when restored.

## Thread and performance design

The current design uses a small number of event-driven listeners rather than polling every frame:

- **Level scope:** one connection listener and one game-over cleanup listener.
- **Per player:** spawn/load watcher, command watcher, periodic-save watcher, and the spawn-control handler. A successful load can also start a short-lived restoration thread for perks and the third weapon.
- The recurring per-player loops wait on events or sleep for 10 seconds between save checks; they do not scan zombies or player state every frame.
- Player listeners use `endon("disconnect")`; player and level listeners also end on the relevant game-end/intermission signals. The game-over cleanup listener performs its action once and returns.

When adding work, prefer doing it within an existing lifecycle listener instead of starting another permanent thread. Any new loop should have an explicit termination signal, a sensible wait interval, and no per-frame file access.

## Important constraints before changing code

1. **Keep the round threshold consistent.** The current value is 2 in `main.gsc`; the session load decision and autosave eligibility both use it.
2. **Preserve file-handle closure.** Every successful `fs_fopen()` must have a matching `fs_fclose()` on success and all early-return/error paths.
3. **Keep load completion truthful.** The spawn handler waits for `savedataLoadComplete`; every loader exit path must set it, or the player may remain frozen.
4. **Do not accidentally load a new-game save.** Fresh-session logic must keep `savedataSkipLoadThisSession` and the synchronous per-player cleanup aligned.
5. **Account for name-based identity.** Save paths are derived from the player name (GUID only as a fallback). A rename means a different filename.
6. **Keep deletion validation.** Game-over enumeration should continue validating the `LP` header and filename before deleting a candidate.
7. **Do not treat this as a world checkpoint.** Round number, zombie state, map state, and other world entities are not serialized.
8. **Test map-specific restoration.** Weapon availability, perks, coordinates, and game events can differ from Kino.
9. **Update documentation with code changes.** In particular, keep the current threshold, save schema, command, file paths, and cleanup behavior accurate.

## Suggested in-game verification

1. Start below the configured threshold with a matching `<playername>.txt` present. Verify that loading is skipped and `LogPrint` reports the exact-file cleanup attempt.
2. Confirm that the player is not released from the spawn freeze until loading is complete and the two-second post-load delay has passed.
3. At or above the threshold, load a valid file and verify score/statistics, position, perks, weapons, and ammunition. Confirm the file is removed after a successful load.
4. After load completion, invoke `save_game`; verify the file contains valid `LP`, `LPe`, and `LW` rows and that each handle is closed.
5. Wait across at least one 10-second interval below and above the threshold to verify automatic-save gating.
6. Save on one map, then start another map with loading enabled. Verify that the saved map is reported as a mismatch, no player state is applied, and the mismatched file is not removed by the loader.
7. End a match through both normal end-game and intermission paths. Verify that the cleanup logs its work and removes only validated player save files.
8. Repeat on each target map before describing it as tested.


# Programming and Maintenance Guide

This document describes the current implementation and the decisions a future contributor should understand before changing it. It reflects the source in this repository; if the code changes, update this guide with it.

## Project layout

All runtime GSC code is under `scripts\sp\zom\`.

| File | Responsibility |
| --- | --- |
| `main.gsc` | Entry point, save-mode configuration, round threshold, connection listener, and spawn gating. |
| `listeners\save_listener.gsc` | Per-player save/load lifecycle, periodic and manual saves, startup cleanup, game-over cleanup. |
| `save_game.gsc` | Captures player state for memory snapshots and serializes statistics, perks, and weapons into the open save file. |
| `load_data_files.gsc` | Reads the active per-player save file and parses its `LP`, `LPe`, and `LW` rows. |
| `file_reader.gsc` | Shared parsers and older file/cache helper routines. The active per-player loader calls its line parsers. |
| `listeners\listener_statistics.gsc` | Applies loaded score and statistics to the player. |
| `listeners\listener_weapons.gsc` | Rebuilds the player's inventory and ammunition, including the optional third weapon. |
| `listeners\listener_perks.gsc` | Restores perks and handles solo Quick Revive behavior. |

`missingasset.csv` is not part of the save/load lifecycle. `.gitignore` excludes runtime `scriptdata` contents and `games_mp.log`; do not commit player save files or runtime logs.

## Startup and player lifecycle

### Map initialization

`main::init()` starts `waitForZombiesMatch()`. That worker waits for the map's `begin_spawning` flag before initializing the save system. It then:

1. Sets server timeout values and player backward/strafe speed scales.
2. Sets `level.save_load_file = 1`, `level.savedataRoundThreshold = 0`, and `level.secondsAutosaveThreshold = 10`.
3. Calls `savedataInitializeSession()` once to decide whether this session should load old data.
4. Starts one level-level connection listener and one level-level game-over cleanup listener.

`level.save_load_file` selects the persistence mode: `1` enables the existing file-backed save/load flow and its cleanup; `0` disables all save-file reads, writes, and deletion, using only in-memory snapshots. Keep the default at `1` to preserve current file behavior. Memory-only mode starts with an empty cache and does not import old disk saves.

`level.save_load_telemetry` controls savedata diagnostic output: `1` enables the gated `LogPrint` telemetry and `0` disables it. It is currently enabled in `main.gsc`. The helper logs capture-time perk checks and weapon classifications, serialized snapshots and parsed loads, each restore request, perk give results, and weapon/equipment inventory and ammo checks. Search `games_mp.log` for `Savedata telemetry:`. The setting is initialized when the map reaches `begin_spawning`; change it in `main.gsc` before starting a match.

`savedataInitializeSession()` clears the tracked save-path array and in-memory snapshot cache, then resets the session flags. It uses `level.round_number` when defined and otherwise treats the round as 1. If the starting round is less than the threshold, it sets `level.savedataSkipLoadThisSession = true`; otherwise loading remains enabled.

**Important current configuration:** the checked-in threshold is **0**, not 10. The authoritative assignment is in `main.gsc`. Change it there if the intended policy changes; fresh-session load behavior and automatic-save eligibility depend on it, and file cleanup applies only in file mode.

`level.savedataStartupCleanupComplete` is currently set to `true` immediately during session initialization. There is no asynchronous startup-cleanup worker. The flag remains as a gate used by manual and automatic save paths.

### Player connection and spawn

`main::onPlayerConnect()` waits for each `connected` event. For each player it:

1. Freezes controls and sets client timeout dvars.
2. Calls `savedataInitializePlayer()`.
3. Starts `main::onPlayerSpawned()`.

Player initialization resolves the persistent name from `player.playername`, falling back to the entity GUID only if the name is missing. In file mode, it registers `<name>.txt` in `level.savedataFilePaths` once and performs fresh-session file cleanup when required. It then initializes per-player status flags and starts the player's spawn, manual-save, and periodic-save listeners.

If file mode starts below the threshold, the exact `<playername>.txt` path is checked and removed synchronously during player initialization. This deliberately avoids relying on `fs_listfiles("*.txt")` for the startup case; that API returned zero files in the tested environment even when a player's save existed. Memory-only mode does not inspect or delete disk files.

The spawn listener waits for `spawned_player`, then for `savedataLoadComplete`. `main::onPlayerSpawned()` also waits for load completion, waits two seconds, then unfreezes controls and displays the mod's loaded message.

### Load behavior

`savedataWatchPlayerSpawned()` waits for the player's first `spawned_player` event and calls `savedataLoadPlayer()` after a short 0.1-second delay.

The loader:

1. Resolves the player name and constructs `<name>.txt`.
2. In file mode, if `savedataSkipLoadThisSession` is true, it ends loading as a new game without checking memory or disk.
3. Otherwise, gets the current map from `GetDvar("mapname")` and checks `level.savedataCache[map_name][player_name]`.
4. If a valid cache entry exists, it uses that snapshot. On a cache miss, file mode requires file I/O, reads the `LP` header, checks the saved player name, and parses the file. Memory-only mode never consults the filesystem; if the cache misses, it completes loading without restoring saved data.
5. Rejects incomplete data or snapshots whose stored map differs from the current map.
6. Stores a validated disk snapshot in the in-memory cache, then applies position and angles, statistics, weapons, and perks.
7. Removes the disk file after successful application when the snapshot came from disk. A cache hit is not removed and marks loading complete.

In file mode, the disk file is consumed after a successful disk load, but the validated in-memory snapshot remains available for reconnects during the current level session unless the session is marked as a new game below the threshold. A player- or map-mismatched save is left untouched and is not applied. A missing, unreadable, or invalid save does not prevent load completion; the spawn gate can then release the player. Older saves without a map field are rejected rather than loaded. The cache is initialized with the save system and is not durable across a server/process restart or a script-level reset. When a new session starts below the threshold, file mode skips all loading for that session; memory-only mode can restore cache entries created later in that same session.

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

Only then does it call `savedataSavePlayer(player, false)`. Immediately before the first eligible automatic save attempt, the first ready player sets `level.savedataAutosaveActivated` and broadcasts `Autosave activated` to connected players. The message appears once per session; in file mode it requires `scr_allowFileIo`, while memory-only mode does not. The interval is per player and begins when that player's listener starts; it is not a single synchronized level-wide timer, so the first autosave can be delayed by up to one interval after the threshold is reached.

### File handling and failure behavior

In file mode, `savedataSavePlayer()` requires file I/O to be enabled and a valid player entity. It opens `<playername>.txt` in `"write"` mode, writes all three rows, and closes the handle. Each failed row write closes the handle and returns failure; a failed open is reported and does not masquerade as success. After a successful write, the script reads and validates the saved rows through the existing loader and updates `level.savedataCache[map_name][player_name]`. If the file write succeeds but the cache refresh fails, the disk save remains valid and a diagnostic is printed.

In memory-only mode, `savedataSavePlayer()` captures stats, position, perks, weapons, ammo, and map directly from the player, then stores the structured snapshot without opening a file. The same manual command and periodic save interval are used in both modes.

The cache stores the parsed snapshot rather than a serialized text blob. Its entry includes the player name, map name, and parsed data. The map and player are both checked on cache lookup. Manual and periodic saves refresh the cache; a disk-loaded snapshot is cached before the file is consumed. Each successful cache write logs the player name and the equivalent `LP`, `LPe`, and `LW` rows to `games_mp.log`. The cache is deliberately cleared at session initialization and game-over cleanup. It adds no threads and is not a substitute for the disk save: data not yet captured by a successful save can be up to one autosave interval out of date.

The storage API uses paths relative to Plutonium's script-data area. A save is named after the player's resolved name, so changing a player name can make the old file inaccessible under the new name. The GUID fallback is only used when the player name is unavailable.

### Game-over cleanup

`savedataDeleteOnGameOver()` waits for either `end_game` or `intermission`, then clears the in-memory cache. In file mode it also runs file cleanup once, trying registered player paths and `fs_listfiles("*.txt")`. Before deleting an enumerated candidate it:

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

The parser requires at least 6 tokens. The writer checks a fixed perk list, including the DLC's `specialty_flakjacket` (PhD Flopper), `specialty_bulletaccuracy` (Deadshot Daiquiri), and `specialty_longersprint` (Stamin-Up), and stores at most four.
These three map perks are prioritized before the standard T5 perks.

### `LW` — weapon inventory and ammunition

```text
LW|player_name|primary_1|primary_2|lethal|tactical|claymore|melee|clip_1|stock_1|clip_2|stock_2|monkey_clip|primary_3|clip_3|stock_3
```

The writer stores up to three primary firearms and their normal clip/reserve counts. It does not save or restore ammunition for alternate/attachment weapons. The known M16 launcher pair is handled directionally: `m16_gl_upgraded_zm` is the primary firearm, while `gl_m16_upgraded_zm` does not consume a primary slot. `spikemore_zm` is stored as mine equipment, and `sticky_grenade_zm` as a lethal grenade, so neither consumes a primary slot. Spikemore is restored with its default maximum ammo. Transient melee states (`zombie_bowie_flourish` and `zombie_knuckle_crack`) are also excluded.

The current row has 16 tokens. The parser continues to accept the prior 19-token and 22-token experimental layouts; only normal firearm ammunition is restored from them. A saved third weapon is restored from inventory data even if `specialty_additionalprimaryweapon` was not restored. Loading is sequential: perks are restored first, followed by a two-second delay, then the first two firearms and the saved third firearm. `savedataLoadComplete` remains false until this sequence finishes. Some equipment values are reconstructed with fixed game logic rather than saved as independent state: frag grenades are restored with two, while sticky grenades and Spikemore are restored with their maximum ammo.

To trace restoration in `games_mp.log`, search for `Savedata LW parsed`, `Savedata capture excluded attached weapon`, `Savedata restore begin`, and `Savedata third weapon result`. The inventory stage lines show whether the third firearm remains after the next capture; the third-weapon result reports presence and observed clip/reserve ammo.

## Thread and performance design

The current design uses a small number of event-driven listeners rather than polling every frame:

- **Level scope:** one connection listener and one game-over cleanup listener.
- **Per player:** spawn/load watcher, command watcher, periodic-save watcher, and the spawn-control handler. A successful load can also start a short-lived restoration thread for perks and the third weapon.
- The recurring per-player loops wait on events or sleep for 10 seconds between save checks; they do not scan zombies or player state every frame.
- Player listeners use `endon("disconnect")`; player and level listeners also end on the relevant game-end/intermission signals. The game-over cleanup listener performs its action once and returns.

When adding work, prefer doing it within an existing lifecycle listener instead of starting another permanent thread. Any new loop should have an explicit termination signal, a sensible wait interval, and no per-frame file access.

## Important constraints before changing code

1. **Keep the round threshold consistent.** The current value is 0 in `main.gsc`; the session load decision and autosave eligibility both use it.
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
8. Load a valid disk save, confirm the file is consumed, then reconnect during the same session and verify the snapshot is restored from memory.
9. Save again and confirm both manual and periodic saves refresh the memory snapshot.
10. Restart the server or map and verify memory-only mode has no old snapshot, while file mode can fall back to a valid disk save.
11. Repeat on each target map before describing it as tested.


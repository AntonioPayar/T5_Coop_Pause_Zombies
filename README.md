# T5 Co-op Pause Zombies

A Plutonium T5 Zombies mod for cooperative play. The current scripts provide per-player save/load support for player progress and coordinate player spawning while saved data is being restored. The project is intended for Zombies maps; it has been tested on Kino der Toten (`zombie_theater`). Other maps have not been fully verified.

## What it saves

Each player's snapshot can contain:

- Current and lifetime score, kills, downs, headshots, and revives.
- Player position and view angles.
- Perks, up to four.
- Weapons and selected ammunition counts, including the optional third weapon.

The snapshot is stored as `<playername>.txt` through Plutonium's script file system. This is a **player-state snapshot**, not a full world save: it does not save the round number, zombies, map state, or other players' world state.

The mod is designed to keep background work bounded: it does not poll every frame or run per-zombie save logic. Player save monitors wait between checks and end when the player disconnects or the game ends. This keeps overhead low for long cooperative sessions, but it is not a performance benchmark or a guarantee of acceptance by any competitive leaderboard. Check the rules of the event or leaderboard before using save/load.

The current GSC files do not register a custom pause key or implement a separate pause handler. Use the pause functionality available in your T5/Plutonium setup.

## Installation

There are two ways to load the scripts. Choose one method.

### Option 1: Mod folder

1. Close T5 and stop any running server.
2. Copy the complete `T5_Coop_Pause_Zombies` folder into:

   ```text
   %LOCALAPPDATA%\Plutonium\storage\t5\mods\T5_Coop_Pause_Zombies
   ```

   Keep the existing `scripts\sp\zom\...` directory structure intact.
3. Enable the mod using your existing T5/server configuration.
4. For file-backed saves (`level.save_load_file = 1` in `main.gsc`), enable script file I/O:

   ```text
   set scr_allowFileIo 1
   ```

   Put the setting in the server configuration if it must persist across restarts. Memory-only mode (`level.save_load_file = 0`) does not use this dvar.
5. Start a T5 Zombies map. Kino der Toten is commonly launched as `zombie_theater`.

### Option 2: Single GSC in the raw scripts folder

The `level.save_load_file` selector described below is part of the multi-file source installation (Option 1). The standalone release is a separate build and must be updated separately to support memory-only mode.

1. Close T5 and stop any running server.
2. Download `T5_Rejoin_Sync.gsc` from the project's GitHub Release. You only
   need that file; there is no need to download the repository or run Python.
3. Copy the downloaded file to:

   ```text
   %LOCALAPPDATA%\Plutonium\storage\t5\raw\scripts\sp
   ```

4. If save/load is needed, enable script file I/O:

   ```text
   set scr_allowFileIo 1
   ```

5. Start a private match ( ZOMBIES->ONLINE->PRIVATE MATCH ) on the map of your choice
https://github.com/user-attachments/assets/3a0e9ebe-8703-4a85-b692-8f8e8a84ee5c

6. When starting the game, a message should appear in the top-left corner stating "Mod Coop Pause Zombies loaded."


> [!WARNING]
> SHA-256 checksum for `T5_Rejoin_Sync.gsc`, version **1.0.1**:
> `aff79155a1974e5b37a931ac712c0918a10a70a8a6b098e4d9315ff1e646f476  T5_Rejoin_Sync.gsc`
>
> Verify the downloaded file's checksum before installing it. Update this value
> when publishing a release with a different GSC.

## Using saves

- **Save mode:** `main.gsc` sets `level.save_load_file = 1` by default. Set it to `0` to disable file reads, writes, and cleanup, and use only the host's in-memory snapshots. In memory-only mode, data is available only for the current running game/script session and is lost on restart.
- **Manual save:** use the player command `save_game` after the player has spawned and loading has finished.
- **Automatic save:** the mod checks every 10 seconds per player. Automatic saves are allowed once the current round reaches `level.savedataRoundThreshold`.
- **Current threshold:** `main.gsc` currently sets this to round **0**. Change that assignment if a different threshold is intended.
- When a session starts below the threshold, the mod treats it as a new game and skips loading old disk saves. In file mode, it also removes the connecting player's old `<playername>.txt` file. Memory-only snapshots created later in that running session can still be used for reconnects.
- Each save records the map and player name. A save is applied only for the same player on the same map; mismatched saves are left unapplied.
- A disk save loaded in file mode is removed after it is applied, while a validated in-memory copy remains available for reconnects during the current session.
- On `end_game` or `intermission`, the mod attempts to remove tracked player saves and any matching save files it can enumerate.

## Example: Leaving and Rejoining a Match

This example shows the player state saved when Player 2 leaves a cooperative match and restored when they rejoin.

### State when leaving

**Perks**

`specialty_armorvest`, `specialty_fastreload`, `specialty_quickrevive`, `specialty_additionalprimaryweapon`

**Weapons and equipment**

| Item | Saved ammunition fields |
| --- | --- |
| `mp40_upgraded_zm` | 43 : 0 |
| `pm63_upgraded_zm` | 25 : 45 |
| `ak74u_zm` | 20 : 142 |
| `zombie_cymbal_monkey` | 1 |
| `claymore_zm` | 2 |
| `bowie_knife_zm` | None |


**Statistics**

| Statistic | Value |
| --- | ---: |
| Total points | 13,960 |
| Current points | 10,510 |
| Kills | 84 |
| Downs | 0 |
| Headshots | 12 |
| Revives | 4 |

| Player state | Saved value |
| --- | --- |
| Position | `-1303, -249, 2` |
| View angles | `0, 176, 0` |



https://github.com/user-attachments/assets/a4e589c5-8f6d-4345-adb5-217a0faf79fb


Player 2 then leaves the session.

### Rejoining the match

When Player 2 rejoins, they wait for the remaining zombie in the round to be killed. The saved weapons, perks, statistics, position, and view angles are then restored.

**Rejoining player's view**



https://github.com/user-attachments/assets/012b7485-3353-4e17-a326-dd9a85dc7ca2


**Host's view**



https://github.com/user-attachments/assets/b0b3612e-7f26-4039-aba7-6ae96fddcf85


### Resultado Final

### Before
<img width="1123" height="158" alt="Before_Weapons" src="https://github.com/user-attachments/assets/26b515e1-b211-45ed-984a-a56f7b39f74d" />

### After
<img width="1039" height="172" alt="After_Weapons" src="https://github.com/user-attachments/assets/baed93b6-b3f2-490b-950d-c8ccf24bd7d9" />

### Before
<img width="932" height="128" alt="Before_stats" src="https://github.com/user-attachments/assets/02978a58-e3cc-4d5a-806f-69c50e3ec114" />

### After
<img width="1025" height="123" alt="After_stats" src="https://github.com/user-attachments/assets/ab0ef687-73e3-4a35-b6f2-e078da3ca903" />


## Map and gameplay notes

Kino is the only map confirmed by testing. Map-specific weapon names, perk behavior, spawn coordinates, and game events can differ elsewhere, so test another map before relying on save/load in a long run.

Because loading restores a player's position, inventory, perks, and statistics, it can alter normal run conditions. It does not reconstruct the full round or world. Use it only where the host and the applicable competitive rules allow it.


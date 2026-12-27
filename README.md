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

1. Close T5 and stop any running server.
2. Copy the complete `T5_Coop_Pause_Zombies` folder into:

   ```text
   %LOCALAPPDATA%\Plutonium\storage\t5\mods\T5_Coop_Pause_Zombies
   ```

   Keep the existing `scripts\sp\zom\...` directory structure intact.
3. Enable the mod using the T5 mod selector or your server's existing mod configuration. For a server configuration that sets the mod explicitly, use:

   ```text
   set fs_game "mods/T5_Coop_Pause_Zombies"
   ```

4. Enable script file I/O. The scripts skip save/load operations unless this dvar is enabled:

   ```text
   set scr_allowFileIo 1
   ```

   Put the setting in the server configuration if it must persist across restarts.
5. Start a T5 Zombies map. Kino der Toten is commonly launched as `zombie_theater`.

## Using saves

- **Manual save:** use the player command `save_game` after the player has spawned and loading has finished.
- **Automatic save:** the mod checks every 10 seconds per player. Automatic saves are allowed once the current round reaches `level.savedataRoundThreshold`.
- **Current threshold:** `main.gsc` currently sets this to round **2**. Change that assignment if a different threshold is intended.
- When a session starts below the threshold, the mod treats it as a new game: it skips loading and removes the connecting player's old `<playername>.txt` file.
- A successfully loaded save is removed after it is applied. Save again during the session if you want to create a new checkpoint.
- On `end_game` or `intermission`, the mod attempts to remove tracked player saves and any matching save files it can enumerate.

File cleanup diagnostics are sent to `games_mp.log` through `LogPrint`; the mod does not create a separate startup-cleanup report.

## Map and gameplay notes

Kino is the only map confirmed by testing. Map-specific weapon names, perk behavior, spawn coordinates, and game events can differ elsewhere, so test another map before relying on save/load in a long run.

Because loading restores a player's position, inventory, perks, and statistics, it can alter normal run conditions. It does not reconstruct the full round or world. Use it only where the host and the applicable competitive rules allow it.


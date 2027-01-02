<div align="center">

<img src="images/icon_rejoin_sync.png" alt="T5_Rejoin_Sync Logo" width="320" />

# T5 Co-op Pause Zombies (`T5_Rejoin_Sync`)

**Cooperative State Persistence & Rejoin Synchronization for Plutonium T5 (Call of Duty: Black Ops) Zombies**

![Version](https://img.shields.io/badge/version-1.0.7-blue?style=flat-square)
![Platform](https://img.shields.io/badge/platform-Plutonium%20T5-orange?style=flat-square)
![Status](https://img.shields.io/badge/status-DEMO-yellow?style=flat-square)
![Language](https://img.shields.io/badge/language-GSC-lightgrey?style=flat-square)

</div>

---

> [!WARNING]
> **Official SHA-256 Checksum — `T5_Rejoin_Sync.gsc` (`v1.0.7`)**
> ```text
> bf8cc3ab1baec5b3ccc0ca4fb29a02b496761a2429a1f1b59bf2e9bdcf0ac09c
> ```
> Verify this exact hash before use to ensure script integrity and competitive compliance.

## Overview
In *Call of Duty: Black Ops* (T5) Zombies, private matches allow players to leave and rejoin sessions. However, the original game architecture resets reconnecting players to a default state—wiping their weapons, perks, points, and match statistics.

**T5_Rejoin_Sync** addresses this structural limitation by implementing **per-player state snapshots** and spawn synchronization for cooperative play. It is built to:
- Serve as a quality-of-life facilitator for cooperative **Zombie Records** attempts.
- Recover player progress after client-side disconnects or network drops (non-host).
- Eliminate the need to restart a high-round session or re-acquire all weapons and perks every time a teammate leaves and rejoins.

> [!CAUTION]
> **DEMO Phase & Leaderboard Compliance**
> This mod is currently in a **DEMO** state. Always check the specific rules of your event or competitive leaderboard before using save/load features. Bounded background monitoring keeps overhead low, but this is not a performance benchmark or a guarantee of leaderboard acceptance.

> [!NOTE]
> **Pause Key Behavior**
> The current GSC scripts **do not register a custom pause key** or implement a separate pause handler. Use the native pause functionality provided by your T5/Plutonium setup.

---

## How It Works & What It Saves

The mod captures a **player-state snapshot** for every connected player at regular intervals, storing it in memory (and optionally for debug persisting it to disk). Player save monitors wait between checks and terminate cleanly when a player disconnects or the match ends.

### Snapshot Data
| Category | Saved Fields |
| :--- | :--- |
| **Statistics** | Current score, lifetime (total) score, kills, downs, headshots, and revives |
| **Transform** | World position (`origin`) and camera orientation (`view angles`) |
| **Perks** | Up to **8** active perks (preserving acquisition order, including bonus/Easter Egg perks) |
| **Loadout** | Primary/secondary weapons, optional **3rd weapon** (Mule Kick), equipment, and ammo counts |
| **Metadata** | Player name and active map identifier (prevents cross-map or cross-player restores) |

### In-Memory Snapshot Structure

The live cache is `level.savedataCache`. It is an associative array indexed first by map name and then by player name; the cache entry stores the identifiers and the snapshot array:

```text
level.savedataCache[map_name][player_name] = [
    player_name,
    map_name,
    snapshot
];
```

The `snapshot` is an array, not a serialized string:

| Index | Value |
| :---: | :--- |
| `snapshot[0]` | Statistics array: `[total_score, score, kills, downs, headshots, revives]` |
| `snapshot[1]` | Up to eight perk names (stored in acquisition order) |
| `snapshot[2]` | Internal weapon/loadout array, described below |
| `snapshot[3]` | Optional position and orientation: `[origin, angles]`, each a three-number vector; empty when transform restoration is intentionally skipped |
| `snapshot[4]` | Map name; checked when the snapshot is read |
| `snapshot[5]` | Player entity number captured for metadata |

The internal loadout array uses these indices:

| Index | Meaning |
| :---: | :--- |
| `0`, `1` | First and second primary weapons |
| `2`–`5` | Lethal grenade (including `sticky_grenade_zm`), tactical equipment, mine (including `spikemore_zm`), and melee weapon |
| `6`, `7` | First weapon's clip and reserve ammo |
| `10`, `11` | Second weapon's clip and reserve ammo |
| `14` | Cymbal monkey ammo |
| `15`–`17` | Third weapon, clip ammo, and reserve ammo |
| `8`–`9`, `12`–`13`, `18`–`19` | Unused legacy slots; attached-weapon ammo is not saved |
| `20` | Internal legacy marker; not written to the `LW` row |

The `LP`, `LPe`, and `LW` lines printed in `games_mp.log` (and used by file saves) are a readable serialization of the snapshot fields; they are not the in-memory cache value. The current row formats are:

```text
LP|player|total_score|score|kills|downs|headshots|revives|entity_number|x,y,z|pitch,yaw,roll|map_name
LPe|player|perk_1|perk_2|perk_3|perk_4|perk_5|perk_6|perk_7|perk_8
LW|player|primary_1|primary_2|lethal|tactical|claymore|melee|clip_1|stock_1|clip_2|stock_2|monkey_clip|primary_3|clip_3|stock_3
```

After a full death, file-mode `LP` coordinate fields are written as `none|none`. The map name remains only as snapshot-validation metadata; it is not applied as player state.

> [!TIP]
> **Autosave Interval**
> The current configuration sets `level.secondsAutosaveThreshold` to **5 seconds**.

### Situations Where Data Is Not Saved

- **Player is downed:** all active perks are removed, and automatic/manual saves are skipped so a temporary downed state cannot replace the last valid snapshot. Saving resumes after `player_revived`.
- **Player dies fully (`death` or `bled_out`):** perks, weapons/ammo, Moon equipment, position, and angles are cleared from the saved state. Statistics remain loadable. On respawn, the game chooses the spawn position and default loadout because restoration skips absent transform, perk, and weapon data. The map name remains only to validate that the snapshot belongs to the current map; in file mode the owned save is validated and rewritten instead of being deleted.
- **Player is still loading or session startup is not ready:** saving waits for `savedataLoadComplete` and the startup gate.
- **Automatic-save round threshold is not reached:** periodic saves wait until `level.round_number` meets `level.savedataRoundThreshold`; manual saves are not round-gated.
- **File I/O is disabled in file mode:** disk saves cannot be written and death cleanup cannot rewrite the saved loadout; the failure is reported.

---

The mod is designed to keep background work bounded haciendo smapshots como los anteriores de todos los jugadores presentes en la partida cada 5 segundos.

Player save monitors wait between checks and end when the player disconnects or the game ends. This keeps overhead low for long cooperative sessions, but it is not a performance benchmark or a guarantee of acceptance by any competitive leaderboard. 

(añdir banner .md informado de esto)
Check the rules of the event or leaderboard before using save/load y usalo sabiendo que esta en fase DEMO.
(añdir banner .md informado de esto)

(añdir banner .md informado de esto)
The current GSC files do not register a custom pause key or implement a separate pause handler. Use the pause functionality available in your T5/Plutonium setup.
(añdir banner .md informado de esto)

---

## Installation

Choose **one** of the two installation methods below.

### Option 1: Single GSC in `raw/scripts/sp` *(Recommended)*

Ideal for players who just want to drop in the release build and play.

1. Close T5 and stop any running server.
2. Download `T5_Rejoin_Sync.gsc` from the repository's **Releases** page. *(No repository clone or Python required.)*
3. Copy the file into:
   ```text
   %LOCALAPPDATA%\Plutonium\storage\t5\raw\scripts\sp
   ```
4. If file-backed save/load is required, enable script file I/O in your console or config:
   ```text
   set scr_allowFileIo 1
   ```
5. Launch a private match (`ZOMBIES -> ONLINE -> PRIVATE MATCH`) on your chosen map:

6. Confirm the installation by checking the top-left corner on match start for:
   ```text
   Mod Coop Pause Zombies loaded.
   ```

<details>
<summary><b>Option 2: Mod Folder (For Testing & Development)</b></summary>

1. Close T5 and stop any running server.
2. Copy the complete `T5_Coop_Pause_Zombies` folder into:
   ```text
   %LOCALAPPDATA%\Plutonium\storage\t5\mods\T5_Coop_Pause_Zombies
   ```
   Keep the existing `scripts\sp\zom\...` directory structure intact.
3. Enable the mod using your T5/server configuration.
4. For file-backed saves (`level.save_load_file = 1` in `main.gsc`), enable script file I/O:
   ```text
   set scr_allowFileIo 1
   ```
   Add this to your server configuration if it must persist across restarts. Memory-only mode (`level.save_load_file = 0`) does not require this dvar.
5. Launch a T5 Zombies map (e.g., Kino der Toten as `zombie_theater`).

</details>

---

## Configuration & Usage

| Setting / Command | Default | Description |
| :--- | :--- | :--- |
| `level.save_load_file` | `1` | **`1`**: File-backed + in-memory saves. **`0`**: Memory-only mode (lost on restart/script reload). *Note: Applies to multi-file source builds; standalone releases must be updated separately.* |
| `level.savedataRoundThreshold` | `0` | Minimum round required before automatic saves trigger. Sessions starting below this threshold are treated as new games. |
| `save_game` | Command | Manually triggers a state snapshot after the player has spawned and loading has completed. |

### Save Lifecycle Rules
- **Validation:** Each save records both the **map** and **player name**. Mismatched saves are ignored and left unapplied.
- **New Game Cleanup:** When a session starts below `level.savedataRoundThreshold`, old disk saves (`<playername>.txt`) are skipped and removed in file mode.
- **Post-Restore Cleanup:** Once a disk save is loaded and applied, the file is deleted while a validated in-memory copy remains available for subsequent reconnects during the same session.
- **Match End:** On `end_game` or `intermission`, the mod attempts to clear all tracked in-memory snapshots and any enumerable save files.

---
## Example: Leaving and Rejoining a Match

The following walkthrough demonstrates **Player 2** leaving a cooperative match and rejoining with their state fully restored.

### 1. State Before Leaving

| Perks |
| :--- |
| `specialty_armorvest`, `specialty_fastreload`, `specialty_quickrevive`, `specialty_additionalprimaryweapon` |

| Weapon / Equipment | Saved Ammunition Fields |
| :--- | :--- |
| `mp40_upgraded_zm` | `43 : 0` |
| `pm63_upgraded_zm` | `25 : 45` |
| `ak74u_zm` | `20 : 142` |
| `zombie_cymbal_monkey` | `1` |
| `claymore_zm` | `2` |
| `bowie_knife_zm` | `None` |

| Statistic | Value | Player State | Saved Value |
| :--- | ---: | :--- | :--- |
| Total points | `13,960` | Position | `-1303, -249, 2` |
| Current points | `10,510` | View angles | `0, 176, 0` |
| Kills | `84` | | |
| Downs | `0` | | |
| Headshots | `12` | | |
| Revives | `4` | | |

https://github.com/user-attachments/assets/a4e589c5-8f6d-4345-adb5-217a0faf79fb


*Player 2 disconnects from the session.*

### 2. Rejoining the Match

Upon rejoining, Player 2 waits for the remaining zombie in the round to be eliminated. Once respawned, their weapons, perks, statistics, position, and view angles are automatically restored.

| Rejoining Player's View | Host's View |
| :---: | :---: |
| https://github.com/user-attachments/assets/012b7485-3353-4e17-a326-dd9a85dc7ca2 | https://github.com/user-attachments/assets/b0b3612e-7f26-4039-aba7-6ae96fddcf85 |


### 3. Before vs. After Comparison

#### Weapons
| Before Leaving | After Rejoining |
| :---: | :---: |
| <img width="1123" height="158" alt="Before_Weapons" src="https://github.com/user-attachments/assets/26b515e1-b211-45ed-984a-a56f7b39f74d" /> | <img width="1039" height="172" alt="After_Weapons" src="https://github.com/user-attachments/assets/baed93b6-b3f2-490b-950d-c8ccf24bd7d9" /> |

#### Statistics
| Before Leaving | After Rejoining |
| :---: | :---: |
| <img width="932" height="128" alt="Before_stats" src="https://github.com/user-attachments/assets/02978a58-e3cc-4d5a-806f-69c50e3ec114" /> | <img width="1025" height="123" alt="After_stats" src="https://github.com/user-attachments/assets/ab0ef687-73e3-4a35-b6f2-e078da3ca903" /> |

---

## Current Status & Roadmap

- **Testing Scope:** Extensively tested on **Kino der Toten** (`zombie_theater`), **Verrückt** (`zombie_cod5_asylum`), and **Moon** (`zombie_moon`) with 2 players disconnecting and rejoining across **Rounds 1–20**.
- **Verified Functionality:**
  - **Anti-Cheat-Safe Downed & Death Rejoins:** Verified all disconnect/rejoin scenarios while downed or fully dead without triggering native anti-cheat penalties:
    - **Disconnecting while downed:** All perks and the 3rd weapon (Mule Kick) are immediately cleared from the saved snapshot—mirroring a normal down—and the `downs` count is updated. This accounts for disconnects caused by genuine connection drops rather than exploit attempts, allowing the player to keep their first two primary weapons, equipment, and points while still incurring the natural penalty of waiting until the next round to respawn.
    - **Disconnecting after full death:** Perks, weapons, ammunition, map equipment, and saved position/angles are wiped from the snapshot while retaining match statistics. Upon rejoining, the game handles the respawn normally with the default spawn location and starting loadout.
  - **Up to 8 Perks & Order Preservation:** Full support for storing and restoring up to **8 perks** (including bonus/Easter Egg perks) in the exact order they were acquired, with identical behavior in Solo and Co-op.
  - **Third Weapon (Mule Kick) Control:** Proper classification and restoration of the 3rd primary weapon, strictly gated by `specialty_additionalprimaryweapon` ownership.
  - **Mines & Deployable Equipment:** Verified full functionality (including detonation/triggering) for **Claymores** (`claymore_zm`) and **Bouncing Betties** (`mine_bouncing_betty`) after rejoining.
  - **Special Map Grenades:** Tested and verified restoration and ammo sync for `zombie_black_hole_bomb`, `zombie_quantum_bomb`, and `zombie_nesting_dolls`.
  - **Player Statistics Sync:** Verified accurate persistence and restoration of score, kills, headshots, revives, and **downs** (including live sync when downed or dead before disconnecting).
- **Known Limitations:**
> [!CAUTION]
> Easter Egg progression steps and key items are **not** saved. Leaving a match while holding quest items may prevent completion of the Easter Egg.

### TODO
- [ ] Persist and restore each player's assigned **character model** on rejoin.
- [ ] Add save/restore support for **alt-fire / underbarrel special ammo** (e.g., M16 grenade launcher, AUG shotgun).
- [x] Check that `equip_gasmask_zm` and `equip_hacker_zm` work properly on **Moon** after native `equipment_give` restoration.
- [x] Check that `zombie_black_hole_bomb`, `zombie_quantum_bomb`, and `zombie_nesting_dolls` work correctly when loaded on Ascension or Moon.
---

## Contributing & Feedback

This project is **open source**. Bug reports, feedback, and feature suggestions are welcome—feel free to open a ticket in the [Issues](../../issues) section of this repository.
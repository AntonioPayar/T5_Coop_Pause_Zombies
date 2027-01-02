#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

savedataInitializePlayer(player)
{
    player.savedataPlayerName = player.playername;
    if (!IsDefined(player.savedataPlayerName) || player.savedataPlayerName == "")
        player.savedataPlayerName = "" + player GetGuid();

    if (level.save_load_file != 0)
    {
        path = player.savedataPlayerName + ".txt";
        if (level.savedataSkipLoadThisSession)
            savedataDeletePlayerFileOnStartup(player.savedataPlayerName);

        path_registered = false;
        for (i = 0; i < level.savedataFilePaths.size; i++)
        {
            if (level.savedataFilePaths[i] == path)
            {
                path_registered = true;
                break;
            }
        }
        if (!path_registered)
            level.savedataFilePaths[level.savedataFilePaths.size] = path;
    }

    player.savedataLoadComplete = false;
    player.savedataHasSavegame = false;
    player.savedataApplied = false;
    player.savedataIsDowned = false;
    player.savedataIsDead = false;
    player.savedataPerkOrder = [];

    player thread savedataWatchPlayerSpawned();
    player thread savedataWatchPlayerSaveCommand();
    player thread savedataWatchPeriodicSave();
    player thread savedataWatchPlayerDowned();
    player thread savedataWatchPlayerDeath();
}

savedataInitializeSession()
{
    level.savedataFilePaths = [];
    level.savedataCache = [];
    level.savedataStartupCleanupComplete = true;
    level.savedataSkipLoadThisSession = false;
    level.savedataAutosaveActivated = false;

    round_number = 1;
    if (IsDefined(level.round_number))
        round_number = level.round_number;

    if (round_number >= level.savedataRoundThreshold)
        return;

    level.savedataSkipLoadThisSession = true;
}

savedataDeleteOnGameOver()
{
    level waittill_any("end_game", "intermission");
    level.savedataCache = [];
    if (level.save_load_file != 0)
        savedataDeleteAllPlayerSaveFiles("after game over");
}

savedataDeletePlayerFileOnStartup(player_name)
{
    if (IsDefined(level.save_load_file) && level.save_load_file == 0)
        return;

    path = player_name + ".txt";
    map_name = GetDvar("mapname");
    if (IsDefined(map_name) && map_name != "")
        savedataClearMemorySnapshot(map_name, player_name);

    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        savedataCleanupLog("scr_allowFileIo is disabled; cleanup skipped.");
        return;
    }

    if (!fs_testfile(path))
    {
        savedataCleanupLog("player save does not exist: " + path);
        return;
    }

    savedataCleanupLog("found player save: " + path);
    savedataCleanupLog("calling fs_remove: " + path);
    fs_remove(path);
    if (fs_testfile(path))
    {
        savedataCleanupLog("fs_remove returned but file still exists: " + path);
    }
    else
    {
        savedataCleanupLog("removed and verified: " + path);
    }
}

savedataDeleteAllPlayerSaveFiles(reason)
{
    if (IsDefined(level.save_load_file) && level.save_load_file == 0)
        return;

    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        savedataCleanupLog("scr_allowFileIo is disabled; cleanup skipped.");
        return;
    }

    removed_count = 0;
    for (i = 0; i < level.savedataFilePaths.size; i++)
    {
        if (savedataRemoveFileIfOwned(level.savedataFilePaths[i], reason))
            removed_count++;
    }

    files = fs_listfiles("*.txt");
    if (IsDefined(files))
    {
        savedataCleanupLog("fs_listfiles found " + files.size + " .txt file(s).");
        for (i = 0; i < files.size; i++)
        {
            if (savedataRemoveFileIfOwned(files[i], reason))
                removed_count++;
        }
    }
    else
    {
        savedataCleanupLog("fs_listfiles returned undefined.");
    }

    savedataCleanupLog("cleanup removed " + removed_count + " file(s).");
}

savedataCleanupLog(message)
{
    scripts\sp\zom\save_game::savedata_telemetry("cleanup: " + message);
}

savedataRemoveFileIfOwned(path, reason)
{
    if (!fs_testfile(path))
    {
        savedataCleanupLog("file not found: " + path);
        return false;
    }

    savedataCleanupLog("found candidate: " + path);

    file = fs_fopen(path, "read");
    if (file == 0)
    {
        savedataCleanupLog("could not open candidate: " + path);
        return false;
    }

    first_line = fs_readline(file);
    fs_fclose(file);
    if (!IsDefined(first_line))
    {
        savedataCleanupLog("closed candidate with no readable first line: " + path);
        return false;
    }

    line_data = StrTok(first_line, "|");
    if (!IsDefined(line_data) || line_data.size < 11 || line_data[0] != "LP")
    {
        savedataCleanupLog("skipped; first line is not a valid LP record: " + path);
        return false;
    }

    if (path != line_data[1] + ".txt")
    {
        savedataCleanupLog("skipped; filename does not match LP player name: " + path);
        return false;
    }

    savedataCleanupLog("calling fs_remove: " + path + " (" + reason + ")");
    fs_remove(path);
    if (fs_testfile(path))
    {
        savedataCleanupLog("fs_remove returned but file still exists: " + path);
        return false;
    }

    savedataCleanupLog("removed and verified: " + path);
    return true;
}

savedataWatchPlayerSpawned()
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");
    self waittill("spawned_player");

    wait 0.1;
    savedataLoadPlayer();
}

savedataLoadPlayer()
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");

    player_name = self.savedataPlayerName;
    if (!IsDefined(player_name) || player_name == "")
        player_name = self.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + self GetGuid();

    path = player_name + ".txt";
    if (IsDefined(level.savedataSkipLoadThisSession) && level.savedataSkipLoadThisSession
        && level.save_load_file != 0)
    {
        self.savedataHasSavegame = false;
        self.savedataLoadComplete = true;
        self iPrintLn("^3New game");
        return;
    }

    current_map_name = GetDvar("mapname");
    if (!IsDefined(current_map_name) || current_map_name == "")
    {
        self.savedataLoadComplete = true;
        Print("Savedata: could not determine the current map; player data was not loaded.");
        return;
    }

    savedata_from_memory = false;
    savedata = savedataGetMemorySnapshot(current_map_name, player_name);
    if (IsDefined(savedata) && savedata.size >= 5)
        savedata_from_memory = true;

    if (!IsDefined(savedata) || savedata.size < 5)
    {
        if (level.save_load_file == 0)
        {
            self.savedataLoadComplete = true;
            if (IsDefined(level.savedataSkipLoadThisSession)
                && level.savedataSkipLoadThisSession)
            {
                self.savedataHasSavegame = false;
                self iPrintLn("^3New game");
            }
            else
                self iPrintLn("^3" + player_name + "^1 has no in-memory save");
            return;
        }

        if (GetDvarInt("scr_allowFileIo") != 1)
        {
            self.savedataLoadComplete = true;
            Print("Savedata: file I/O is disabled and no in-memory player data was found.");
            return;
        }

        if (!fs_testfile(path))
        {
            self.savedataLoadComplete = true;
            self iPrintLn("^3" + player_name + "^1 dont have savegame");
            return;
        }

        saved_player_name = savedataReadPlayerName(path);
        if (!IsDefined(saved_player_name) || saved_player_name == "")
        {
            self.savedataLoadComplete = true;
            Print("Savedata: could not read a valid player name from " + path + ".");
            return;
        }

        if (saved_player_name != player_name)
        {
            self.savedataLoadComplete = true;
            self iPrintLn("^1Savegame belongs to another player; it was not loaded.");
            Print("Savedata: player mismatch in " + path + " (saved: " + saved_player_name
                + ", current: " + player_name + "); file was not loaded or removed.");
            return;
        }

        savedata = scripts\sp\zom\load_data_files::load_data_files(player_name, path);
        if (!IsDefined(savedata) || savedata.size < 5)
        {
            self.savedataLoadComplete = true;
            Print("Savedata: incomplete, invalid, or missing map data in " + path + ".");
            return;
        }

        if (savedata[4] != current_map_name)
        {
            self.savedataLoadComplete = true;
            self iPrintLn("^1Savegame belongs to another map; it was not loaded.");
            Print("Savedata: map mismatch in " + path + " (saved: " + savedata[4]
                + ", current: " + current_map_name + "); file was not loaded or removed.");
            return;
        }

        savedataStoreMemorySnapshot(current_map_name, player_name, savedata);
    }

    self.savedataStats = savedata[0];
    self.savedataPerks = savedata[1];
    self.savedataPerkOrder = [];

    for (i = 0; i < self.savedataPerks.size; i++)
    {
        if (self.savedataPerks[i] != "none" && self.savedataPerks[i] != "")
            self.savedataPerkOrder[self.savedataPerkOrder.size] = self.savedataPerks[i];
    }

    self.savedataWeapons = savedata[2];
    self.savedataPosition = savedata[3];
    self.savedataHasSavegame = true;
    map_equipment = "";
    if (savedata.size > 6)
        map_equipment = savedata[6];

    self.savedataApplied = true;
    if (savedataHasValidPosition(self.savedataPosition))
    {
        self SetOrigin(self.savedataPosition[0]);
        self SetPlayerAngles(self.savedataPosition[1]);
        scripts\sp\zom\save_game::savedata_telemetry(
            "position restored player=" + player_name
        );
    }
    else
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "position restore skipped player=" + player_name
            + " reason=no_saved_position_or_angles"
        );
    }
    self scripts\sp\zom\listeners\listener_statistics::apply_stats(self.savedataStats);
    self savedataRestorePerksAndWeapons(
        self.savedataPerks, self.savedataWeapons, map_equipment
    );

    if (!savedata_from_memory)
    {
        fs_remove(path);
        if (fs_testfile(path))
            Print("Savedata: could not remove loaded file " + path + ".");
        else
            Print("Savedata: removed loaded file " + path + ".");
    }

    self.savedataLoadComplete = true;
}

savedataReadPlayerName(path)
{
    file = fs_fopen(path, "read");
    if (file == 0)
        return "";

    first_line = fs_readline(file);
    fs_fclose(file);
    if (!IsDefined(first_line))
        return "";

    player_data = StrTok(first_line, "|");
    if (!IsDefined(player_data) || player_data.size < 2 || player_data[0] != "LP")
        return "";

    return player_data[1];
}

savedataGetMemorySnapshot(map_name, player_name)
{
    if (!IsDefined(level.savedataCache))
        return [];

    map_cache = level.savedataCache[map_name];
    if (!IsDefined(map_cache))
        return [];

    cache_entry = map_cache[player_name];
    if (!IsDefined(cache_entry) || cache_entry.size < 3)
        return [];

    if (cache_entry[0] != player_name || cache_entry[1] != map_name)
        return [];

    savedata = cache_entry[2];
    if (!IsDefined(savedata) || savedata.size < 5 || savedata[4] != map_name)
        return [];

    return savedata;
}

savedataStoreMemorySnapshot(map_name, player_name, savedata)
{
    if (!IsDefined(map_name) || map_name == ""
        || !IsDefined(player_name) || player_name == ""
        || !IsDefined(savedata) || savedata.size < 5
        || savedata[4] != map_name)
    {
        Print("Savedata: refusing to cache invalid in-memory player data.");
        return false;
    }

    if (!IsDefined(level.savedataCache))
        level.savedataCache = [];

    map_cache = level.savedataCache[map_name];
    if (!IsDefined(map_cache))
        map_cache = [];

    cache_entry = [];
    cache_entry[0] = player_name;
    cache_entry[1] = map_name;
    cache_entry[2] = savedata;
    map_cache[player_name] = cache_entry;
    level.savedataCache[map_name] = map_cache;

    // -------------------------------------------------------------
    // LOGPRINT MEMORY SNAPSHOT
    // -------------------------------------------------------------
    scripts\sp\zom\save_game::savedata_telemetry(
        "snapshot player=" + player_name + "\n"
        + savedataMemorySnapshotText(player_name, savedata)
    );
    return true;
}

// ==============================================================================
// SNAPSHOT SERIALIZATION (TELEMETRY / LOGGING)
// ==============================================================================
savedataMemorySnapshotText(player_name, savedata)
{
    stats    = savedata[0];
    perks    = savedata[1];
    weapons  = savedata[2];
    position = savedata[3];

    // --------------------------------------------------------------------------
    // 1. Transform Serialization (Origin & View Angles)
    // --------------------------------------------------------------------------
    position_text = "none";
    angles_text   = "none";

    if (savedataHasValidPosition(position))
    {
        origin = position[0];
        angles = position[1];
        position_text = "" + int(origin[0]) + "," + int(origin[1]) + "," + int(origin[2]);
        angles_text   = "" + int(angles[0]) + "," + int(angles[1]) + "," + int(angles[2]);
    }

    // --------------------------------------------------------------------------
    // 2. Player Statistics Row (LP)
    // --------------------------------------------------------------------------
    character_id = "unknown";
    if (savedata.size > 5)
        character_id = savedata[5];

    stats_line = "LP|" + player_name + "|" + stats[0] + "|" + stats[1]
        + "|" + stats[2] + "|" + stats[3] + "|" + stats[4] + "|" + stats[5]
        + "|" + character_id + "|" + position_text + "|" + angles_text + "|" + savedata[4];

    // --------------------------------------------------------------------------
    // 3. Perks Row (LPe)
    // --------------------------------------------------------------------------
    perks_line = "LPe|" + player_name;
    for (i = 0; i < perks.size; i++)
        perks_line = perks_line + "|" + perks[i];

    // --------------------------------------------------------------------------
    // 4. Weapons & Ammunition Row (LW)
    // --------------------------------------------------------------------------
    weapons_line = "LW|" + player_name;
    for (i = 0; i < 6; i++)
        weapons_line = weapons_line + "|" + weapons[i];
    weapons_line = weapons_line + "|" + weapons[6] + "|" + weapons[7]
        + "|" + weapons[10] + "|" + weapons[11]
        + "|" + weapons[14]
        + "|" + weapons[15] + "|" + weapons[16] + "|" + weapons[17];

    // --------------------------------------------------------------------------
    // 5. Map-Specific Equipment Row (LM)
    // --------------------------------------------------------------------------
    map_equipment = "none";
    if (savedata.size > 6 && savedata[6] != "")
        map_equipment = savedata[6];
    map_equipment_line = "LM|" + player_name + "|" + savedata[4]
        + "|" + map_equipment;

    return stats_line + "\n" + perks_line + "\n" + weapons_line
        + "\n" + map_equipment_line;
}

savedataClearMemorySnapshot(map_name, player_name)
{
    if (!IsDefined(level.savedataCache))
        return;

    map_cache = level.savedataCache[map_name];
    if (!IsDefined(map_cache))
        return;

    map_cache[player_name] = [];
    level.savedataCache[map_name] = map_cache;
}

savedataClearPlayerLoadoutOnDeath(player)
{
    return savedataUpdatePlayerSnapshot(player, "death");
}

savedataClearPlayerPerksOnDowned(player)
{
    return savedataUpdatePlayerSnapshot(player, "downed");
}

savedataUpdatePlayerSnapshot(player, mode)
{
    if (!IsDefined(player))
        return false;

    player_name = player.savedataPlayerName;
    if (!IsDefined(player_name) || player_name == "")
        player_name = player.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + player GetGuid();

    label = "downed perks";
    if (mode == "death")
        label = "death loadout";

    map_name = GetDvar("mapname");
    memory_snapshot = [];
    if (IsDefined(map_name) && map_name != "")
        memory_snapshot = savedataGetMemorySnapshot(map_name, player_name);

    scripts\sp\zom\save_game::savedata_telemetry(
        label + " cleanup started player=" + player_name
    );

    if (IsDefined(memory_snapshot) && memory_snapshot.size >= 5)
    {
        memory_snapshot = savedataApplySnapshotCleanup(memory_snapshot, mode, player);
        if (!savedataStoreMemorySnapshot(map_name, player_name, memory_snapshot))
            return false;
        scripts\sp\zom\save_game::savedata_telemetry(
            label + " cleared in memory; stats retained player=" + player_name
        );
    }

    if (IsDefined(level.save_load_file) && level.save_load_file == 0)
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            label + " cleanup complete; stats retained player=" + player_name
        );
        return true;
    }

    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        Print("Savedata: " + label + " could not be cleared from disk for "
            + player_name + ".");
        scripts\sp\zom\save_game::savedata_telemetry(
            label + " cleanup failed player=" + player_name
            + " reason=file_io_disabled"
        );
        return false;
    }

    path = player_name + ".txt";
    if (!fs_testfile(path))
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            label + " cleanup no disk file; stats retained player=" + player_name
        );
        return true;
    }

    saved_player_name = savedataReadPlayerName(path);
    if (!IsDefined(saved_player_name) || saved_player_name != player_name)
    {
        Print("Savedata: refusing to modify a save with an invalid owner for "
            + player_name + ".");
        scripts\sp\zom\save_game::savedata_telemetry(
            label + " cleanup failed player=" + player_name
            + " reason=owner_mismatch"
        );
        return false;
    }

    disk_snapshot = scripts\sp\zom\load_data_files::load_data_files(
        player_name, path
    );
    if (!IsDefined(disk_snapshot) || disk_snapshot.size < 5
        || disk_snapshot[4] == "")
    {
        Print("Savedata: could not validate the save for " + player_name
            + "; file was left unchanged.");
        scripts\sp\zom\save_game::savedata_telemetry(
            label + " cleanup failed player=" + player_name
            + " reason=invalid_save_file"
        );
        return false;
    }

    disk_snapshot = savedataApplySnapshotCleanup(disk_snapshot, mode, player);
    if (!savedataWriteSnapshotToDisk(path, player_name, disk_snapshot))
        return false;

    if (IsDefined(map_name) && map_name != ""
        && disk_snapshot[4] == map_name)
    {
        if (!savedataStoreMemorySnapshot(map_name, player_name, disk_snapshot))
            return false;
    }

    scripts\sp\zom\save_game::savedata_telemetry(
        label + " cleared on disk; stats retained player=" + player_name
    );
    return true;
}

// ==============================================================================
// SNAPSHOT STATISTICS SYNCHRONIZATION (DOWNED & DEATH)
// ==============================================================================
savedataSyncSnapshotStats(savedata, mode, player)
{
    if (!IsDefined(player) || !IsDefined(savedata) || savedata.size < 1)
        return savedata;

    saved_stats = savedata[0];
    live_row    = scripts\sp\zom\save_game::savedata_capture_stats(player);

    updated_stats = [];
    for (i = 0; i < 6; i++)
        updated_stats[i] = live_row[i];

    // --------------------------------------------------------------------------
    // Preserve & Guarantee Downs Increment Without Double-Counting
    // --------------------------------------------------------------------------
    saved_downs = 0;
    if (IsDefined(saved_stats) && saved_stats.size > 3)
        saved_downs = int(saved_stats[3]);

    live_downs = int(updated_stats[3]);

    if (mode == "downed")
    {
        if (live_downs > saved_downs)
            updated_stats[3] = live_downs;
        else
            updated_stats[3] = saved_downs + 1;
    }
    else if (saved_downs > live_downs)
    {
        updated_stats[3] = saved_downs;
    }

    savedata[0] = updated_stats;
    return savedata;
}

// ==============================================================================
// SNAPSHOT CLEANUP (DOWNED & DEATH STATES)
// ==============================================================================
savedataApplySnapshotCleanup(savedata, mode, player)
{
    // --------------------------------------------------------------------------
    // 0. Synchronize Live Statistics (Including Downs Count)
    // --------------------------------------------------------------------------
    savedata = savedataSyncSnapshotStats(savedata, mode, player);

    // --------------------------------------------------------------------------
    // 1. Clear All Perks (Always Lost on Downed or Death)
    // --------------------------------------------------------------------------
    perks = [];
    for (i = 0; i < 8; i++)
        perks[i] = "none";
    savedata[1] = perks;

    // --------------------------------------------------------------------------
    // 2. Clear Third Weapon on Downed (Mule Kick Lost)
    // --------------------------------------------------------------------------
    if (mode == "downed")
    {
        weapons = savedata[2];
        if (IsDefined(weapons) && weapons.size > 17)
        {
            weapons[15] = "none";
            weapons[16] = "0";
            weapons[17] = "0";
            savedata[2] = weapons;
        }
    }

    // --------------------------------------------------------------------------
    // 3. Clear Full Loadout, Transform & Map Equipment on Final Death
    // --------------------------------------------------------------------------
    if (mode == "death")
    {
        weapons = [];
        for (i = 0; i < 21; i++)
            weapons[i] = "none";
        weapons[6]  = "0";
        weapons[7]  = "0";
        weapons[8]  = "0";
        weapons[9]  = "0";
        weapons[10] = "0";
        weapons[11] = "0";
        weapons[12] = "0";
        weapons[13] = "0";
        weapons[14] = "0";
        weapons[16] = "0";
        weapons[17] = "0";
        weapons[18] = "0";
        weapons[19] = "0";
        weapons[20] = "0";

        savedata[2] = weapons;
        savedata[3] = [];
        if (savedata.size > 6)
            savedata[6] = "none";
    }

    return savedata;
}

savedataWriteSnapshotToDisk(path, player_name, savedata)
{
    if (!IsDefined(savedata) || savedata.size < 5)
        return false;

    stats = savedata[0];
    perks = savedata[1];
    weapons = savedata[2];

    position_text = "none";
    angles_text = "none";
    if (savedataHasValidPosition(savedata[3]))
    {
        position = savedata[3];
        origin = position[0];
        angles = position[1];
        position_text = "" + int(origin[0]) + "," + int(origin[1])
            + "," + int(origin[2]);
        angles_text = "" + int(angles[0]) + "," + int(angles[1])
            + "," + int(angles[2]);
    }

    character_id = "unknown";
    if (savedata.size > 5)
        character_id = savedata[5];

    stats_line = "LP|" + player_name + "|" + stats[0] + "|" + stats[1]
        + "|" + stats[2] + "|" + stats[3] + "|" + stats[4] + "|" + stats[5]
        + "|" + character_id + "|" + position_text + "|" + angles_text
        + "|" + savedata[4];

    perks_line = "LPe|" + player_name;
    for (i = 0; i < perks.size; i++)
        perks_line = perks_line + "|" + perks[i];

    weapons_line = "LW|" + player_name;
    for (i = 0; i < 6; i++)
        weapons_line = weapons_line + "|" + weapons[i];
    weapons_line = weapons_line + "|" + weapons[6] + "|" + weapons[7]
        + "|" + weapons[10] + "|" + weapons[11]
        + "|" + weapons[14]
        + "|" + weapons[15] + "|" + weapons[16] + "|" + weapons[17];

    map_equipment = "none";
    if (savedata.size > 6 && savedata[6] != "")
        map_equipment = savedata[6];
    equipment_line = "LM|" + player_name + "|" + savedata[4] + "|" + map_equipment;

    file = fs_fopen(path, "write");
    if (file == 0)
    {
        Print("Savedata: could not open " + path + " to update player snapshot.");
        return false;
    }

    if (!fs_writeline(file, stats_line)
        || !fs_writeline(file, perks_line)
        || !fs_writeline(file, weapons_line)
        || !fs_writeline(file, equipment_line))
    {
        fs_fclose(file);
        Print("Savedata: failed to update " + path
            + "; player statistics were not intentionally removed.");
        return false;
    }

    fs_fclose(file);
    return true;
}

savedataHasValidPosition(position)
{
    return IsDefined(position) && position.size >= 2
        && IsDefined(position[0]) && IsDefined(position[1]);
}

savedataWatchPlayerDowned()
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");

    for (;;)
    {
        self waittill("player_downed");
        self.savedataIsDowned = true;
        self.savedataPerkOrder = [];
        self scripts\sp\zom\listeners\listener_perks::remove_all_perks();
        savedataClearPlayerPerksOnDowned(self);
        scripts\sp\zom\save_game::savedata_telemetry(
            "player downed; perks removed and autosave paused player="
            + self.savedataPlayerName
        );

        self waittill_any("player_revived", "spawned_player");
        self.savedataIsDowned = false;
        scripts\sp\zom\save_game::savedata_telemetry(
            "player no longer downed; autosave resumed player="
            + self.savedataPlayerName
        );
    }
}

savedataWatchPlayerDeath()
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");

    for (;;)
    {
        self waittill_any("death", "bled_out");
        self.savedataIsDead = true;
        self.savedataIsDowned = false;
        self.savedataPerkOrder = [];
        scripts\sp\zom\save_game::savedata_telemetry(
            "player final death signal received player=" + self.savedataPlayerName
        );
        savedataClearPlayerLoadoutOnDeath(self);

        self waittill("spawned_player");
        self.savedataIsDead = false;
        self.savedataIsDowned = false;
    }
}

// ==============================================================================
// MOON EQUIPMENT RESTORATION (P.E.S. & HACKER)
// ==============================================================================
savedataRestoreMoonEquipment(equipment, player_name)
{
    map_name = GetDvar("mapname");
    if (IsDefined(map_name) && map_name == "zombie_moon"
        && IsDefined(equipment)
        && (equipment == "equip_gasmask_zm"
            || equipment == "equip_hacker_zm"))
    {
        // ----------------------------------------------------------------------
        // 1. Resolve Native Equipment API Dynamically
        // ----------------------------------------------------------------------
        take_func = getFunction("maps/_zombiemode_equipment", "equipment_take");
        give_func = getFunction("maps/_zombiemode_equipment", "equipment_give");

        // ----------------------------------------------------------------------
        // 2. Clear Any Existing Moon Equipment
        // ----------------------------------------------------------------------
        if (IsDefined(take_func))
        {
            self [[ take_func ]]("equip_gasmask_zm");
            self [[ take_func ]]("equip_hacker_zm");
        }
        else
        {
            self TakeWeapon("equip_gasmask_zm");
            self TakeWeapon("equip_hacker_zm");
        }

        // ----------------------------------------------------------------------
        // 3. Grant & Initialize Saved Equipment
        // ----------------------------------------------------------------------
        if (IsDefined(give_func))
        {
            self [[ give_func ]](equipment);
            scripts\sp\zom\save_game::savedata_telemetry(
                "Moon equipment restored via equipment_give player=" + player_name
                + " equipment=" + equipment
            );
        }
        else
        {
            // Fallback if the native equipment API is unavailable
            self GiveWeapon(equipment);
            self SetActionSlot(1, "weapon", equipment);
            scripts\sp\zom\save_game::savedata_telemetry(
                "Moon equipment restored via fallback player=" + player_name
                + " equipment=" + equipment
            );
        }
    }
    else
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "Moon equipment restore skipped player=" + player_name
            + " reason=no_valid_saved_equipment"
        );
    }
}

savedataRestorePerksAndWeapons(perks, weapons, map_equipment)
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");

    player_name = "unknown";
    if (IsDefined(self.savedataPlayerName) && self.savedataPlayerName != "")
        player_name = self.savedataPlayerName;
    else if (IsDefined(self.playername) && self.playername != "")
        player_name = self.playername;

    has_saved_perks = false;
    for (i = 0; i < perks.size; i++)
    {
        if (perks[i] != "none" && perks[i] != "")
            has_saved_perks = true;
    }

    has_saved_weapons = false;
    for (i = 0; i < 6; i++)
    {
        if (weapons[i] != "none" && weapons[i] != "")
            has_saved_weapons = true;
    }
    if (weapons.size > 15 && weapons[15] != "none" && weapons[15] != "")
        has_saved_weapons = true;

    has_saved_moon_equipment = IsDefined(map_equipment)
        && (map_equipment == "equip_gasmask_zm"
            || map_equipment == "equip_hacker_zm");
    if (!has_saved_perks && !has_saved_weapons && !has_saved_moon_equipment)
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "restore skipped player=" + player_name
            + " reason=no_saved_perks_weapons_or_map_equipment"
        );
        return;
    }

    perk_names = "";
    for (i = 0; i < perks.size; i++)
    {
        if (i > 0)
            perk_names = perk_names + ",";
        perk_names = perk_names + perks[i];
    }

    additional_perk_before = "no";
    if (self HasPerk("specialty_additionalprimaryweapon"))
        additional_perk_before = "yes";
    weapon_3 = "none";
    if (weapons.size > 15)
        weapon_3 = weapons[15];

    scripts\sp\zom\save_game::savedata_telemetry("restore begin: player=" + player_name
        + " perks=" + perk_names
        + " additionalprimaryweapon_before=" + additional_perk_before
        + " saved_weapon3=" + weapon_3);
    
    self DisableWeapons();

    if (has_saved_perks)
        self scripts\sp\zom\listeners\listener_perks::add_perks(perks);
    else
        scripts\sp\zom\save_game::savedata_telemetry(
            "perk restore skipped player=" + player_name
            + " reason=no_saved_perks"
        );

    additional_perk_after = "no";
    if (self HasPerk("specialty_additionalprimaryweapon"))
        additional_perk_after = "yes";
    attempted_perk_restore = "no";
    if (has_saved_perks)
        attempted_perk_restore = "yes";
    scripts\sp\zom\save_game::savedata_telemetry("perk restore phase complete: player=" + player_name
        + " attempted=" + attempted_perk_restore
        + " additionalprimaryweapon_after=" + additional_perk_after
        + " waiting_seconds=2");

    if (has_saved_perks || has_saved_weapons)
        wait 2;
    
    self EnableWeapons();

    if (has_saved_weapons)
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "primary weapon restore start: player=" + player_name
        );
        self scripts\sp\zom\listeners\listener_weapons::savedata_give_weapons(weapons);
        scripts\sp\zom\save_game::savedata_telemetry(
            "primary weapon restore complete: player=" + player_name
            + " saved_weapon3=" + weapon_3
        );
        self scripts\sp\zom\listeners\listener_weapons::savedata_give_third_weapon(weapons);
    }
    else
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "weapon restore skipped player=" + player_name
            + " reason=no_saved_weapons"
        );
    }
    self savedataRestoreMoonEquipment(map_equipment, player_name);
    scripts\sp\zom\save_game::savedata_telemetry(
        "restore sequence complete: player=" + player_name
    );
}

savedataWatchPlayerSaveCommand()
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");
    self NotifyOnPlayerCommand("savedata_save_game", "save_game");

    for (;;)
    {
        self waittill("savedata_save_game");
        if (!IsDefined(self.savedataLoadComplete) || !self.savedataLoadComplete
            || !level.savedataStartupCleanupComplete)
        {
            self iPrintLn("^1Savegame is not ready yet.");
            continue;
        }

        savedataSavePlayer(self, true);
    }
}

// ==============================================================================
// Periodic snapshot
// ==============================================================================
savedataWatchPeriodicSave()
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");

    for (;;)
    {
        wait level.secondsAutosaveThreshold;
        if (!IsDefined(self.savedataLoadComplete) || !self.savedataLoadComplete
            || !level.savedataStartupCleanupComplete)
            continue;

        // Check if the player is Dead or Downed.
        if ((IsDefined(self.savedataIsDowned) && self.savedataIsDowned)
            || (IsDefined(self.savedataIsDead) && self.savedataIsDead))
        {
            scripts\sp\zom\save_game::savedata_telemetry(
                "autosave skipped player=" + self.savedataPlayerName
                + " reason=downed_or_dead"
            );
            continue;
        }

        // Check if the player has the Death Machine.
        if (savedataIsUsingDeathMachine(self))
        {
            scripts\sp\zom\save_game::savedata_telemetry(
                "autosave skipped player=" + self.savedataPlayerName
                + " reason=death_machine_active"
            );
            continue;
        }

        if (!IsDefined(level.round_number) || level.round_number < level.savedataRoundThreshold)
            continue;

        if (!level.savedataAutosaveActivated
            && (level.save_load_file == 0 || GetDvarInt("scr_allowFileIo") == 1))
        {
            level.savedataAutosaveActivated = true;
            iPrintLn("^2Autosave activated");
        }

        savedataSavePlayer(self, false);
    }
}

// ==============================================================================
// Manual snapshot with command
// ==============================================================================
savedataSavePlayer(player, announce)
{
    if (!level.savedataStartupCleanupComplete)
    {
        Print("Savedata: startup cleanup is still running; player data was not saved.");
        return false;
    }

    if (!IsDefined(player))
    {
        Print("Savedata: disconnected player entity is not available; data was not saved.");
        return false;
    }

    // Check if the player is Dead or Downed.
    if ((IsDefined(player.savedataIsDowned) && player.savedataIsDowned)
        || (IsDefined(player.savedataIsDead) && player.savedataIsDead))
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "save skipped player=" + player.savedataPlayerName
            + " reason=downed_or_dead"
        );
        if (announce)
            player iPrintLn("^1Save skipped while downed or dead.");
        return false;
    }

    // Check if the player has the Death Machine.
    if (savedataIsUsingDeathMachine(player))
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "save skipped player=" + player.savedataPlayerName
            + " reason=death_machine_active"
        );
        if (announce)
            player iPrintLn("^1Save skipped while Death Machine is active.");
        return false;
    }

    player_name = player.savedataPlayerName;
    if (!IsDefined(player_name) || player_name == "")
        player_name = player.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + player GetGuid();
    
    // Preserve previous weapons while holding Call of the Dead's Wunderwaffe power-up
    if (savedataIsUsingCotdWunderwaffe(player))
        return savedataSavePlayerPreservingWeapons(
            player, player_name, announce, "cotd_wunderwaffe_active"
        );

    if (level.save_load_file == 0)
    {
        savedata = scripts\sp\zom\save_game::savedata_capture_snapshot(player);
        current_map_name = GetDvar("mapname");
        if (!IsDefined(savedata) || savedata.size < 5
            || !IsDefined(current_map_name) || current_map_name == ""
            || savedata[4] != current_map_name)
        {
            Print("Savedata: could not capture a valid in-memory snapshot.");
            return false;
        }

        if (!savedataStoreMemorySnapshot(current_map_name, player_name, savedata))
            return false;

        if (announce)
        {
            Print("Savedata stored in memory for " + player_name + ".");
            player iPrintLn("^2Savedata stored in memory for ^3" + player_name);
        }
        return true;
    }

    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        Print("Savedata: scr_allowFileIo is disabled; player data was not saved.");
        return false;
    }

    path = player_name + ".txt";
    file = fs_fopen(path, "write");
    if (file == 0)
    {
        Print("Savedata: could not open " + path + " for writing.");
        return false;
    }

    if (!scripts\sp\zom\save_game::save_estadisticas(player, file))
    {
        fs_fclose(file);
        Print("Savedata: failed writing player statistics.");
        return false;
    }

    if (!scripts\sp\zom\save_game::save_perks(player, file))
    {
        fs_fclose(file);
        Print("Savedata: failed writing perks.");
        return false;
    }

    if (!scripts\sp\zom\save_game::save_weapons(player, file))
    {
        fs_fclose(file);
        Print("Savedata: failed writing weapons.");
        return false;
    }

    if (!scripts\sp\zom\save_game::save_map_equipment(player, file))
    {
        fs_fclose(file);
        Print("Savedata: failed writing map equipment.");
        return false;
    }

    fs_fclose(file);

    current_map_name = GetDvar("mapname");
    savedata = scripts\sp\zom\load_data_files::load_data_files(player_name, path);
    if (IsDefined(current_map_name) && current_map_name != ""
        && IsDefined(savedata) && savedata.size >= 5
        && savedata[4] == current_map_name
        && savedataReadPlayerName(path) == player_name)
    {
        savedataStoreMemorySnapshot(current_map_name, player_name, savedata);
    }
    else
    {
        Print("Savedata: file save succeeded, but its in-memory snapshot could not be refreshed.");
    }

    if (announce)
    {
        Print("Savedata written to scriptdata/" + path);
        player iPrintLn("^2Savedata written for ^3" + player_name);
    }
    return true;
}

// ==============================================================================
// TEMPORARY POWER-UP WEAPON DETECTION
// ==============================================================================
savedataIsUsingCotdWunderwaffe(player)
{
    if (!IsDefined(player))
        return false;

    map_name = GetDvar("mapname");
    if (!IsDefined(map_name) || map_name != "zombie_coast")
        return false;

    if (player HasWeapon("tesla_gun_zm") || player GetCurrentWeapon() == "tesla_gun_zm")
        return true;

    return false;
}

savedataIsUsingDeathMachine(player)
{
    if (!IsDefined(player))
        return false;

    // Exclude Call of the Dead's Wunderwaffe power-up so it can use partial saves
    if (savedataIsUsingCotdWunderwaffe(player))
        return false;

    if (player HasWeapon("minigun_zm") || player GetCurrentWeapon() == "minigun_zm")
        return true;

    if (IsDefined(player.zombie_vars)
        && IsDefined(player.zombie_vars["zombie_powerup_minigun_on"])
        && player.zombie_vars["zombie_powerup_minigun_on"])
        return true;

    return false;
}

// ==============================================================================
// PARTIAL SNAPSHOT SAVE (PRESERVING PREVIOUS WEAPONS)
// ==============================================================================
savedataSavePlayerPreservingWeapons(player, player_name, announce, reason)
{
    current_map_name = GetDvar("mapname");
    if (!IsDefined(current_map_name) || current_map_name == "")
        return false;

    prev_snapshot = savedataGetMemorySnapshot(current_map_name, player_name);

    // Require a valid prior snapshot so weapons are never overwritten with empty slots
    if (!IsDefined(prev_snapshot) || prev_snapshot.size < 5)
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "partial save skipped player=" + player_name
            + " reason=" + reason + "_no_prev_weapons"
        );
        if (announce)
            player iPrintLn("^1Save skipped: no previous weapon snapshot available.");
        return false;
    }

    savedata = scripts\sp\zom\save_game::savedata_capture_snapshot(player);
    if (!IsDefined(savedata) || savedata.size < 5 || savedata[4] != current_map_name)
    {
        Print("Savedata: could not capture a valid partial snapshot.");
        return false;
    }

    // Retain live stats, perks, transform, and map equipment while preserving prior weapons
    savedata[2] = prev_snapshot[2];

    if (!savedataStoreMemorySnapshot(current_map_name, player_name, savedata))
        return false;

    if (level.save_load_file != 0)
    {
        if (GetDvarInt("scr_allowFileIo") != 1)
        {
            Print("Savedata: scr_allowFileIo is disabled; partial snapshot was not written to disk.");
            return false;
        }

        path = player_name + ".txt";
        if (!savedataWriteSnapshotToDisk(path, player_name, savedata))
            return false;
    }

    scripts\sp\zom\save_game::savedata_telemetry(
        "partial save complete (weapons preserved) player=" + player_name
        + " reason=" + reason
    );

    if (announce)
        player iPrintLn("^2Savedata updated (previous weapons preserved) for ^3" + player_name);

    return true;
}
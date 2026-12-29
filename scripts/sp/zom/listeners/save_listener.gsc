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

    player thread savedataWatchPlayerSpawned();
    player thread savedataWatchPlayerSaveCommand();
    player thread savedataWatchPeriodicSave();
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
    self.savedataWeapons = savedata[2];
    self.savedataPosition = savedata[3];
    self.savedataHasSavegame = true;
    map_equipment = "";
    if (savedata.size > 6)
        map_equipment = savedata[6];

    self.savedataApplied = true;
    self SetOrigin(self.savedataPosition[0]);
    self SetPlayerAngles(self.savedataPosition[1]);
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

savedataMemorySnapshotText(player_name, savedata)
{
    stats = savedata[0];
    perks = savedata[1];
    weapons = savedata[2];
    position = savedata[3];
    origin = position[0];
    angles = position[1];
    character_id = "unknown";
    if (savedata.size > 5)
        character_id = savedata[5];

    position_text = "" + int(origin[0]) + "," + int(origin[1]) + "," + int(origin[2]);
    angles_text = "" + int(angles[0]) + "," + int(angles[1]) + "," + int(angles[2]);
    stats_line = "LP|" + player_name + "|" + stats[0] + "|" + stats[1]
        + "|" + stats[2] + "|" + stats[3] + "|" + stats[4] + "|" + stats[5]
        + "|" + character_id + "|" + position_text + "|" + angles_text + "|" + savedata[4];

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
    if (savedata.size > 6)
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

savedataRestoreMoonEquipment(equipment, player_name)
{
    map_name = GetDvar("mapname");
    if (IsDefined(map_name) && map_name == "zombie_moon"
        && IsDefined(equipment) && equipment != "")
    {
        self TakeWeapon("equip_gasmask_zm");
        self TakeWeapon("equip_hacker_zm");

        if (equipment == "equip_gasmask_zm"
            || equipment == "equip_hacker_zm")
        {
            self GiveWeapon(equipment);
            self SetActionSlot(1, "weapon", equipment);
            scripts\sp\zom\save_game::savedata_telemetry(
                "Moon equipment restored player=" + player_name
                + " equipment=" + equipment
            );
        }
        else
        {
            scripts\sp\zom\save_game::savedata_telemetry(
                "Moon equipment restore skipped player=" + player_name
                + " reason=no_saved_equipment"
            );
        }
    }
    else if (!IsDefined(equipment) || equipment == "")
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "Moon equipment restore skipped player=" + player_name
            + " reason=legacy_snapshot_without_equipment_record"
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

    self scripts\sp\zom\listeners\listener_perks::add_perks(perks);

    additional_perk_after = "no";
    if (self HasPerk("specialty_additionalprimaryweapon"))
        additional_perk_after = "yes";
    scripts\sp\zom\save_game::savedata_telemetry("perks restored: player=" + player_name
        + " additionalprimaryweapon_after=" + additional_perk_after
        + " waiting_seconds=2");

    wait 2;
    scripts\sp\zom\save_game::savedata_telemetry(
        "primary weapon restore start: player=" + player_name
    );
    self scripts\sp\zom\listeners\listener_weapons::savedata_give_weapons(weapons);
    scripts\sp\zom\save_game::savedata_telemetry(
        "primary weapon restore complete: player=" + player_name
        + " saved_weapon3=" + weapon_3
    );
    self scripts\sp\zom\listeners\listener_weapons::savedata_give_third_weapon(weapons);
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

    player_name = player.savedataPlayerName;
    if (!IsDefined(player_name) || player_name == "")
        player_name = player.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + player GetGuid();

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

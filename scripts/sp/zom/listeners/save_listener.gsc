#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

savedataInitializePlayer(player)
{
    player.savedataPlayerName = player.playername;
    if (!IsDefined(player.savedataPlayerName) || player.savedataPlayerName == "")
        player.savedataPlayerName = "" + player GetGuid();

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
    savedataDeleteAllPlayerSaveFiles("after game over");
}

savedataDeletePlayerFileOnStartup(player_name)
{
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
    LogPrint("Savedata cleanup: " + message + "\n");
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
    if (IsDefined(level.savedataSkipLoadThisSession) && level.savedataSkipLoadThisSession)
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

    self.savedataApplied = true;
    self SetOrigin(self.savedataPosition[0]);
    self SetPlayerAngles(self.savedataPosition[1]);
    self scripts\sp\zom\listeners\listener_statistics::apply_stats(self.savedataStats);
    self scripts\sp\zom\listeners\listener_weapons::savedata_give_weapons(self.savedataWeapons);
    self thread savedataRestorePerksAndThirdWeapon(self.savedataPerks, self.savedataWeapons);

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
    return true;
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

savedataRestorePerksAndThirdWeapon(perks, weapons)
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");
    self scripts\sp\zom\listeners\listener_perks::add_perks(perks);
    self scripts\sp\zom\listeners\listener_weapons::savedata_give_third_weapon(weapons);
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

        if (!level.savedataAutosaveActivated && GetDvarInt("scr_allowFileIo") == 1)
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

    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        Print("Savedata: scr_allowFileIo is disabled; player data was not saved.");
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

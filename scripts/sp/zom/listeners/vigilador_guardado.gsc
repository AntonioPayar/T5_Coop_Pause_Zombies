#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

savedataInitializePlayer(player)
{
    player.savedataPlayerName = player.playername;
    if (!IsDefined(player.savedataPlayerName) || player.savedataPlayerName == "")
        player.savedataPlayerName = "" + player GetGuid();

    path = player.savedataPlayerName + ".txt";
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
    player.savedataDefaultScoreAssigned = false;

    player thread savedataWatchPlayerSpawned();
    player thread savedataWatchPlayerSaveCommand();
    player thread savedataWatchPeriodicSave();
}

savedataInitializeSession()
{
    level.savedataFilePaths = [];
    level.savedataStartupCleanupComplete = true;
    level.savedataSkipLoadThisSession = false;

    round_number = 1;
    if (IsDefined(level.round_number))
        round_number = level.round_number;

    if (round_number >= level.savedataRoundThreshold)
        return;

    level.savedataSkipLoadThisSession = true;
    level.savedataStartupCleanupComplete = false;

    level thread savedataDeleteOldFilesOnStart();
}

savedataDeleteOnGameOver()
{
    level waittill_any("end_game", "intermission");
    savedataDeleteAllPlayerSaveFiles("after game over");
}

savedataDeleteOldFilesOnStart()
{
    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        Print("Savedata: scr_allowFileIo is disabled; startup cleanup was skipped.");
        level.savedataStartupCleanupComplete = true;
        return;
    }

    old_files = fs_listfiles("*.txt");
    if (!IsDefined(old_files))
    {
        Print("Savedata: could not list old save files at startup.");
        level.savedataStartupCleanupComplete = true;
        return;
    }

    Print("Savedata: found " + old_files.size + " .txt file(s) during startup cleanup.");
    removed_count = 0;
    for (i = 0; i < old_files.size; i++)
    {
        if (savedataRemoveFileIfOwned(old_files[i], "at startup below round " + level.savedataRoundThreshold))
            removed_count++;
    }

    Print("Savedata: startup cleanup removed " + removed_count + " old player save file(s).");
    level.savedataStartupCleanupComplete = true;
}

savedataDeleteAllPlayerSaveFiles(reason)
{
    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        Print("Savedata: scr_allowFileIo is disabled; save files were not removed " + reason + ".");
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
        for (i = 0; i < files.size; i++)
        {
            if (savedataRemoveFileIfOwned(files[i], reason))
                removed_count++;
        }
    }
    else
    {
        Print("Savedata: could not list save files during cleanup " + reason + ".");
    }

    Print("Savedata: removed " + removed_count + " player save file(s) " + reason + ".");
}

savedataRemoveFileIfOwned(path, reason)
{
    if (!fs_testfile(path))
        return false;

    file = fs_fopen(path, "read");
    if (file == 0)
    {
        Print("Savedata: could not inspect " + path + " during cleanup " + reason + ".");
        return false;
    }

    first_line = fs_readline(file);
    fs_fclose(file);
    if (!IsDefined(first_line))
        return false;

    line_data = StrTok(first_line, "|");
    if (!IsDefined(line_data) || line_data.size < 11 || line_data[0] != "LP")
        return false;

    if (path != line_data[1] + ".txt")
    {
        Print("Savedata: skipped " + path + "; it does not match the player name in its LP record.");
        return false;
    }

    fs_remove(path);
    if (fs_testfile(path))
    {
        Print("Savedata: could not remove " + path + " during cleanup " + reason + ".");
        return false;
    }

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
        self iPrintLn("^3New game: old save ignored");
        return;
    }

    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        self.savedataLoadComplete = true;
        Print("Savedata: scr_allowFileIo is disabled; player data was not loaded.");
        return;
    }

    if (!fs_testfile(path))
    {
        self.savedataLoadComplete = true;
        self iPrintLn("^3" + player_name + "^1 dont have savegame");
        return;
    }

    savedata = scripts\sp\zom\cargar_datos_files::get_player_savedata_kino(player_name, path);
    if (!IsDefined(savedata) || savedata.size < 4)
    {
        self.savedataLoadComplete = true;
        Print("Savedata: incomplete or invalid save file " + path + ".");
        return;
    }

    self.savedataStats = savedata[0];
    self.savedataPerks = savedata[1];
    self.savedataWeapons = savedata[2];
    self.savedataPosition = savedata[3];
    self.savedataHasSavegame = true;

    self.savedataApplied = true;
    self SetOrigin(self.savedataPosition[0]);
    self SetPlayerAngles(self.savedataPosition[1]);
    self scripts\sp\zom\listeners\vigilador_estadisticas::aplicar_stats(self.savedataStats);
    self scripts\sp\zom\listeners\vigilador_armas::dar_armas(self.savedataWeapons);
    self thread savedataRestorePerksAndThirdWeapon(self.savedataPerks, self.savedataWeapons);

    fs_remove(path);
    if (fs_testfile(path))
        Print("Savedata: could not remove loaded file " + path + ".");
    else
        Print("Savedata: removed loaded file " + path + ".");

    self.savedataLoadComplete = true;
}

savedataRestorePerksAndThirdWeapon(perks, weapons)
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");
    self scripts\sp\zom\listeners\vigilador_perks::dar_perks(perks);
    self scripts\sp\zom\listeners\vigilador_armas::dar_tercera_arma(weapons);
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
        wait 10;
        if (!IsDefined(self.savedataLoadComplete) || !self.savedataLoadComplete
            || !level.savedataStartupCleanupComplete)
            continue;

        if (!IsDefined(level.round_number) || level.round_number < level.savedataRoundThreshold)
            continue;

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
    if (announce)
    {
        Print("Savedata written to scriptdata/" + path);
        player iPrintLn("^2Savedata written for ^3" + player_name);
    }
    return true;
}

#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

savedataOnPlayerConnect()
{
    for (;;)
    {
        level waittill("connected", player);
        player.savedataLoadComplete = false;
        player.savedataHasSavegame = false;
        player.savedataApplied = false;
        player.savedataDefaultScoreAssigned = false;

        player thread savedataWatchPlayerSpawned();
        player thread savedataWatchPlayerDisconnect();
        player thread savedataWatchPlayerSaveCommand();
    }
}

savedataWatchPlayerSpawned()
{
    self endon("disconnect");
    self waittill("spawned_player");
    wait 0.1;
    savedataLoadPlayer();
}

savedataLoadPlayer()
{
    self endon("disconnect");

    player_name = self.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + self GetGuid();

    path = player_name + ".txt";
    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        self.savedataLoadComplete = true;
        Print("Savedata: scr_allowFileIo is disabled; player data was not loaded.");
        return;
    }

    if (!fs_testfile(path))
    {
        self.savedataLoadComplete = true;
        iPrintLn(player_name + " dont have savegame");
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
    self scripts\sp\zom\listeners\vigilador_perks::dar_perks(perks);
    self scripts\sp\zom\listeners\vigilador_armas::dar_tercera_arma(weapons);
}

savedataWatchPlayerDisconnect()
{
    self waittill("disconnect");
    savedataSavePlayer();
}

savedataWatchPlayerSaveCommand()
{
    self endon("disconnect");
    self NotifyOnPlayerCommand("savedata_save_game", "save_game");

    for (;;)
    {
        self waittill("savedata_save_game");
        savedataSavePlayer();
    }
}

savedataSavePlayer()
{
    if (GetDvarInt("scr_allowFileIo") != 1)
    {
        Print("Savedata: scr_allowFileIo is disabled; player data was not saved.");
        return false;
    }

    player_name = self.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + self GetGuid();

    path = player_name + ".txt";
    file = fs_fopen(path, "write");
    if (file == 0)
    {
        Print("Savedata: could not open " + path + " for writing.");
        return false;
    }

    if (!scripts\sp\zom\save_game::save_estadisticas(self, file))
    {
        fs_fclose(file);
        Print("Savedata: failed writing player statistics.");
        return false;
    }

    if (!scripts\sp\zom\save_game::save_perks(self, file))
    {
        fs_fclose(file);
        Print("Savedata: failed writing perks.");
        return false;
    }

    if (!scripts\sp\zom\save_game::save_weapons(self, file))
    {
        fs_fclose(file);
        Print("Savedata: failed writing weapons.");
        return false;
    }

    fs_fclose(file);
    iPrintLn("^2Savedata written for " + player_name);
    iPrintLn("Savedata written to scriptdata/" + path);
    return true;
}

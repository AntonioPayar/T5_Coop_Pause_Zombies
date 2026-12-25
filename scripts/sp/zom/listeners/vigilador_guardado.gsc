#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

savedataOnPlayerConnect()
{
    for (;;)
    {
        level waittill("connected", player);
        player.savedataDowned = false;
        player.savedataLoadComplete = false;
        player.savedataHasSavegame = false;
        if (!IsDefined(player.savedataSpawned))
            player.savedataSpawned = false;
        if (!IsDefined(player.savedataApplied))
            player.savedataApplied = false;

        player thread savedataLoadPlayer();
        player thread savedataWatchPlayerDowned();
        player thread savedataWatchPlayerRevived();
        player thread savedataWatchPlayerDisconnect();
    }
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
        IPrintLnBold(player_name + " no tiene savegame");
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
    self.savedataLoadComplete = true;

    while (!self.savedataSpawned)
        wait 0.05;

    if (self.savedataApplied)
        return;

    self.savedataApplied = true;
    self SetOrigin(self.savedataPosition[0]);
    self SetPlayerAngles(self.savedataPosition[1]);
    self scripts\sp\zom\listeners\vigilador_estadisticas::aplicar_stats(self.savedataStats);
    self scripts\sp\zom\listeners\vigilador_armas::dar_armas(self.savedataWeapons);
    self thread savedataRestorePerksAndThirdWeapon(self.savedataPerks, self.savedataWeapons);
}

savedataRestorePerksAndThirdWeapon(perks, weapons)
{
    self endon("disconnect");
    self scripts\sp\zom\listeners\vigilador_perks::dar_perks(perks);
    self scripts\sp\zom\listeners\vigilador_armas::dar_tercera_arma(weapons);
}

savedataWatchPlayerDowned()
{
    self endon("disconnect");

    for (;;)
    {
        self waittill("player_downed");

        if (self.savedataDowned)
            continue;

        self.savedataDowned = true;
        savedataSavePlayer();
    }
}

savedataWatchPlayerDisconnect()
{
    self waittill("disconnect");
    savedataSavePlayer();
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
    IPrintLnBold("^2Savedata written for " + player_name);
    Print("Savedata written to scriptdata/" + path);
    return true;
}

savedataWatchPlayerRevived()
{
    self endon("disconnect");

    for (;;)
    {
        self waittill("player_revived");
        self.savedataDowned = false;
    }
}

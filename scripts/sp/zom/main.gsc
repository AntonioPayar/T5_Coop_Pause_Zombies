#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;
#include scripts\sp\zom\save_game;
#include scripts\sp\zom\listeners\vigilador_guardado;

//    connect 84.127.100.46:28961
//    3º) Useful commands / binds:
//        - /bind f1 fast_restart
//        - /bind f2 map_restart
//        - /bind f3 disconnect
//        - /bind f4 quit

init()
{
    SetDvar("sv_timeout", "1800");
    SetDvar("sv_connectTimeout", "1800");
    SetDvar("player_backspeedscale", "1");
    SetDvar("player_strafespeedscale", "1");

    level.savedataRoundThreshold = 10;
    scripts\sp\zom\listeners\vigilador_guardado::savedataInitializeSession();

    level thread onPlayerConnect();
    level thread scripts\sp\zom\listeners\vigilador_guardado::savedataDeleteOnGameOver();
}

onPlayerConnect()
{
    level endon("end_game");
    level endon("intermission");

    for (;;)
    {
        level waittill("connected", player);
        player FreezeControls(true);
        player SetClientDvar("cl_timeout", "3600");
        player SetClientDvar("cl_connectTimeout", "3600");
        player thread onPlayerSpawned();
        scripts\sp\zom\listeners\vigilador_guardado::savedataInitializePlayer(player);
    }
}

onPlayerSpawned()
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");
    self waittill("spawned_player");

    while (!IsDefined(self.savedataLoadComplete))
        wait 0.05;
    while (!self.savedataLoadComplete)
        wait 0.05;

    wait 2;
    self FreezeControls(false);

    // Mensaje de bienvenida en la esquina inferior izquierda
    self iPrintLn("^3Mod Coop Pause Zombies ^2"+"1.0.12"+"^3 loaded");

    if (!self.savedataDefaultScoreAssigned)
    {
        if (!self.savedataHasSavegame)
            self.score = 11000;
        self.savedataDefaultScoreAssigned = true;
    }
}
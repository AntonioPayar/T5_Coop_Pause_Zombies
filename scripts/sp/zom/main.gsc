#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;
#include scripts\sp\zom\save_game;
#include scripts\sp\zom\listeners\save_listener;


/*
======================================================================
    T5_Rejoin_Sync v0.0.1  --  System for saving/loading data when joining a co-op game in Black Ops Zombies
    Plutonium T5

    by AntonioPayar

======================================================================



        Install  %localappdata%\Plutonium\storage\t5\raw\scripts\sp

    Zombies scripts go in sp, not a zm folder -- Black Ops 1 zombies runs
    on the singleplayer tree. There is no mod packaging for this game:

    Everything runs on the host. Nobody else needs this file.


----------------------------------------------------------------------
    CREDITS

        AntonioPayar    author
        Treyarch      _zombiemode.gsc
        plutoniummod  t5-scripts, the stock script reference

----------------------------------------------------------------------
    LICENSE

        MIT -- see LICENSE. Keep this header on copies.

======================================================================
*/


init()
{
    level thread waitForZombiesMatch();
}

waitForZombiesMatch()
{
    level endon("end_game");

    while (!isDefined(level.flag) ||
           !isDefined(level.flag["begin_spawning"]))
        wait 0.1;

    SetDvar("sv_timeout", "1800");
    SetDvar("sv_connectTimeout", "1800");
    SetDvar("player_backspeedscale", "1");
    SetDvar("player_strafespeedscale", "1");

    level.savedataRoundThreshold = 0;
    level.secondsAutosaveThreshold = 10;
    scripts\sp\zom\listeners\save_listener::savedataInitializeSession();

    level thread onPlayerConnect();
    level thread scripts\sp\zom\listeners\save_listener::savedataDeleteOnGameOver();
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
        scripts\sp\zom\listeners\save_listener::savedataInitializePlayer(player);
        player thread onPlayerSpawned();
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

    self iPrintLn("^3Mod Coop Pause Zombies ^2"+"0.0.3"+"^3 loaded");

}
#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

remove_all_perks()
{
    perk_list = [];
    perk_list[0] = "specialty_flakjacket";
    perk_list[1] = "specialty_deadshot";
    perk_list[2] = "specialty_longersprint";
    perk_list[3] = "specialty_armorvest";
    perk_list[4] = "specialty_fastreload";
    perk_list[5] = "specialty_rof";
    perk_list[6] = "specialty_quickrevive";
    perk_list[7] = "specialty_additionalprimaryweapon";

    removed_perks = "";
    remaining_perks = "";
    for (i = 0; i < perk_list.size; i++)
    {
        perk = perk_list[i];
        if (self HasPerk(perk))
        {
            self UnsetPerk(perk);
            if (self HasPerk(perk))
            {
                if (remaining_perks != "")
                    remaining_perks = remaining_perks + ",";
                remaining_perks = remaining_perks + perk;
            }
            else
            {
                if (removed_perks != "")
                    removed_perks = removed_perks + ",";
                removed_perks = removed_perks + perk;
            }
        }
    }

    player_name = "unknown";
    if (IsDefined(self.savedataPlayerName) && self.savedataPlayerName != "")
        player_name = self.savedataPlayerName;
    else if (IsDefined(self.playername) && self.playername != "")
        player_name = self.playername;

    scripts\sp\zom\save_game::savedata_telemetry(
        "downed perk removal player=" + player_name
        + " removed=" + removed_perks
        + " remaining=" + remaining_perks
    );
    if (remaining_perks != "")
        Print("Savedata: could not remove downed player's perks: " + remaining_perks);
}

add_perks(lista_perks)
{
    jugadores = GetPlayers();
    player_name = "unknown";
    if (IsDefined(self.savedataPlayerName) && self.savedataPlayerName != "")
        player_name = self.savedataPlayerName;
    else if (IsDefined(self.playername) && self.playername != "")
        player_name = self.playername;

    saved_perks = "";
    for (i = 0; i < lista_perks.size; i++)
    {
        if (i > 0)
            saved_perks = saved_perks + ",";
        saved_perks = saved_perks + lista_perks[i];
    }
    scripts\sp\zom\save_game::savedata_telemetry(
        "perk restore request player=" + player_name
        + " saved=" + saved_perks + " connected_players=" + jugadores.size
    );

    // Obtenemos lista de jugadores actuales para ver si es SOLO
    if ( jugadores.size == 1 )
    {
        // Buscamos manualmente si Quick Revive está en la lista guardada
        for( i = 0; i < lista_perks.size; i++ )
        {
            if ( lista_perks[i] == "specialty_quickrevive" )
            {
                // Si la tiene que recuperar y NO la tiene puesta aún
                if ( !self HasPerk( "specialty_quickrevive" ) )
                {
                    scripts\sp\zom\save_game::savedata_telemetry(
                        "perk give start player=" + player_name
                        + " perk=specialty_quickrevive path=solo_quickrevive"
                    );
                    self maps\_zombiemode_perks::give_perk( "specialty_quickrevive", false );
                    wait 0.25; 
                    perk_result = "no";
                    if (self HasPerk("specialty_quickrevive"))
                        perk_result = "yes";
                    scripts\sp\zom\save_game::savedata_telemetry(
                        "perk give result player=" + player_name
                        + " perk=specialty_quickrevive has=" + perk_result
                        + " path=solo_quickrevive"
                    );
                }
            }
        }
    }

    // -------------------------------------------------------------
    // FASE 2: RESTO DE PERKS
    // -------------------------------------------------------------
    for( i = 0; i < lista_perks.size; i++ )
    {
        perk_a_dar = lista_perks[i];

        if ( perk_a_dar != "none" && perk_a_dar != "" )
        {
            had_perk = self HasPerk(perk_a_dar);
            had_perk_text = "no";
            if (had_perk)
                had_perk_text = "yes";
            scripts\sp\zom\save_game::savedata_telemetry(
                "perk restore check player=" + player_name
                + " perk=" + perk_a_dar + " already_has=" + had_perk_text
            );

            // CRÍTICO: Este 'if' evita duplicados.
            if ( !had_perk )
            {
                scripts\sp\zom\save_game::savedata_telemetry(
                    "perk give start player=" + player_name + " perk=" + perk_a_dar
                );
                self maps\_zombiemode_perks::give_perk( perk_a_dar, false );
                wait 0.25;
                perk_result = "no";
                if (self HasPerk(perk_a_dar))
                    perk_result = "yes";
                scripts\sp\zom\save_game::savedata_telemetry(
                    "perk give result player=" + player_name
                    + " perk=" + perk_a_dar + " has=" + perk_result
                );
            }
        }
    }
}
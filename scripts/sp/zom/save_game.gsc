#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;


save_estadisticas(p, file)
{
    if (!IsDefined(p) || !IsDefined(file))
        return false;

    map_name = GetDvar("mapname");
    if (!IsDefined(map_name) || map_name == "")
    {
        Print("Savedata: could not determine the current map name.");
        return false;
    }

    player_name = p.savedataPlayerName;
    if (!IsDefined(player_name) || player_name == "")
        player_name = p.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + p GetGuid();

    total_points = 0;
    if (IsDefined(p.score_total))
        total_points = p.score_total;

    score = 0;
    if (IsDefined(p.score))
        score = p.score;

    kills = 0;
    if (IsDefined(p.kills))
        kills = p.kills;

    heads = 0;
    if (IsDefined(p.headshots))
        heads = p.headshots;

    downs = 0;
    if (IsDefined(p.downs))
        downs = p.downs;

    revives = 0;
    if (IsDefined(p.revives))
        revives = p.revives;

    character_id = p GetEntityNumber();
    if (IsDefined(p.entity_num))
        character_id = p.entity_num;

    origin = p.origin;
    angles = p.angles;
    position = "" + int(origin[0]) + "," + int(origin[1]) + "," + int(origin[2]);
    direction = "" + int(angles[0]) + "," + int(angles[1]) + "," + int(angles[2]);

    line = "LP|" + player_name + "|" + total_points + "|" + score
        + "|" + kills + "|" + downs + "|" + heads + "|" + revives
        + "|" + character_id + "|" + position + "|" + direction + "|" + map_name;

    return fs_writeline(file, line);
}

save_weapons(p, file)
{
    if (!IsDefined(p) || !IsDefined(file))
        return false;

    player_name = p.savedataPlayerName;
    if (!IsDefined(player_name) || player_name == "")
        player_name = p.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + p GetGuid();

    armas_save = [];
    for (i = 0; i < 14; i++)
        armas_save[i] = "none";

    armas_save[6] = "0";
    armas_save[7] = "0";
    armas_save[8] = "0";
    armas_save[9] = "0";
    armas_save[10] = "0";
    armas_save[12] = "0";
    armas_save[13] = "0";

    lista_armas = p GetWeaponsList();
    contador_armas_fuego = 0;
    for (i = 0; i < lista_armas.size; i++)
    {
        arma_actual = lista_armas[i];

        if (arma_actual == "frag_grenade_zm")
            armas_save[2] = arma_actual;
        else if (arma_actual == "zombie_cymbal_monkey")
        {
            armas_save[3] = arma_actual;
            armas_save[10] = p GetWeaponAmmoClip(arma_actual);
        }
        else if (arma_actual == "claymore_zm")
            armas_save[4] = arma_actual;
        else if (arma_actual == "bowie_knife_zm" || arma_actual == "knife_zm")
            armas_save[5] = arma_actual;
        else if (arma_actual == "syrette_sp" || IsSubStr(arma_actual, "bottle"))
            continue;
        else if (contador_armas_fuego < 3)
        {
            if (contador_armas_fuego == 0)
            {
                armas_save[0] = arma_actual;
                armas_save[6] = p GetWeaponAmmoClip(arma_actual);
                armas_save[7] = p GetWeaponAmmoStock(arma_actual);
            }
            else if (contador_armas_fuego == 1)
            {
                armas_save[1] = arma_actual;
                armas_save[8] = p GetWeaponAmmoClip(arma_actual);
                armas_save[9] = p GetWeaponAmmoStock(arma_actual);
            }
            else
            {
                armas_save[11] = arma_actual;
                armas_save[12] = p GetWeaponAmmoClip(arma_actual);
                armas_save[13] = p GetWeaponAmmoStock(arma_actual);
            }
            contador_armas_fuego++;
        }
    }

    line = "LW|" + player_name;
    for (i = 0; i < armas_save.size; i++)
        line = line + "|" + armas_save[i];

    return fs_writeline(file, line);
}

save_perks(p, file)
{
    if (!IsDefined(p) || !IsDefined(file))
        return false;

    player_name = p.savedataPlayerName;
    if (!IsDefined(player_name) || player_name == "")
        player_name = p.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + p GetGuid();

    perks_save = [];
    for (i = 0; i < 4; i++)
        perks_save[i] = "none";

    lista_check = [];
    lista_check[0] = "specialty_armorvest";
    lista_check[1] = "specialty_fastreload";
    lista_check[2] = "specialty_rof";
    lista_check[3] = "specialty_quickrevive";
    lista_check[4] = "specialty_additionalprimaryweapon";

    contador = 0;
    for (i = 0; i < lista_check.size; i++)
    {
        if (p HasPerk(lista_check[i]) && contador < perks_save.size)
        {
            perks_save[contador] = lista_check[i];
            contador++;
        }
    }

    line = "LPe|" + player_name;
    for (i = 0; i < perks_save.size; i++)
        line = line + "|" + perks_save[i];

    return fs_writeline(file, line);
}
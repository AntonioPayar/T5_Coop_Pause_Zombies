#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

savedata_capture_stats(p)
{
    stats = [];
    stats[0] = 0;
    if (IsDefined(p.score_total))
        stats[0] = p.score_total;

    stats[1] = 0;
    if (IsDefined(p.score))
        stats[1] = p.score;

    stats[2] = 0;
    if (IsDefined(p.kills))
        stats[2] = p.kills;

    stats[3] = 0;
    if (IsDefined(p.downs))
        stats[3] = p.downs;

    stats[4] = 0;
    if (IsDefined(p.headshots))
        stats[4] = p.headshots;

    stats[5] = 0;
    if (IsDefined(p.revives))
        stats[5] = p.revives;

    character_id = p GetEntityNumber();
    if (IsDefined(p.entity_num))
        character_id = p.entity_num;
    stats[6] = character_id;

    origin = p.origin;
    angles = p.angles;
    stats[7] = (int(origin[0]), int(origin[1]), int(origin[2]));
    stats[8] = (int(angles[0]), int(angles[1]), int(angles[2]));
    return stats;
}

savedata_is_attached_weapon( weapon, weapon_list )
{
    parent_weapon = "none";
    if (weapon == "gl_m16_upgraded_zm")
        parent_weapon = "m16_gl_upgraded_zm";

    if (parent_weapon == "none")
        return false;

    for (i = 0; i < weapon_list.size; i++)
    {
        if (weapon_list[i] == parent_weapon)
            return true;
    }

    return false;
}

savedata_capture_weapons(p)
{
    weapons = [];
    for (i = 0; i < 21; i++)
        weapons[i] = "none";

    weapons[6] = "0";
    weapons[7] = "0";
    weapons[8] = "0";
    weapons[9] = "0";
    weapons[10] = "0";
    weapons[11] = "0";
    weapons[12] = "0";
    weapons[13] = "0";
    weapons[14] = "0";
    weapons[16] = "0";
    weapons[17] = "0";
    weapons[20] = "0";

    weapon_list = p GetWeaponsList();
    firearm_count = 0;
    for (i = 0; i < weapon_list.size; i++)
    {
        current_weapon = weapon_list[i];

        if (current_weapon == "frag_grenade_zm")
            weapons[2] = current_weapon;
        else if (current_weapon == "zombie_cymbal_monkey")
        {
            weapons[3] = current_weapon;
            weapons[14] = p GetWeaponAmmoClip(current_weapon);
        }
        else if (current_weapon == "claymore_zm")
            weapons[4] = current_weapon;
        else if (current_weapon == "bowie_knife_zm" || current_weapon == "knife_zm")
            weapons[5] = current_weapon;
        else if (current_weapon == "zombie_bowie_flourish"
            || current_weapon == "zombie_knuckle_crack")
        {
            LogPrint("Savedata capture ignored transient melee weapon="
                + current_weapon + "\n");
            continue;
        }
        else if (current_weapon == "syrette_sp" || IsSubStr(current_weapon, "bottle"))
            continue;
        else if (savedata_is_attached_weapon(current_weapon, weapon_list))
        {
            LogPrint("Savedata capture excluded attached weapon=" + current_weapon
                + " from_primary_slots\n");
            continue;
        }
        else if (firearm_count < 3)
        {
            if (firearm_count == 0)
            {
                weapons[0] = current_weapon;
                weapons[6] = p GetWeaponAmmoClip(current_weapon);
                weapons[7] = p GetWeaponAmmoStock(current_weapon);
            }
            else if (firearm_count == 1)
            {
                weapons[1] = current_weapon;
                weapons[10] = p GetWeaponAmmoClip(current_weapon);
                weapons[11] = p GetWeaponAmmoStock(current_weapon);
            }
            else
            {
                weapons[15] = current_weapon;
                weapons[16] = p GetWeaponAmmoClip(current_weapon);
                weapons[17] = p GetWeaponAmmoStock(current_weapon);
            }
            firearm_count++;
        }
    }

    return weapons;
}

savedata_capture_perks(p)
{
    perks = [];
    for (i = 0; i < 4; i++)
        perks[i] = "none";

    perk_list = [];
    perk_list[0] = "specialty_armorvest";
    perk_list[1] = "specialty_fastreload";
    perk_list[2] = "specialty_rof";
    perk_list[3] = "specialty_quickrevive";
    perk_list[4] = "specialty_additionalprimaryweapon";

    perk_count = 0;
    for (i = 0; i < perk_list.size; i++)
    {
        if (p HasPerk(perk_list[i]) && perk_count < perks.size)
        {
            perks[perk_count] = perk_list[i];
            perk_count++;
        }
    }

    return perks;
}

    // -------------------------------------------------------------
    // SAVE IN MEMORY
    // -------------------------------------------------------------
savedata_capture_snapshot(p)
{
    if (!IsDefined(p))
        return [];

    map_name = GetDvar("mapname");
    if (!IsDefined(map_name) || map_name == "")
    {
        Print("Savedata: could not determine the current map name.");
        return [];
    }

    stats_row = savedata_capture_stats(p);
    stats = [];
    for (i = 0; i < 6; i++)
        stats[i] = stats_row[i];

    position = [];
    position[0] = stats_row[7];
    position[1] = stats_row[8];

    snapshot = [];
    snapshot[0] = stats;
    snapshot[1] = savedata_capture_perks(p);
    snapshot[2] = savedata_capture_weapons(p);
    snapshot[3] = position;
    snapshot[4] = map_name;
    snapshot[5] = stats_row[6];
    return snapshot;
}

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

    stats = savedata_capture_stats(p);
    origin = stats[7];
    angles = stats[8];
    position = "" + origin[0] + "," + origin[1] + "," + origin[2];
    direction = "" + angles[0] + "," + angles[1] + "," + angles[2];

    line = "LP|" + player_name + "|" + stats[0] + "|" + stats[1]
        + "|" + stats[2] + "|" + stats[3] + "|" + stats[4] + "|" + stats[5]
        + "|" + stats[6] + "|" + position + "|" + direction + "|" + map_name;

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

    armas_save = savedata_capture_weapons(p);

    line = "LW|" + player_name;
    for (i = 0; i < 6; i++)
        line = line + "|" + armas_save[i];
    line = line + "|" + armas_save[6] + "|" + armas_save[7]
        + "|" + armas_save[10] + "|" + armas_save[11]
        + "|" + armas_save[14]
        + "|" + armas_save[15] + "|" + armas_save[16] + "|" + armas_save[17];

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

    perks_save = savedata_capture_perks(p);

    line = "LPe|" + player_name;
    for (i = 0; i < perks_save.size; i++)
        line = line + "|" + perks_save[i];

    return fs_writeline(file, line);
}
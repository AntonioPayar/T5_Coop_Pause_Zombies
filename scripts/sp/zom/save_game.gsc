#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

savedata_telemetry(message)
{
    if (!IsDefined(level.save_load_telemetry)
        || level.save_load_telemetry != 1)
    {
        return;
    }

    LogPrint("Savedata telemetry: " + message + "\n");
}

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
    player_name = "unknown";
    if (IsDefined(p.savedataPlayerName) && p.savedataPlayerName != "")
        player_name = p.savedataPlayerName;
    else if (IsDefined(p.playername) && p.playername != "")
        player_name = p.playername;

    inventory_text = "";
    for (i = 0; i < weapon_list.size; i++)
    {
        if (i > 0)
            inventory_text = inventory_text + ",";
        inventory_text = inventory_text + weapon_list[i];
    }
    savedata_telemetry("capture inventory player=" + player_name
        + " count=" + weapon_list.size + " weapons=" + inventory_text);

    firearm_count = 0;
    for (i = 0; i < weapon_list.size; i++)
    {
        current_weapon = weapon_list[i];

        if (current_weapon == "frag_grenade_zm"
            || current_weapon == "sticky_grenade_zm"
            || current_weapon == "stielhandgranate")
        {
            if (current_weapon == "sticky_grenade_zm"
                || weapons[2] != "sticky_grenade_zm")
            {
                weapons[2] = current_weapon;
            }
            savedata_telemetry("capture classified player=" + player_name
                + " weapon=" + current_weapon + " slot=lethal");
        }
        else if (current_weapon == "zombie_cymbal_monkey"
            || current_weapon == "zombie_black_hole_bomb"
            || current_weapon == "zombie_nesting_dolls"
            || current_weapon == "zombie_quantum_bomb")
        {
            weapons[3] = current_weapon;
            weapons[14] = p GetWeaponAmmoClip(current_weapon);
            savedata_telemetry("capture classified player=" + player_name
                + " weapon=" + current_weapon + " slot=special_grenade clip="
                + weapons[14]);
        }
        else if (current_weapon == "claymore_zm"
            || current_weapon == "spikemore_zm"
            || current_weapon == "mine_bouncing_betty")
        {
            weapons[4] = current_weapon;
            savedata_telemetry("capture classified player=" + player_name
                + " weapon=" + current_weapon + " slot=mine");
        }
        else if (current_weapon == "bowie_knife_zm"
         || current_weapon == "knife_zm"
         || current_weapon == "sickle_knife_zm")
        {
            weapons[5] = current_weapon;
            savedata_telemetry("capture classified player=" + player_name
                + " weapon=" + current_weapon + " slot=melee");
        }
        else if (current_weapon == "equip_gasmask_zm"
            || current_weapon == "equip_hacker_zm")
        {
            savedata_telemetry("capture excluded Moon equipment player="
                + player_name + " weapon=" + current_weapon);
            continue;
        }
        else if (current_weapon == "zombie_bowie_flourish"
            || current_weapon == "zombie_sickle_flourish"
            || current_weapon == "zombie_knuckle_crack")
        {
            savedata_telemetry("capture ignored transient melee player="
                + player_name + " weapon=" + current_weapon);
            continue;
        }
        else if (current_weapon == "syrette_sp" || IsSubStr(current_weapon, "bottle"))
        {
            savedata_telemetry("capture ignored consumable player=" + player_name
                + " weapon=" + current_weapon);
            continue;
        }
        else if (savedata_is_attached_weapon(current_weapon, weapon_list))
        {
            savedata_telemetry("capture excluded attached weapon player="
                + player_name + " weapon=" + current_weapon);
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
            savedata_telemetry("capture classified player=" + player_name
                + " weapon=" + current_weapon + " slot=primary"
                + " primary_index=" + firearm_count);
            firearm_count++;
        }
        else
            savedata_telemetry("capture overflow player=" + player_name
                + " weapon=" + current_weapon + " primary_slots_full=yes");
    }

    savedata_telemetry("capture loadout player=" + player_name
        + " weapon1=" + weapons[0] + " ammo1=" + weapons[6] + "/" + weapons[7]
        + " weapon2=" + weapons[1] + " ammo2=" + weapons[10] + "/" + weapons[11]
        + " lethal=" + weapons[2] + " tactical=" + weapons[3]
        + " mine=" + weapons[4] + " melee=" + weapons[5]
        + " weapon3=" + weapons[15] + " ammo3=" + weapons[16] + "/" + weapons[17]);
    return weapons;
}

savedata_array_contains(list, value)
{
    if (!IsDefined(list))
        return false;

    for (i = 0; i < list.size; i++)
    {
        if (list[i] == value)
            return true;
    }

    return false;
}

savedata_capture_perks(p)
{
    perks = [];
    for (i = 0; i < 8; i++)
        perks[i] = "none";

    player_name = "unknown";
    if (IsDefined(p.savedataPlayerName) && p.savedataPlayerName != "")
        player_name = p.savedataPlayerName;
    else if (IsDefined(p.playername) && p.playername != "")
        player_name = p.playername;

    perk_list = [];
    perk_list[0] = "specialty_flakjacket";
    perk_list[1] = "specialty_deadshot";
    perk_list[2] = "specialty_longersprint";
    perk_list[3] = "specialty_armorvest";
    perk_list[4] = "specialty_fastreload";
    perk_list[5] = "specialty_rof";
    perk_list[6] = "specialty_quickrevive";
    perk_list[7] = "specialty_additionalprimaryweapon";

    // --------------------------------------------------------------------------
    // 1. Retain Previously Tracked Perks That Are Still Active (Preserving Order)
    // --------------------------------------------------------------------------
    ordered_perks = [];
    if (IsDefined(p.savedataPerkOrder))
    {
        for (i = 0; i < p.savedataPerkOrder.size; i++)
        {
            tracked_perk = p.savedataPerkOrder[i];
            if (IsDefined(tracked_perk)
                && tracked_perk != "none"
                && tracked_perk != ""
                && p HasPerk(tracked_perk)
                && !savedata_array_contains(ordered_perks, tracked_perk))
            {
                ordered_perks[ordered_perks.size] = tracked_perk;
            }
        }
    }

    // --------------------------------------------------------------------------
    // 2. Append Newly Acquired Perks In Detection Order
    // --------------------------------------------------------------------------
    for (i = 0; i < perk_list.size; i++)
    {
        perk_id = perk_list[i];
        has_perk = p HasPerk(perk_id);
        has_perk_text = "no";
        if (has_perk)
            has_perk_text = "yes";

        slot_available_text = "no";
        if (ordered_perks.size < perks.size)
            slot_available_text = "yes";

        savedata_telemetry("capture perk check player=" + player_name
            + " perk=" + perk_id + " has=" + has_perk_text
            + " slot_available=" + slot_available_text);

        if (has_perk
            && ordered_perks.size < perks.size
            && !savedata_array_contains(ordered_perks, perk_id))
        {
            ordered_perks[ordered_perks.size] = perk_id;
        }
    }

    p.savedataPerkOrder = ordered_perks;

    for (i = 0; i < ordered_perks.size && i < perks.size; i++)
        perks[i] = ordered_perks[i];

    perks_text = "";
    for (i = 0; i < perks.size; i++)
    {
        if (i > 0)
            perks_text = perks_text + ",";
        perks_text = perks_text + perks[i];
    }

    savedata_telemetry("capture perks player=" + player_name
        + " saved=" + perks_text);
    return perks;
}

savedata_capture_map_equipment(p, map_name)
{
    if (map_name != "zombie_moon")
        return "none";

    weapon_list = p GetWeaponsList();
    has_pes = false;
    has_hacker = false;
    for (i = 0; i < weapon_list.size; i++)
    {
        if (weapon_list[i] == "equip_gasmask_zm")
            has_pes = true;
        else if (weapon_list[i] == "equip_hacker_zm")
            has_hacker = true;
    }

    equipment = "none";
    if (has_hacker)
        equipment = "equip_hacker_zm";
    else if (has_pes)
        equipment = "equip_gasmask_zm";

    player_name = "unknown";
    if (IsDefined(p.savedataPlayerName) && p.savedataPlayerName != "")
        player_name = p.savedataPlayerName;
    else if (IsDefined(p.playername) && p.playername != "")
        player_name = p.playername;

    has_pes_text = "no";
    if (has_pes)
        has_pes_text = "yes";
    has_hacker_text = "no";
    if (has_hacker)
        has_hacker_text = "yes";
    savedata_telemetry("capture Moon equipment player=" + player_name
        + " saved=" + equipment
        + " has_pes=" + has_pes_text
        + " has_hacker=" + has_hacker_text);
    return equipment;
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
    snapshot[6] = savedata_capture_map_equipment(p, map_name);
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

save_map_equipment(p, file)
{
    if (!IsDefined(p) || !IsDefined(file))
        return false;

    player_name = p.savedataPlayerName;
    if (!IsDefined(player_name) || player_name == "")
        player_name = p.playername;
    if (!IsDefined(player_name) || player_name == "")
        player_name = "" + p GetGuid();

    map_name = GetDvar("mapname");
    if (!IsDefined(map_name) || map_name == "")
        return false;

    equipment = savedata_capture_map_equipment(p, map_name);
    line = "LM|" + player_name + "|" + map_name + "|" + equipment;
    return fs_writeline(file, line);
}
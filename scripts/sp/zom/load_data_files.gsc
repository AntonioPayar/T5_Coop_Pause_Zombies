#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

#include scripts\sp\zom\file_reader;


// ==============================================================================
//           PLAYER POSITION
// ==============================================================================
load_data_files(target_player_name, filename)
{
    if (!fs_testfile(filename))
        return [];

    file = fs_fopen(filename, "read");
    if (file == 0)
    {
        Print("Savedata: could not open " + filename + " for reading.");
        return [];
    }

    stats = [];
    perks = [];
    weapons = [];
    position = [];
    map_name = "";
    character_id = "";
    has_stats = false;
    has_perks = false;
    has_weapons = false;

    while (1)
    {
        line = fs_readline(file);
        if (!IsDefined(line))
            break;

        player_data = scripts\sp\zom\file_reader::parse_player_line(line);
        if (player_data.size >= 5 && player_data[0] == target_player_name)
        {
            stats = player_data[1];
            position = player_data[2];
            character_id = player_data[3];
            map_name = player_data[4];
            has_stats = true;
        }

        perks_data = scripts\sp\zom\file_reader::parse_perks_line(line);
        if (perks_data.size >= 2 && perks_data[0] == target_player_name)
        {
            perks = perks_data[1];
            has_perks = true;
        }

        weapons_data = scripts\sp\zom\file_reader::parse_weapons_line(line);
        if (weapons_data.size >= 2 && weapons_data[0] == target_player_name)
        {
            weapons = weapons_data[1];
            has_weapons = true;
        }
    }

    fs_fclose(file);

    if (!has_stats || !has_perks || !has_weapons)
        return [];

    savedata = [];
    savedata[0] = stats;
    savedata[1] = perks;
    savedata[2] = weapons;
    savedata[3] = position;
    savedata[4] = map_name;
    savedata[5] = character_id;

    return savedata;
}
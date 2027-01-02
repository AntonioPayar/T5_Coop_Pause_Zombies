#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;


// ==============================================================================
//          CACHEAR ARMAS
// ==============================================================================
parse_weapons_line(linea)
{
    datos = StrTok(linea, "|");
    if (datos.size == 0 || datos[0] != "LW")
        return [];

    armas = [];
    for (i = 0; i < 21; i++)
        armas[i] = "none";

    armas[20] = "0";
    armas[6] = "0";
    armas[7] = "0";
    armas[8] = "0";
    armas[9] = "0";
    armas[10] = "0";
    armas[11] = "0";
    armas[12] = "0";
    armas[13] = "0";
    armas[14] = "0";
    armas[16] = "0";
    armas[17] = "0";
    armas[18] = "0";
    armas[19] = "0";

    if (datos.size >= 22)
    {
        for (i = 0; i < 6; i++)
            armas[i] = datos[i + 2];

        armas[6] = datos[8];
        armas[7] = datos[9];
        armas[8] = datos[10];
        armas[9] = datos[11];
        armas[10] = datos[12];
        armas[11] = datos[13];
        armas[12] = datos[14];
        armas[13] = datos[15];
        armas[14] = datos[16];
        armas[15] = datos[17];
        armas[16] = datos[18];
        armas[17] = datos[19];
        armas[18] = datos[20];
        armas[19] = datos[21];
        armas[20] = "1";
    }
    else if (datos.size == 19)
    {
        for (i = 0; i < 6; i++)
            armas[i] = datos[i + 2];

        armas[6] = datos[8];
        armas[7] = datos[9];
        armas[10] = datos[11];
        armas[11] = datos[12];
        armas[14] = datos[14];
        armas[15] = datos[15];
        armas[16] = datos[16];
        armas[17] = datos[17];

        if (datos[10] != "0" || datos[13] != "0" || datos[18] != "0")
            scripts\sp\zom\save_game::savedata_telemetry(
                "LW legacy accessory totals cannot be split player=" + datos[1]
            );
    }
    else if (datos.size == 16)
    {
        for (i = 0; i < 6; i++)
            armas[i] = datos[i + 2];

        armas[6] = datos[8];
        armas[7] = datos[9];
        armas[10] = datos[10];
        armas[11] = datos[11];
        armas[14] = datos[12];
        armas[15] = datos[13];
        armas[16] = datos[14];
        armas[17] = datos[15];
    }
    else
    {
        Print("ERROR FORMATO ARMAS: Línea LW incompleta o de formato desconocido.");
        return [];
    }

    if (armas[0] == "0")
        armas[0] = "none";
    if (armas[1] == "0")
        armas[1] = "none";
    if (armas[15] == "0")
        armas[15] = "none";

    if (datos.size < 22)
        armas = savedata_normalize_legacy_attached_weapon(armas);

    numeric_indexes = [];
    numeric_indexes[0] = 6;
    numeric_indexes[1] = 7;
    numeric_indexes[2] = 8;
    numeric_indexes[3] = 9;
    numeric_indexes[4] = 10;
    numeric_indexes[5] = 11;
    numeric_indexes[6] = 12;
    numeric_indexes[7] = 13;
    numeric_indexes[8] = 14;
    numeric_indexes[9] = 16;
    numeric_indexes[10] = 17;
    numeric_indexes[11] = 18;
    numeric_indexes[12] = 19;

    for (i = 0; i < numeric_indexes.size; i++)
    {
        index = numeric_indexes[i];
        if (!IsDefined(armas[index]) || armas[index] == "none" || armas[index] == "")
            armas[index] = "0";
    }

    scripts\sp\zom\save_game::savedata_telemetry("LW parsed: player=" + datos[1]
        + " tokens=" + datos.size
        + " weapon1=" + armas[0]
        + " weapon2=" + armas[1]
        + " weapon3=" + armas[15]
        + " clip3=" + armas[16]
        + " stock3=" + armas[17]);

    resultado = [];
    resultado[0] = datos[1];
    resultado[1] = armas;
    return resultado;
}

savedata_normalize_legacy_attached_weapon(armas)
{
    if (armas[0] != "none" && armas[1] != "none")
    {
        first_alt = "none";
        second_alt = "none";
        if (armas[0] != "")
            first_alt = weaponAltWeaponName(armas[0]);
        if (armas[1] != "")
            second_alt = weaponAltWeaponName(armas[1]);

        if (IsDefined(first_alt) && first_alt == armas[1])
        {
            alt_clip = armas[10];
            alt_stock = armas[11];
            weapon_3 = armas[15];
            clip_3 = armas[16];
            stock_3 = armas[17];

            armas[1] = weapon_3;
            armas[10] = clip_3;
            armas[11] = stock_3;
            armas[8] = alt_clip;
            armas[9] = alt_stock;
            armas[12] = "0";
            armas[13] = "0";
            armas[15] = "none";
            armas[16] = "0";
            armas[17] = "0";
            armas[20] = "1";
        }
        else if (IsDefined(second_alt) && second_alt == armas[0])
        {
            alt_clip = armas[6];
            alt_stock = armas[7];
            weapon_3 = armas[15];
            clip_3 = armas[16];
            stock_3 = armas[17];

            armas[0] = armas[1];
            armas[6] = armas[10];
            armas[7] = armas[11];
            armas[8] = alt_clip;
            armas[9] = alt_stock;
            armas[1] = weapon_3;
            armas[10] = clip_3;
            armas[11] = stock_3;
            armas[12] = "0";
            armas[13] = "0";
            armas[15] = "none";
            armas[16] = "0";
            armas[17] = "0";
            armas[20] = "1";
        }
    }

    if (armas[15] != "none")
    {
        first_alt = "none";
        second_alt = "none";
        if (armas[0] != "none" && armas[0] != "")
            first_alt = weaponAltWeaponName(armas[0]);
        if (armas[1] != "none" && armas[1] != "")
            second_alt = weaponAltWeaponName(armas[1]);

        if (IsDefined(first_alt) && first_alt == armas[15])
        {
            armas[8] = armas[16];
            armas[9] = armas[17];
            armas[15] = "none";
            armas[16] = "0";
            armas[17] = "0";
            armas[20] = "1";
        }
        else if (IsDefined(second_alt) && second_alt == armas[15])
        {
            armas[12] = armas[16];
            armas[13] = armas[17];
            armas[15] = "none";
            armas[16] = "0";
            armas[17] = "0";
            armas[20] = "1";
        }
    }

    return armas;
}

init_weapons_cache()
{
    init_weapons_cache_from_file("load_weapons.txt");
}

init_weapons_cache_from_file(path)
{
    level.cache_nombres = []; 
    level.cache_datos = [];   

    if (!fs_testfile(path))
    {
        Print("Cache Weapons: file not found: " + path);
        return;
    }

    f = fs_fopen(path, "read");
    if (f == 0)
    {
        Print("Cache Weapons: could not open " + path);
        return;
    }

    Print("Abriendo archivo de armas...");
    
    while(1)
    {
        linea = fs_readline(f);
        if( !IsDefined(linea) ) break; 

        datos_armas = parse_weapons_line(linea);
        if (datos_armas.size >= 2)
        {
            index = level.cache_nombres.size;
            level.cache_nombres[index] = datos_armas[0];
            level.cache_datos[index] = datos_armas[1];
            
            scripts\sp\zom\save_game::savedata_telemetry(
                "LW cache loaded player=" + datos_armas[0]
            );
        }
    }
    fs_fclose(f);
}

// ==============================================================================
//          CACHEAR PERKS
// ==============================================================================
parse_perks_line(linea)
{
    datos = StrTok(linea, "|");
    if (datos.size == 0 || datos[0] != "LPe")
        return [];

    if (datos.size < 6)
    {
        Print("ERROR FORMATO PERKS: Línea LPe incompleta.");
        return [];
    }

    perks = [];
    for (i = 0; i < 8; i++)
    {
        token_index = i + 2;
        if (token_index < datos.size && IsDefined(datos[token_index]) && datos[token_index] != "")
            perks[i] = datos[token_index];
        else
            perks[i] = "none";
    }

    resultado = [];
    resultado[0] = datos[1];
    resultado[1] = perks;
    return resultado;
}

parse_map_equipment_line(linea)
{
    datos = StrTok(linea, "|");
    if (datos.size == 0 || datos[0] != "LM")
        return [];

    if (datos.size != 4)
    {
        Print("ERROR FORMATO MOON EQUIPMENT: Línea LM incompleta.");
        return [];
    }

    if (datos[3] != "none"
        && datos[3] != "equip_gasmask_zm"
        && datos[3] != "equip_hacker_zm")
    {
        Print("ERROR FORMATO MOON EQUIPMENT: Objeto no reconocido.");
        return [];
    }

    if (datos[3] != "none" && datos[2] != "zombie_moon")
    {
        Print("ERROR FORMATO MOON EQUIPMENT: Objeto Moon guardado para otro mapa.");
        return [];
    }

    resultado = [];
    resultado[0] = datos[1];
    resultado[1] = datos[2];
    resultado[2] = datos[3];
    return resultado;
}

init_perks_cache()
{
    init_perks_cache_from_file("load_perks.txt");
}

init_perks_cache_from_file(path)
{
    level.cache_perks_nombres = []; 
    level.cache_perks_datos = [];   

    if( !fs_testfile(path) ) 
    {
        Print(" Cache Perks: Archivo no encontrado.");
        return;
    }

    f = fs_fopen(path, "read");
    if (f == 0)
    {
        Print("Cache Perks: could not open " + path);
        return;
    }
    
    while(1)
    {
        linea = fs_readline(f);
        if( !IsDefined(linea) ) break; 

        datos_perks = parse_perks_line(linea);
        if (datos_perks.size >= 2)
        {
            index = level.cache_perks_nombres.size;
            level.cache_perks_nombres[index] = datos_perks[0];
            level.cache_perks_datos[index] = datos_perks[1];
            
            scripts\sp\zom\save_game::savedata_telemetry(
                "LPe cache loaded player=" + datos_perks[0]
            );
        }
    }
    fs_fclose(f);
}

// Convierte "100,200,50" -> Vector(100, 200, 50)
StringToVector( string_limpio )
{
    tokens = StrTok( string_limpio, "," );
    if( tokens.size >= 3 )
    {
        return ( float(tokens[0]), float(tokens[1]), float(tokens[2]) );
    }
    return (0, 0, 0);
}

// ==============================================================================
//          CACHEAR JUGADORES 
// ==============================================================================
parse_player_line(linea)
{
    datos = StrTok(linea, "|");
    if (datos.size == 0 || datos[0] != "LP")
        return [];

    if (datos.size < 11)
    {
        Print("ERROR FORMATO JUGADOR: Línea LP incompleta.");
        return [];
    }

    stats = [];
    stats[0] = int(datos[2]);
    stats[1] = int(datos[3]);
    stats[2] = int(datos[4]);
    stats[3] = int(datos[5]);
    stats[4] = int(datos[6]);
    stats[5] = int(datos[7]);

    pos_data = [];
    if (datos[9] != "none" && datos[10] != "none"
        && datos[9] != "" && datos[10] != "")
    {
        pos_data[0] = StringToVector(datos[9]);
        pos_data[1] = StringToVector(datos[10]);
    }

    resultado = [];
    resultado[0] = datos[1];
    resultado[1] = stats;
    resultado[2] = pos_data;
    resultado[3] = datos[8];
    if (datos.size >= 12)
        resultado[4] = datos[11];
    return resultado;
}

init_players_cache()
{
    init_players_cache_from_file("load_players.txt");
}

init_players_cache_from_file(path)
{
    level.cache_play_nombres = [];
    level.cache_play_stats   = []; 
    level.cache_play_pos     = []; 

    if( !fs_testfile(path) ) return;

    f = fs_fopen(path, "read");
    if (f == 0)
    {
        Print("Cache Players: could not open " + path);
        return;
    }
    
    while(1)
    {
        linea = fs_readline(f);
        if( !IsDefined(linea) ) break; 

        datos_jugador = parse_player_line(linea);
        if (datos_jugador.size >= 4)
        {
            index = level.cache_play_nombres.size;
            level.cache_play_nombres[index] = datos_jugador[0];
            level.cache_play_stats[index] = datos_jugador[1];
            level.cache_play_pos[index] = datos_jugador[2];
            scripts\sp\zom\save_game::savedata_telemetry(
                "LP cache loaded player=" + datos_jugador[0]
            );
        }
    }
    fs_fclose(f);
}
#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

#include scripts\sp\zom\lector_files;

// ==============================================================================
//           ARMAS
// ==============================================================================
get_weapons_kino( target_player_name )
{
    // Array por defecto (M1911)
    armas_default = [];
    for(i=0; i<14; i++){
		armas_default[i] = "";
	} 
    armas_default[0] = "m1911_zm"; 
    armas_default[6] = "8"; 
	armas_default[7] = "32";

    // Lazy loading: Si no se ha creado la cache, la creamos ahora
    if( !IsDefined(level.cache_nombres) )
    {
        scripts\sp\zom\lector_files::init_weapons_cache();
    }

    // Recorremos la lista de NOMBRES
    size = level.cache_nombres.size;
    for( i=0; i < size; i++ )
    {
        // Si encontramos el nombre en la posición 'i'
        if( level.cache_nombres[i] == target_player_name )
        {
            // Devolvemos los datos cargados e introducidos en la variables 
            // global correspondiente al jugador
            return level.cache_datos[i];
        }
    }

    Print("No hay armas guardadas para: " + target_player_name);
    // Enviamos armas_default si no se ha cargado correctamente
    return armas_default;
}

// ==============================================================================
//          PERKS
// ==============================================================================
get_perks_kino( target_player_name )
{
    // Lazy Loading: Si no se ha cargado la caché, hazlo ahora
    if( !IsDefined(level.cache_perks_nombres) )
    {
        scripts\sp\zom\lector_files::init_perks_cache();
    }

    // Buscamos en la lista de NOMBRES DE PERKS
    size = level.cache_perks_nombres.size;
    for( i=0; i < size; i++ )
    {
        if( level.cache_perks_nombres[i] == target_player_name )
        {
            return level.cache_perks_datos[i]; // Retorna array ["jugg", "speed", "none", "none"]
        }
    }

    // Si no tiene perks guardados, retornamos array vacío o con "none"
    return [];
}

// ==============================================================================
//           ESTADISTICAS
// ==============================================================================
get_stats_kino( target_player_name )
{
    if( !IsDefined(level.cache_play_nombres) ){
        scripts\sp\zom\lector_files::init_players_cache();
    }

    size = level.cache_play_nombres.size;
    for( i=0; i < size; i++ )
    {
        if( level.cache_play_nombres[i] == target_player_name )
        {
            // Retorna array: [Total, Dinero, Kills, Downs, Heads, Revives]
            return level.cache_play_stats[i];
        }
    }
    
    // Retorno por defecto si no existe (todo a 0)
    // [Total, Dinero, Kills, Downs, HS, Revs]
    return []; // Opcional: llenar con ceros si prefieres
}

// ==============================================================================
//           POSICION PLAYER
// ==============================================================================
get_position_kino( target_player_name )
{
    if( !IsDefined(level.cache_play_nombres) ) init_players_cache();

    size = level.cache_play_nombres.size;
    for( i=0; i < size; i++ )
    {
        if( level.cache_play_nombres[i] == target_player_name )
        {
            // Retorna array: [VectorOrigen, VectorAngulo]
            return level.cache_play_pos[i];
        }
    }

    // Retorno por defecto (Spawn inicial o 0,0,0)
    return [];
}

get_player_savedata_kino(target_player_name, filename)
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
    has_stats = false;
    has_perks = false;
    has_weapons = false;

    while (1)
    {
        line = fs_readline(file);
        if (!IsDefined(line))
            break;

        player_data = scripts\sp\zom\lector_files::parse_player_line(line);
        if (player_data.size >= 4 && player_data[0] == target_player_name)
        {
            stats = player_data[1];
            position = player_data[2];
            has_stats = true;
        }

        perks_data = scripts\sp\zom\lector_files::parse_perks_line(line);
        if (perks_data.size >= 2 && perks_data[0] == target_player_name)
        {
            perks = perks_data[1];
            has_perks = true;
        }

        weapons_data = scripts\sp\zom\lector_files::parse_weapons_line(line);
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

    return savedata;
}
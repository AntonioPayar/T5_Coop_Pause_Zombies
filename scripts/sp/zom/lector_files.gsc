#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

get_save_game_name()
{
    // 1. Definimos el archivo (Asegúrate que en Python se llame igual)
    filename = "name_save_game.txt"; 
    
    // Texto por defecto si falla la lectura
    texto_final = "No Save Found"; 

    if( fs_testfile(filename) )
    {
        f = fs_fopen(filename, "read");
        
        if( IsDefined(f) && f != 0 )
        {
            // Leemos la línea bruta: "LI|1_Players_2026-02-01_Round_5"
            raw_line = fs_readline(f);
            fs_fclose(f);

            // 2. PROCESAMIENTO (Quitar el "LI|")
            // StrTok divide el texto usando el separador "|"
            tokens = StrTok(raw_line, "|");

            // Verificamos si tiene el formato correcto (LI + Texto)
            if( tokens.size >= 2 && tokens[0] == "LI" )
            {
                // tokens[0] es "LI"
                // tokens[1] es "1_Players_2026-02-01_Round_5"
                texto_final = tokens[1]; 
            }
            else if( IsDefined(raw_line) && raw_line != "" )
            {
                // Si por alguna razón no tiene prefijo pero tiene texto, lo mostramos tal cual
                texto_final = raw_line;
            }
        }
    }
    
    return texto_final;
}

// ==============================================================================
//          CACHEAR ARMAS
// ==============================================================================
parse_weapons_line(linea)
{
    datos = StrTok(linea, "|");
    if (datos.size == 0 || datos[0] != "LW")
        return [];

    if (datos.size < 16)
    {
        Print("ERROR FORMATO ARMAS: Línea LW incompleta.");
        return [];
    }

    armas = [];
    for (i = 0; i < 14; i++)
        armas[i] = datos[i + 2];

    resultado = [];
    resultado[0] = datos[1];
    resultado[1] = armas;
    return resultado;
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
            
            LogPrint("LW -> "+datos_armas[0]+" \n");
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
    for (i = 0; i < 4; i++)
        perks[i] = datos[i + 2];

    resultado = [];
    resultado[0] = datos[1];
    resultado[1] = perks;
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
            
            LogPrint("LPe -> "+datos_perks[0]+" \n");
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
    pos_data[0] = StringToVector(datos[9]);
    pos_data[1] = StringToVector(datos[10]);

    resultado = [];
    resultado[0] = datos[1];
    resultado[1] = stats;
    resultado[2] = pos_data;
    resultado[3] = datos[8];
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
            LogPrint("LP -> "+datos_jugador[0]+" \n");
        }
    }
    fs_fclose(f);
}


// ==============================================================================
//          CACHEAR PERSONAJES POR JUGADOR 
// ==============================================================================
set_personajes()
{
    string_nombres = "";
    string_chars = "";

    path = "load_players.txt";
    if( !fs_testfile(path) ) return;

    f = fs_fopen(path, "read");
    if (f == 0)
    {
        Print("Cache Players: could not open " + path);
        return;
    }

    nombre = "";
    character = "";
    
    while(1)
    {
        linea = fs_readline(f);
        if( !IsDefined(linea) ) break; 

        datos = StrTok(linea, "|");

        // Validamos que tenga tamaño suficiente (LP + 8 datos hasta character = 9 elementos mínimo)
        if( datos.size >= 9 && datos[0] == "LP" )
        {
            nombre = datos[1];
            character = datos[8]; 

            // ---------------------------------------------------------
            // LÓGICA DE CONCATENACIÓN (CSV SIN ESPACIOS)
            // ---------------------------------------------------------
            
            // Si el string NO está vacío, significa que ya hay un jugador antes.
            // Añadimos la coma separadora antes de meter el nuevo.
            if( string_nombres != "" )
            {
                string_nombres = string_nombres + ",";
                string_chars   = string_chars + ",";
            }

            // Añadimos el dato actual
            string_nombres = string_nombres + nombre;
            string_chars   = string_chars + character;
        }
    }
    fs_fclose(f);

    // 2. Guardamos en DVARs
    // Resultado ej: "Son_of_Odin,Manolo,Paco"
    SetDvar( "nombre_jugadores", string_nombres );
    SetDvar( "personaje_jugador", string_chars );
    LogPrint("LCharacter -> "+nombre+" \n");
}
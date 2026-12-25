#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

#include scripts\sp\perks_jugadores;

dar_perks(lista_perks)
{
    // -------------------------------------------------------------
    // FASE 1: EXCEPCIÓN PRE-ELECTRICIDAD (SOLO REVIVE)
    // -------------------------------------------------------------
    jugadores = GetPlayers();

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
                    self maps\_zombiemode_perks::give_perk( "specialty_quickrevive", false );
                    wait 0.25; 
                }
            }
        }
    }

    // -------------------------------------------------------------
    // FASE 2: BLOQUEO DE ELECTRICIDAD
    // -------------------------------------------------------------
    
    // Aquí el script se CONGELA hasta que alguien active la corriente
    flag_wait( "power_on" );

    // Esperamos a que las máquinas hagan la animación de encendido
    wait 3;

    // -------------------------------------------------------------
    // FASE 3: RESTO DE PERKS
    // -------------------------------------------------------------
    for( i = 0; i < lista_perks.size; i++ )
    {
        perk_a_dar = lista_perks[i];

        if ( perk_a_dar != "none" && perk_a_dar != "" )
        {
            // CRÍTICO: Este 'if' evita duplicados.
            if ( !self HasPerk( perk_a_dar ) )
            {
                self maps\_zombiemode_perks::give_perk( perk_a_dar, false );
                wait 0.25;
            }
        }
    }
}
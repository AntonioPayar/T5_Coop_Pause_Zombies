#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

#include maps\_zombiemode_claymore;

// ==============================================================================
// FUNCIÓN HELPER
// ==============================================================================
savedata_give_weapon_with_ammunition( arma, clip, stock )
{
    if( arma != "none" && arma != "" )
    {
        // A. Dar el arma (con o sin camuflaje PaP)
        if( savedata_is_upgraded_weapon( arma ) ){
            opts_1 = self savedata_get_pap_opts( arma );
            self GiveWeapon( arma, 0, opts_1 );
        }else{
            self GiveWeapon( arma );
        }

        // B. Aplicar Munición
        if( IsDefined(clip) && IsDefined(stock) && int(clip) >= 0 )
        {
            self SetWeaponAmmoClip( arma, int(clip) );
            self SetWeaponAmmoStock( arma, int(stock) );
        }
        else
        {
            self GiveMaxAmmo( arma ); // Fallback: Llenar si no hay datos
        }
    }
}

savedata_give_weapons( lista_armas )
{
    // 1. Limpiar inventario
    self TakeAllWeapons();

    // ---------------------------------------------
    // A. DESEMPAQUETAR DATOS (Indices 0-13)
    // ---------------------------------------------
    
    // Armas básicas y equipo
    arma_primaria_1 = lista_armas[0];
    arma_primaria_2 = lista_armas[1];
    granada_letal   = lista_armas[2];
    granada_tactica = lista_armas[3];
    mina_trampa     = lista_armas[4];
    cuchillo_melee  = lista_armas[5];

    // Munición Armas 1 y 2
    clip_1 = int(lista_armas[6]); 
    stock_1 = int(lista_armas[7]);
    clip_2 = int(lista_armas[8]); 
    stock_2 = int(lista_armas[9]);
    ammo_monos = int(lista_armas[10]);

    // 1. Cuchillo (Siempre primero)
    self GiveWeapon( cuchillo_melee );
    wait 0.1;

    // 2. Arma 1
    if( arma_primaria_1 != "none" && arma_primaria_1 != "" )
    {
        savedata_give_weapon_with_ammunition( arma_primaria_1, clip_1, stock_1 );
    }

    // 3. Arma 2
    if( arma_primaria_2 != "none" && arma_primaria_2 != "" )
    {
        savedata_give_weapon_with_ammunition( arma_primaria_2, clip_2, stock_2 );
    }

    // --- GESTIÓN DE MANOS ---
    
    // Hacemos el cambio de armas para que la animación quede bien
    if( arma_primaria_1 != "none" ) 
    {
        self SwitchToWeapon( arma_primaria_1 );
        
        if( arma_primaria_2 != "none" )
        {
            wait 1;
            self SwitchToWeapon( arma_primaria_2 );
        }

        // Volvemos a la principal
        wait 1;
        self SwitchToWeapon( arma_primaria_1 );
        
    }

    // --- EQUIPAMIENTO ---
    // Granadas
    if( granada_letal != "none" )
    {
        self GiveWeapon( granada_letal );
        self SetWeaponAmmoClip( granada_letal, 2 ); 
    }

    // Monos
    if( granada_tactica == "zombie_cymbal_monkey" )
    {
        self maps\_zombiemode_weap_cymbal_monkey::player_give_cymbal_monkey();
        if( IsDefined(ammo_monos) && int(ammo_monos) >= 0 )
        {
            self SetWeaponAmmoClip( "zombie_cymbal_monkey", int(ammo_monos) );
        }
    }

    // Claymores
    if( mina_trampa == "claymore_zm" )
    {
        self maps\_zombiemode_claymore::claymore_setup();
    }
}

savedata_give_third_weapon( lista_armas )
{
    // --- DESEMPAQUETADO ---
    arma_3  = undefined;
    clip_3  = undefined;
    stock_3 = undefined;

    if ( lista_armas.size > 11 )
    {
        arma_3 = lista_armas[11];
        if ( lista_armas.size > 13 )
        {
            clip_3 = int(lista_armas[12]);
            stock_3 = int(lista_armas[13]);
        }
    }

    // --- ENTREGA ---
    if( IsDefined(arma_3) && arma_3 != "none" && arma_3 != "" )
    {
        // Doble seguridad: Solo damos el arma si el paso anterior le dio el Perk
        if( self HasPerk( "specialty_additionalprimaryweapon" ) )
        {
            savedata_give_weapon_with_ammunition( arma_3, clip_3, stock_3 );
            
            // Animación: Sacar el arma para que se vea
            self SwitchToWeapon( arma_3 );
        }
    }
}

// Genera las opciones visuales (Camuflaje PaP + Miras aleatorias)
savedata_get_pap_opts( weapon )
{
    if( !IsDefined( self.pap_opts ) ) self.pap_opts = [];
    if( IsDefined( self.pap_opts[weapon] ) ) return self.pap_opts[weapon];

    // Índice 15 es el camuflaje Pack-a-Punch estándar de BO1
    camo_index = 15; 
    
    // Aleatorizamos la mira (Lente, dibujo y color)
    lens_index = RandomInt( 6 );
    reticle_index = RandomInt( 20 );
    reticle_color_index = RandomInt( 6 );

    // Calculamos el código mágico
    self.pap_opts[weapon] = self CalcWeaponOptions( camo_index, lens_index, reticle_index, reticle_color_index );
    
    return self.pap_opts[weapon];
}

savedata_is_upgraded_weapon( nombre_arma )
{
    // 1. Protección por si el nombre viene vacío
    if ( !IsDefined( nombre_arma ) ) 
        return false;

    // 2. Comprobar si contiene "upgraded"
    // IsSubStr( Texto_Completo, Texto_A_Buscar )
    if ( IsSubStr( nombre_arma, "upgraded" ) )
    {
        return true;
    }

    return false;
}
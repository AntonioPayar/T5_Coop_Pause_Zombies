#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;

#include maps\_zombiemode_claymore;

savedata_log_weapon_inventory(stage)
{
    player_name = "unknown";
    if (IsDefined(self.savedataPlayerName) && self.savedataPlayerName != "")
        player_name = self.savedataPlayerName;
    else if (IsDefined(self.playername) && self.playername != "")
        player_name = self.playername;

    weapon_list = self GetWeaponsList();
    weapon_names = "";
    for (i = 0; i < weapon_list.size; i++)
    {
        if (i > 0)
            weapon_names = weapon_names + ",";
        weapon_names = weapon_names + weapon_list[i];
    }

    LogPrint("Savedata inventory stage=" + stage
        + " player=" + player_name
        + " count=" + weapon_list.size
        + " weapons=" + weapon_names + "\n");
}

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
    self savedata_log_weapon_inventory("before_take_all");

    // 1. Limpiar inventario
    self TakeAllWeapons();
    self savedata_log_weapon_inventory("after_take_all");

    // ---------------------------------------------
    // A. DESEMPAQUETAR DATOS
    // ---------------------------------------------
    
    // Armas básicas y equipo
    arma_primaria_1 = lista_armas[0];
    arma_primaria_2 = lista_armas[1];
    granada_letal   = lista_armas[2];
    granada_tactica = lista_armas[3];
    mina_trampa     = lista_armas[4];
    cuchillo_melee  = lista_armas[5];

    // Munición normal y monos
    clip_1 = int(lista_armas[6]);
    stock_1 = int(lista_armas[7]);
    clip_2 = int(lista_armas[10]);
    stock_2 = int(lista_armas[11]);
    ammo_monos = int(lista_armas[14]);

    // 1. Cuchillo (Siempre primero)
    self GiveWeapon( cuchillo_melee );
    wait 0.1;

    // 2. Arma 1
    if( arma_primaria_1 != "none" && arma_primaria_1 != "" )
    {
        savedata_give_weapon_with_ammunition(
            arma_primaria_1, clip_1, stock_1
        );
    }

    // 3. Arma 2
    if( arma_primaria_2 != "none" && arma_primaria_2 != "" )
    {
        savedata_give_weapon_with_ammunition(
            arma_primaria_2, clip_2, stock_2
        );
    }

    if( arma_primaria_1 != "none" && arma_primaria_1 != "" )
    {
        self SetWeaponAmmoClip( arma_primaria_1, clip_1 );
        self SetWeaponAmmoStock( arma_primaria_1, stock_1 );
    }
    if( arma_primaria_2 != "none" && arma_primaria_2 != "" )
    {
        self SetWeaponAmmoClip( arma_primaria_2, clip_2 );
        self SetWeaponAmmoStock( arma_primaria_2, stock_2 );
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

    self savedata_log_weapon_inventory("after_primary_weapons");
}

savedata_give_third_weapon( lista_armas )
{
    // --- DESEMPAQUETADO ---
    arma_3  = "none";
    clip_3  = "0";
    stock_3 = "0";

    if ( lista_armas.size > 15 )
    {
        arma_3 = lista_armas[15];
        clip_3 = int(lista_armas[16]);
        stock_3 = int(lista_armas[17]);
    }

    player_name = "unknown";
    if (IsDefined(self.savedataPlayerName) && self.savedataPlayerName != "")
        player_name = self.savedataPlayerName;
    else if (IsDefined(self.playername) && self.playername != "")
        player_name = self.playername;

    additional_perk = "no";
    if (self HasPerk("specialty_additionalprimaryweapon"))
        additional_perk = "yes";

    LogPrint("Savedata third weapon request: player=" + player_name
        + " array_size=" + lista_armas.size
        + " weapon=" + arma_3
        + " clip=" + clip_3
        + " stock=" + stock_3
        + " additionalprimaryweapon=" + additional_perk + "\n");
    self savedata_log_weapon_inventory("before_third_weapon");

    // --- ENTREGA ---
    if( arma_3 != "none" && arma_3 != "" )
    {
        LogPrint("Savedata third weapon give_start: player=" + player_name
            + " weapon=" + arma_3 + "\n");
        savedata_give_weapon_with_ammunition(
            arma_3, clip_3, stock_3
        );

        // Animación: Sacar el arma para que se vea
        self SwitchToWeapon( arma_3 );

        wait 0.1;
        weapon_list = self GetWeaponsList();
        found = false;
        for (i = 0; i < weapon_list.size; i++)
        {
            if (weapon_list[i] == arma_3)
                found = true;
        }

        if (found)
        {
            actual_clip = self GetWeaponAmmoClip(arma_3);
            actual_stock = self GetWeaponAmmoStock(arma_3);
            LogPrint("Savedata third weapon result: player=" + player_name
                + " weapon=" + arma_3
                + " present=yes"
                + " clip=" + actual_clip
                + " stock=" + actual_stock + "\n");
        }
        else
        {
            LogPrint("Savedata third weapon result: player=" + player_name
                + " weapon=" + arma_3
                + " present=no\n");
        }

        self savedata_log_weapon_inventory("after_third_weapon");
    }
    else
    {
        LogPrint("Savedata third weapon skipped: player=" + player_name
            + " reason=no_saved_third_weapon\n");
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
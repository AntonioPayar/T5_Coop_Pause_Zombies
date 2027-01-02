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

    scripts\sp\zom\save_game::savedata_telemetry("inventory stage=" + stage
        + " player=" + player_name
        + " count=" + weapon_list.size
        + " weapons=" + weapon_names);
}

savedata_log_weapon_status(stage, weapon)
{
    weapon_list = self GetWeaponsList();
    found = false;
    for (i = 0; i < weapon_list.size; i++)
    {
        if (weapon_list[i] == weapon)
            found = true;
    }

    clip = "n/a";
    stock = "n/a";
    found_text = "no";
    if (found)
    {
        found_text = "yes";
        clip = self GetWeaponAmmoClip(weapon);
        stock = self GetWeaponAmmoStock(weapon);
    }

    player_name = "unknown";
    if (IsDefined(self.savedataPlayerName) && self.savedataPlayerName != "")
        player_name = self.savedataPlayerName;
    else if (IsDefined(self.playername) && self.playername != "")
        player_name = self.playername;

    scripts\sp\zom\save_game::savedata_telemetry("weapon status stage=" + stage
        + " player=" + player_name
        + " weapon=" + weapon
        + " present=" + found_text
        + " clip=" + clip
        + " stock=" + stock);
}

savedata_enforce_sticky_only()
{
    self endon("disconnect");
    level endon("end_game");
    level endon("intermission");

    if (IsDefined(self.savedataStickyCleanupActive)
        && self.savedataStickyCleanupActive)
    {
        return;
    }

    self.savedataStickyCleanupActive = true;
    scripts\sp\zom\save_game::savedata_telemetry(
        "sticky cleanup started player=" + self.playername + " duration_seconds=20"
    );

    for (i = 0; i < 80; i++)
    {
        weapon_list = self GetWeaponsList();
        has_sticky = false;
        has_frag = false;
        for (j = 0; j < weapon_list.size; j++)
        {
            if (weapon_list[j] == "sticky_grenade_zm")
                has_sticky = true;
            else if (weapon_list[j] == "frag_grenade_zm")
                has_frag = true;
        }

        if (has_sticky && has_frag)
        {
            self savedata_log_weapon_status("before_delayed_frag_cleanup",
                "frag_grenade_zm");
            self TakeWeapon("frag_grenade_zm");
            self savedata_log_weapon_status("after_delayed_frag_cleanup",
                "frag_grenade_zm");
        }

        wait 0.25;
    }

    self.savedataStickyCleanupActive = false;
    scripts\sp\zom\save_game::savedata_telemetry(
        "sticky cleanup complete player=" + self.playername
    );
}

// ==============================================================================
// FUNCIÓN HELPER
// ==============================================================================
savedata_give_weapon_with_ammunition( arma, clip, stock )
{
    if( arma != "none" && arma != "" )
    {
        self savedata_log_weapon_status("before_give", arma);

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

        self savedata_log_weapon_status("after_give_and_ammo", arma);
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
    scripts\sp\zom\save_game::savedata_telemetry(
        "restore loadout request player=" + self.playername
        + " weapon1=" + arma_primaria_1 + " ammo1=" + clip_1 + "/" + stock_1
        + " weapon2=" + arma_primaria_2 + " ammo2=" + clip_2 + "/" + stock_2
        + " lethal=" + granada_letal + " tactical=" + granada_tactica
        + " mine=" + mina_trampa + " melee=" + cuchillo_melee
        + " monkey_ammo=" + ammo_monos
    );

    // 1. Cuchillo (Siempre primero)
    if (!IsDefined(cuchillo_melee) || cuchillo_melee == "none" || cuchillo_melee == "")
        cuchillo_melee = "knife_zm";

    self savedata_log_weapon_status("before_melee_give", cuchillo_melee);
    self GiveWeapon(cuchillo_melee);
    self set_player_melee_weapon(cuchillo_melee);
    self savedata_log_weapon_status("after_melee_give", cuchillo_melee);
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
    if (granada_letal != "none" && granada_letal != "")
    {
        self savedata_log_weapon_status("before_lethal_give", granada_letal);

        prev_lethal = self get_player_lethal_grenade();
        if (IsDefined(prev_lethal) && prev_lethal != "" && prev_lethal != granada_letal)
            self TakeWeapon(prev_lethal);

        if (granada_letal == "sticky_grenade_zm")
        {
            self savedata_log_weapon_status("before_clear_frag_for_sticky", "frag_grenade_zm");
            self TakeWeapon("frag_grenade_zm");
            self savedata_log_weapon_status("after_clear_frag_for_sticky", "frag_grenade_zm");
        }

        self set_player_lethal_grenade(granada_letal);
        self GiveWeapon(granada_letal);

        if (granada_letal == "sticky_grenade_zm")
        {
            self GiveMaxAmmo(granada_letal);
            self thread savedata_enforce_sticky_only();
        }
        else
        {
            self SetWeaponAmmoClip(granada_letal, 2);
        }

        self savedata_log_weapon_status("after_lethal_give", granada_letal);
    }

    // Granadas especiales del mapa
    if (granada_tactica == "zombie_cymbal_monkey"
        || granada_tactica == "zombie_black_hole_bomb"
        || granada_tactica == "zombie_nesting_dolls"
        || granada_tactica == "zombie_quantum_bomb")
    {
        self savedata_log_weapon_status("before_tactical_give", granada_tactica);

        give_func = undefined;
        
        if ( granada_tactica == "zombie_cymbal_monkey" )
            give_func = getFunction( "maps/_zombiemode_weap_cymbal_monkey", "player_give_cymbal_monkey" );
        else if ( granada_tactica == "zombie_black_hole_bomb" )
            give_func = getFunction( "maps/_zombiemode_weap_black_hole_bomb", "player_give_black_hole_bomb" );
        else if ( granada_tactica == "zombie_nesting_dolls" )
            give_func = getFunction( "maps/_zombiemode_weap_nesting_dolls", "player_give_nesting_dolls" );
        else if ( granada_tactica == "zombie_quantum_bomb" )
            give_func = getFunction( "maps/_zombiemode_weap_quantum_bomb", "player_give_quantum_bomb" );

        if ( IsDefined( give_func ) ){
            self [[ give_func ]]();
            
            if( IsDefined(ammo_monos) && int(ammo_monos) >= 0 )
            {
                self SetWeaponAmmoClip( granada_tactica, int( ammo_monos ) );
            }
        }
        self savedata_log_weapon_status("after_tactical_give", granada_tactica);
    }

    // --------------------------------------------------------------------------
    // Mine Equipment Restoration (Claymore, Spikemore & Bouncing Betty)
    // --------------------------------------------------------------------------
    if (mina_trampa == "claymore_zm")
    {
        self savedata_log_weapon_status("before_mine_setup", mina_trampa);
        self maps\_zombiemode_claymore::claymore_setup();
        self savedata_log_weapon_status("after_mine_setup", mina_trampa);
    }
    else if (mina_trampa == "spikemore_zm")
    {
        self savedata_log_weapon_status("before_mine_give", mina_trampa);
        self GiveWeapon(mina_trampa);
        self SetActionSlot(4, "weapon", mina_trampa);
        self GiveMaxAmmo(mina_trampa);
        self savedata_log_weapon_status("after_mine_give", mina_trampa);
    }
    else if (mina_trampa == "mine_bouncing_betty")
    {
        self savedata_log_weapon_status("before_mine_setup", mina_trampa);

        betty_func = getFunction("maps/_zombiemode_betty", "bouncing_betty_setup");
        if (!IsDefined(betty_func))
            betty_func = getFunction("maps/_zombiemode_betty", "give_betty");

        if (IsDefined(betty_func))
        {
            self [[ betty_func ]]();
            self GiveMaxAmmo(mina_trampa);
        }
        else
        {
            // Fallback if the map does not expose a native betty setup routine
            self GiveWeapon(mina_trampa);
            self SetActionSlot(4, "weapon", mina_trampa);
            self GiveMaxAmmo(mina_trampa);
        }

        self savedata_log_weapon_status("after_mine_setup", mina_trampa);
    }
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

    scripts\sp\zom\save_game::savedata_telemetry("third weapon request: player=" + player_name
        + " array_size=" + lista_armas.size
        + " weapon=" + arma_3
        + " clip=" + clip_3
        + " stock=" + stock_3
        + " additionalprimaryweapon=" + additional_perk);
    self savedata_log_weapon_inventory("before_third_weapon");

    // --------------------------------------------------------------------------
    // Guard: Require Mule Kick Before Restoring Third Primary Weapon
    // --------------------------------------------------------------------------
    if (!self HasPerk("specialty_additionalprimaryweapon"))
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "third weapon skipped player=" + player_name
            + " reason=missing_additionalprimaryweapon"
        );
        return;
    }

    // --------------------------------------------------------------------------
    // Guard: Give third weapon
    // --------------------------------------------------------------------------
    if( arma_3 != "none" && arma_3 != "" )
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "third weapon give_start player=" + player_name + " weapon=" + arma_3
        );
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
            scripts\sp\zom\save_game::savedata_telemetry("third weapon result: player=" + player_name
                + " weapon=" + arma_3
                + " present=yes"
                + " clip=" + actual_clip
                + " stock=" + actual_stock);
        }
        else
        {
            scripts\sp\zom\save_game::savedata_telemetry("third weapon result: player=" + player_name
                + " weapon=" + arma_3
                + " present=no");
        }

        self savedata_log_weapon_inventory("after_third_weapon");
    }
    else
    {
        scripts\sp\zom\save_game::savedata_telemetry(
            "third weapon skipped player=" + player_name
            + " reason=no_saved_third_weapon"
        );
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
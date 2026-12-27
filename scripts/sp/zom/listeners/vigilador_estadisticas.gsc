#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;


aplicar_stats(datos)
{
    // 1. Obtenemos tus datos
    // datos = scripts\sp\estadisticas_jugadores::get_player01_info_kino();

    // Desglose del array para claridad:
    // datos[0] = Total Puntos (Histórico)
    // datos[1] = Puntos Disponibles (Dinero actual)
    // datos[2] = Kills
    // datos[3] = Downs
    // datos[4] = Headshots
    // datos[5] = Revives

    // 2. Aplicamos puntos
    // En Zombies, el Scoreboard suele mostrar el Dinero Actual, no el histórico.
    self.score = datos[1]; 
    
    // El "Total Score" interno para leaderboards
    self.score_total = datos[0]; 

    // Aplicamos ESTADÍSTICAS (Scoreboard TAB)
    
    // Kills
    self.kills = datos[2];
    self.pers["kills"] = datos[2];

    // Downs (Caídas)
    self.downs = datos[3];
    self.pers["downs"] = datos[3];

    // Revives (Reanimaciones)
    self.revives = datos[5];
    self.pers["revives"] = datos[5];

    // Headshots (Tiros a la cabeza - a veces no sale en TAB pero se guarda)
    self.headshots = datos[4];
    self.pers["headshots"] = datos[4]; // Corrección: pers usa minúsculas normalmente

    // 4. Forzar actualización del HUD de puntos
    // A veces el juego no refresca el número azul hasta que ganas puntos.
    // Este truco suma 0 puntos para forzar el refresco visual inmediato.
    self maps\_zombiemode_score::add_to_player_score( 0 );

    iPrintLn( "^2Stats of ^3" + self.playername + "^2 loaded" );
}
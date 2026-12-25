#include maps\_utility;
#include common_scripts\utility;
#include maps\_zombiemode_utility;
#include scripts\sp\zom\save_game;
#include scripts\sp\zom\listeners\vigilador_guardado;

//    connect 84.127.100.46:28961
//    3º) Useful commands / binds:
//        - /bind f1 fast_restart
//        - /bind f2 map_restart
//        - /bind f3 disconnect
//        - /bind f4 quit

init()
{
    level thread onPlayerConnect();
    level thread scripts\sp\zom\listeners\vigilador_guardado::savedataOnPlayerConnect();
    testFileIO();
}

testFileIO()
{
    if (getDvarInt("scr_allowFileIo") != 1)
    {
        IPrintLnBold("^1File I/O test: enable scr_allowFileIo first");
        return;
    }

    path = "coop_pause_io_test.txt";
    expectedLine = "Antonio Plutonium T5 file I/O test";

    writeHandle = fs_fopen(path, "write");
    if (writeHandle == 0)
    {
        IPrintLnBold("^1File I/O test: could not open file for writing");
        return;
    }

    writeSuccess = fs_writeline(writeHandle, expectedLine);
    fs_fclose(writeHandle);
    if (!writeSuccess)
    {
        IPrintLnBold("^1File I/O test: writing the line failed");
        return;
    }

    readHandle = fs_fopen(path, "read");
    if (readHandle == 0)
    {
        IPrintLnBold("^1File I/O test: could not open file for reading");
        return;
    }

    actualLine = fs_readline(readHandle);
    fs_fclose(readHandle);

    if (!isDefined(actualLine))
    {
        IPrintLnBold("^1File I/O test: file was empty or could not be read");
        return;
    }

    level.fileIOTestReadLine = actualLine;

    if (actualLine == expectedLine)
    {
        IPrintLnBold("^2File I/O test passed: write and read match");
    }
    else
    {
        IPrintLnBold("^1File I/O test failed: read content does not match");
    }
}

onPlayerConnect()
{
    for (;;)
    {
        level waittill("connected", player);
        player thread onPlayerSpawned();
    }
}

onPlayerSpawned()
{
    self endon("disconnect");

    for (;;)
    {
        self waittill("spawned_player");
        self.savedataSpawned = true;

        while (!IsDefined(self.savedataLoadComplete))
            wait 0.05;
        while (!self.savedataLoadComplete)
            wait 0.05;

        // Mensaje de bienvenida en la esquina inferior izquierda
        IPrintLnBold("^2Mod cargado correctamente!");

        if (isDefined(level.fileIOTestReadLine))
            IPrintLnBold("^2Texto leído del archivo: " + level.fileIOTestReadLine);

        if (!IsDefined(self.savedataDefaultScoreAssigned))
        {
            if (!self.savedataHasSavegame)
                self.score = 10000;
            self.savedataDefaultScoreAssigned = true;
        }
    }
}
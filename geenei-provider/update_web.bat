@echo off
echo ===================================================
echo   COOPERATIVE CLAP - FLUTTER WEB BUILD UPDATER
echo ===================================================
cd /d "%~dp0"
call flutter build web --release --base-href /CP-APPP/Geenei_Ecosystem/geenei-provider/build/web/
echo.
echo ===================================================
echo   WEB BUILD UPDATED SUCCESSFULLY!
echo   Open: http://localhost/CP-APPP/Geenei_Ecosystem/geenei-provider/build/web/
echo ===================================================
pause

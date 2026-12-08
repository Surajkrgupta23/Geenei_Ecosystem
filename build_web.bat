@echo off
title Geenei Ecosystem - Web Build Manager
color 0A

:MENU
cls
echo ========================================================
echo          GEENEI ECOSYSTEM - WEB BUILD MANAGER
echo ========================================================
echo.
echo   1. Build Service Provider Web Only
echo   2. Build Geenie (Customer) Web Only
echo   3. Build Geenie-PACS Web Only
echo   4. Build Provider + Customer Web (2 Apps)
echo   5. Build ALL 3 Web Releases
echo   6. Exit
echo.
set /p choice="Enter your choice (1-6): "

if "%choice%"=="1" goto BUILD_PROVIDER
if "%choice%"=="2" goto BUILD_GEENEI
if "%choice%"=="3" goto BUILD_PACS
if "%choice%"=="4" goto BUILD_TWO
if "%choice%"=="5" goto BUILD_ALL
if "%choice%"=="6" exit /b 0
goto MENU

:BUILD_PROVIDER
echo.
echo [1/1] Building Service Provider Web Release...
cd /d "%~dp0service-provider"
call flutter build web --release --base-href "/CP-APPP/service-provider/service-provider/build/web/"
echo.
echo Service Provider Web Build Complete!
pause
goto MENU

:BUILD_GEENEI
echo.
echo [1/1] Building Geenie Customer Web Release...
cd /d "%~dp0geenei"
call flutter build web --release --base-href "/CP-APPP/service-provider/geenei/build/web/"
echo.
echo Geenie Customer Web Build Complete!
pause
goto MENU

:BUILD_PACS
echo.
echo [1/1] Building Geenie-PACS Web Release...
cd /d "%~dp0geenei-pacs"
call flutter build web --release --base-href "/CP-APPP/service-provider/geenei-pacs/build/web/"
echo.
echo Geenie-PACS Web Build Complete!
pause
goto MENU

:BUILD_TWO
echo.
echo [1/2] Building Service Provider Web Release...
cd /d "%~dp0service-provider"
call flutter build web --release --base-href "/CP-APPP/service-provider/service-provider/build/web/"
echo.
echo [2/2] Building Geenie Customer Web Release...
cd /d "%~dp0geenei"
call flutter build web --release --base-href "/CP-APPP/service-provider/geenei/build/web/"
echo.
echo Provider + Customer Web Builds Complete!
pause
goto MENU

:BUILD_ALL
echo.
echo [1/3] Building Service Provider Web Release...
cd /d "%~dp0service-provider"
call flutter build web --release --base-href "/CP-APPP/service-provider/service-provider/build/web/"
echo.
echo [2/3] Building Geenie Customer Web Release...
cd /d "%~dp0geenei"
call flutter build web --release --base-href "/CP-APPP/service-provider/geenei/build/web/"
echo.
echo [3/3] Building Geenie-PACS Web Release...
cd /d "%~dp0geenei-pacs"
call flutter build web --release --base-href "/CP-APPP/service-provider/geenei-pacs/build/web/"
echo.
echo ALL 3 Web Releases Complete!
pause
goto MENU

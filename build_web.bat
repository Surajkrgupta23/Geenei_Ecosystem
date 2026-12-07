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
echo   3. Build BOTH Web Releases
echo   4. Exit
echo.
set /p choice="Enter your choice (1-4): "

if "%choice%"=="1" goto BUILD_PROVIDER
if "%choice%"=="2" goto BUILD_GEENEI
if "%choice%"=="3" goto BUILD_BOTH
if "%choice%"=="4" exit /b 0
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

:BUILD_BOTH
echo.
echo [1/2] Building Service Provider Web Release...
cd /d "%~dp0service-provider"
call flutter build web --release --base-href "/CP-APPP/service-provider/service-provider/build/web/"
echo.
echo [2/2] Building Geenie Customer Web Release...
cd /d "%~dp0geenei"
call flutter build web --release --base-href "/CP-APPP/service-provider/geenei/build/web/"
echo.
echo BOTH Web Releases Complete!
pause
goto MENU

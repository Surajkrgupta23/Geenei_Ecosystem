@echo off
title Geenei Ecosystem - Split APK Build Manager
color 0B

:MENU
cls
echo ========================================================
echo       GEENEI ECOSYSTEM - SPLIT APK BUILD MANAGER
echo ========================================================
echo.
echo   1. Build Service Provider Split APK (arm64 to root)
echo   2. Build Geenie Customer Split APK (arm64 to root)
echo   3. Build BOTH Split APKs
echo   4. Exit
echo.
set /p choice="Enter your choice (1-4): "

if "%choice%"=="1" goto APK_PROVIDER
if "%choice%"=="2" goto APK_GEENEI
if "%choice%"=="3" goto APK_BOTH
if "%choice%"=="4" exit /b 0
goto MENU

:APK_PROVIDER
echo.
echo [1/1] Building Service Provider Split Release APK...
cd /d "%~dp0service-provider"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    copy /Y "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%~dp0geenei.serviceprovider.apk" >nul
    echo Copied to: %~dp0geenei.serviceprovider.apk
) else (
    echo ERROR: Service Provider APK not found!
)
pause
goto MENU

:APK_GEENEI
echo.
echo [1/1] Building Geenie Customer Split Release APK...
cd /d "%~dp0geenei"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    copy /Y "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%~dp0geenei.customer.apk" >nul
    echo Copied to: %~dp0geenei.customer.apk
) else (
    echo ERROR: Geenie Customer APK not found!
)
pause
goto MENU

:APK_BOTH
echo.
echo [1/2] Building Service Provider Split Release APK...
cd /d "%~dp0service-provider"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    copy /Y "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%~dp0geenei.serviceprovider.apk" >nul
    echo Copied to: %~dp0geenei.serviceprovider.apk
)
echo.
echo [2/2] Building Geenie Customer Split Release APK...
cd /d "%~dp0geenei"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    copy /Y "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%~dp0geenei.customer.apk" >nul
    echo Copied to: %~dp0geenei.customer.apk
)
echo.
echo BOTH Split APKs Complete!
pause
goto MENU

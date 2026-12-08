@echo off
title Geenei Ecosystem - Split APK Build Manager
color 0B

:MENU
cls
echo ========================================================
echo       GEENEI ECOSYSTEM - SPLIT APK BUILD MANAGER
echo ========================================================
echo.
echo   1. Build Service Provider Split APK (arm64 -> root)
echo   2. Build Geenie Customer Split APK (arm64 -> root)
echo   3. Build Geenie-PACS Split APK (arm64 -> root)
echo   4. Build Provider + Customer Split APKs (2 Apps)
echo   5. Build ALL 3 Split APKs
echo   6. Exit
echo.
set /p choice="Enter your choice (1-6): "

if "%choice%"=="1" goto APK_PROVIDER
if "%choice%"=="2" goto APK_GEENEI
if "%choice%"=="3" goto APK_PACS
if "%choice%"=="4" goto APK_TWO
if "%choice%"=="5" goto APK_ALL
if "%choice%"=="6" exit /b 0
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

:APK_PACS
echo.
echo [1/1] Building Geenie-PACS Split Release APK...
cd /d "%~dp0geenei-pacs"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    copy /Y "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%~dp0geenei.pacs.apk" >nul
    echo Copied to: %~dp0geenei.pacs.apk
) else (
    echo ERROR: Geenie-PACS APK not found!
)
pause
goto MENU

:APK_TWO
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
echo Provider + Customer Split APKs Complete!
pause
goto MENU

:APK_ALL
echo.
echo [1/3] Building Service Provider Split Release APK...
cd /d "%~dp0service-provider"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    copy /Y "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%~dp0geenei.serviceprovider.apk" >nul
    echo Copied to: %~dp0geenei.serviceprovider.apk
)
echo.
echo [2/3] Building Geenie Customer Split Release APK...
cd /d "%~dp0geenei"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    copy /Y "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%~dp0geenei.customer.apk" >nul
    echo Copied to: %~dp0geenei.customer.apk
)
echo.
echo [3/3] Building Geenie-PACS Split Release APK...
cd /d "%~dp0geenei-pacs"
call flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info
if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    copy /Y "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%~dp0geenei.pacs.apk" >nul
    echo Copied to: %~dp0geenei.pacs.apk
)
echo.
echo ALL 3 Split APKs Complete!
pause
goto MENU

@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo === VIAM Server Auto-Update Publisher ===
set "VER="
set /p VER=Nhap Version (de trong se tu tao theo ngay gio): 
set "NOTES="
set /p NOTES=Nhap mo ta ban va (co the bo trong): 

if "%VER%"=="" (
    if "%NOTES%"=="" (
        powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build-And-Publish.ps1"
    ) else (
        powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build-And-Publish.ps1" -Notes "%NOTES%"
    )
) else (
    if "%NOTES%"=="" (
        powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build-And-Publish.ps1" -Version "%VER%"
    ) else (
        powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build-And-Publish.ps1" -Version "%VER%" -Notes "%NOTES%"
    )
)

echo.
pause

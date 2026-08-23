@echo off
rem =====================================================================
rem  Capture the reference machine's internal disk as a Full Flash Update.
rem  Run inside WinPE, after sysprep /generalize /oobe /shutdown, with
rem  the target external storage mounted (assumed E: here).
rem
rem  Usage:
rem    Capture-FFU.cmd <ModelName>
rem  Example:
rem    Capture-FFU.cmd HP650G5
rem =====================================================================

if "%~1"=="" (
    echo Usage: Capture-FFU.cmd ModelName
    exit /b 1
)

set MODEL=%~1
set OUT=E:\Images\%MODEL%.ffu

if not exist E:\Images mkdir E:\Images

echo Capturing PhysicalDrive0 -> %OUT%
DISM.exe /Capture-FFU ^
    /ImageFile:"%OUT%" ^
    /CaptureDrive:\\.\PhysicalDrive0 ^
    /Name:"Company Windows 11 - %MODEL%" ^
    /Description:"Company standard Windows deployment for %MODEL%"
if errorlevel 1 exit /b 1

echo Optimizing FFU...
DISM.exe /Optimize-FFU /ImageFile:"%OUT%"

echo Done. Wrote %OUT%.

@echo off
rem  Apply an FFU image to PhysicalDrive0 - manual testing helper.
rem  Usage: Apply-FFU.cmd <path-to-ffu>

if "%~1"=="" (
    echo Usage: Apply-FFU.cmd path\to\image.ffu
    exit /b 1
)

DISM.exe /Apply-FFU /ImageFile:"%~1" /ApplyDrive:\\.\PhysicalDrive0

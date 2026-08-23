@echo off
setlocal EnableDelayedExpansion
title COMPANY SECURE RESET

rem =====================================================================
rem  Company Secure Reset - Launcher
rem  Runs inside the Windows install that is about to be wiped.
rem  Confirms with the operator, arms the recovery USB, and reboots
rem  the machine into the customized Windows Recovery Environment.
rem =====================================================================

rem --- Require Administrator -------------------------------------------
net session >nul 2>&1
if errorlevel 1 (
    echo.
    echo ERROR: This tool must be run as Administrator.
    echo Right-click SECURE-RESET.bat and choose "Run as administrator".
    echo.
    pause
    exit /b 1
)

rem --- Locate recovery USB by MEDIA.ID marker --------------------------
set "MEDIA="
for %%D in (D E F G H I J K L M N O P Q R S T U V W X Y Z) do (
    if exist "%%D:\CompanyReset\MEDIA.ID" set "MEDIA=%%D:"
)

if not defined MEDIA (
    echo.
    echo ERROR: Company recovery USB not found.
    echo Insert the recovery USB and try again.
    echo.
    pause
    exit /b 1
)

rem --- Read BIOS serial -------------------------------------------------
set "SERIAL="
for /f "usebackq delims=" %%S in (`
    powershell -NoProfile -Command "(Get-CimInstance Win32_BIOS).SerialNumber.Trim()"
`) do set "SERIAL=%%S"

if not defined SERIAL (
    echo.
    echo ERROR: Could not read this device's serial number.
    pause
    exit /b 1
)

rem --- Verify device is in the approved-device list --------------------
findstr /B /I /C:"%SERIAL%," "%MEDIA%\CompanyReset\Config\Devices.csv" >nul 2>&1
if errorlevel 1 (
    echo.
    echo ERROR: Serial %SERIAL% is not in the approved device list.
    echo This machine will not be reset. Contact IT.
    echo.
    pause
    exit /b 1
)

rem --- Big scary confirmation ------------------------------------------
cls
echo.
echo ======================================================================
echo                        COMPANY SECURE RESET
echo ======================================================================
echo.
echo   Device serial : %SERIAL%
echo   Recovery USB  : %MEDIA%
echo.
echo   THIS WILL PERMANENTLY DESTROY ALL DATA ON THIS LAPTOP.
echo   The internal SSD will be cryptographically sanitized and
echo   Windows will be reimaged from the company recovery image.
echo.
echo   This action CANNOT be undone.
echo.
echo ======================================================================
echo.
set "CONFIRM="
set /p CONFIRM=Type this device's serial number to proceed:

if /I not "%CONFIRM%"=="%SERIAL%" (
    echo.
    echo Confirmation did not match. Aborting.
    pause
    exit /b 1
)

rem --- Write ARMED token so WinRE knows this run is authorized ---------
> "%MEDIA%\CompanyReset\ARMED.txt" (
    echo SERIAL=%SERIAL%
    echo ARMED_AT=%DATE% %TIME%
    echo ARMED_BY=%USERNAME%@%COMPUTERNAME%
)

rem --- Tell Windows to boot into WinRE on next start -------------------
reagentc /boottore >nul
if errorlevel 1 (
    echo.
    echo ERROR: Could not arm Windows Recovery Environment.
    echo Removing authorization token.
    del "%MEDIA%\CompanyReset\ARMED.txt" >nul 2>&1
    pause
    exit /b 1
)

echo.
echo Recovery armed. Rebooting in 5 seconds...
timeout /t 5 /nobreak >nul
shutdown /r /t 0

endlocal
exit /b 0

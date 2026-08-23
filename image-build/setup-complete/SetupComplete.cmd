@echo off
rem =====================================================================
rem  Company post-install customization.
rem  Deploy to  C:\Windows\Setup\Scripts\SetupComplete.cmd  in the image.
rem  Runs once, in SYSTEM context, at the end of Windows Setup.
rem  Never reboot from here - Microsoft explicitly warns against it.
rem =====================================================================

if not exist C:\Company mkdir C:\Company
if not exist C:\Company\Logs mkdir C:\Company\Logs

set LOG=C:\Company\Logs\SetupComplete.log
echo [%DATE% %TIME%] SetupComplete started >> %LOG%

rem --- Company configuration (PowerShell) ------------------------------
if exist C:\Company\Scripts\Configure-PC.ps1 (
    powershell.exe -NoProfile -ExecutionPolicy Bypass ^
        -File C:\Company\Scripts\Configure-PC.ps1 >> %LOG% 2>&1
) else (
    echo Configure-PC.ps1 not found. Skipping. >> %LOG%
)

rem --- MDM enrollment (agent installer expected under C:\Company\MDM) --
if exist C:\Company\MDM\AgentSetup.exe (
    echo Installing MDM agent... >> %LOG%
    start /wait "" "C:\Company\MDM\AgentSetup.exe" /quiet >> %LOG% 2>&1
)

echo [%DATE% %TIME%] SetupComplete finished >> %LOG%
echo Deployment completed > C:\Company\DEPLOYED.txt

exit /b 0

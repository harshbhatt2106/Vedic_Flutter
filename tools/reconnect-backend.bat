@echo off
REM Re-creates the adb reverse tunnel so the phone's "localhost:4000" reaches
REM the backend running on this PC over USB. The tunnel is lost whenever the
REM phone disconnects/reconnects (unplug, reboot, adb server restart) - run
REM this again whenever the app shows "could not connect to VedicVivah".
echo Checking for a connected device...
adb devices
echo.
echo Re-creating port forward (phone's localhost:4000 -^> this PC's 4000)...
adb reverse tcp:4000 tcp:4000
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo FAILED - make sure the phone is plugged in via USB, USB debugging is
    echo on, and the backend is running on this PC on port 4000.
    pause
    exit /b 1
)
echo.
echo Done. Current port forwards:
adb reverse --list
echo.
echo Now fully close and reopen the VedicVivah app on the phone.
pause

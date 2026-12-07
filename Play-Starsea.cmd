@echo off
setlocal
set "ENGINE=%GODOT_BIN%"
if not defined ENGINE for %%G in (godot.exe) do set "ENGINE=%%~$PATH:G"
if not exist "%ENGINE%" (
  echo Install Godot 4.7, then import project.godot and press F5.
  echo Alternatively set GODOT_BIN to the full path of the Godot executable.
  pause
  exit /b 1
)
"%ENGINE%" --headless --editor --import --path "%~dp0."
if errorlevel 1 exit /b 1
"%ENGINE%" --path "%~dp0." %*
exit /b %errorlevel%

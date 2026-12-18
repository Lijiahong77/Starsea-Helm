@echo off
setlocal
rem Prefer the project beside this file. The fallback works for a downloaded desktop card on this PC.
set "GAME=%~dp0."
if not exist "%GAME%\project.godot" set "GAME=D:\GameProject\Starsea Helm Player Art v01 Integration"
set "ENGINE=%USERPROFILE%\Desktop\Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64.exe"
if not exist "%GAME%\project.godot" (echo Cannot find the Starsea playtest project. & pause & exit /b 1)
if not exist "%ENGINE%" (echo Open project.godot with Godot 4.7 and press F5. & pause & exit /b 1)
"%ENGINE%" --path "%GAME%" %*
exit /b %errorlevel%

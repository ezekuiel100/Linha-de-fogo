@echo off
rem Abre o jogo. Precisa do Godot 4.8 (winget install GodotEngine.GodotEngine).
set "GODOT=godot"
for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do for %%F in ("%%D\Godot_v*_win64.exe") do set "GODOT=%%F"
start "" "%GODOT%" --path "%~dp0."

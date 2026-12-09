@echo off
title Limiar 2 - Editor Visual da Personagem (Miriam 3D)
set "GODOT=C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe"
set "PROJ=%~dp0preview\ps1_3d_preview"
if not exist "%PROJ%\.godot" (
    echo Importando recursos na primeira execucao...
    start "" /wait "%GODOT%" --headless --path "%PROJ%" --import --quit
)
start "" "%GODOT%" --path "%PROJ%" "res://scenes/character_editor.tscn"

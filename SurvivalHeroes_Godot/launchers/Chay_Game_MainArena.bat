@echo off
chcp 65001 >nul
set "PROJECT_DIR=%~dp0.."
echo ============================================================================
echo   CHAY SURVIVAL HEROES - MAIN ARENA (C# + PHOTON)
echo ============================================================================
"C:\Users\nam\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" --path "%PROJECT_DIR%" "res://scenes/legacy/MainArena.tscn"

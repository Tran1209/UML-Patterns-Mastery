@echo off
chcp 65001 >nul
set "PROJECT_DIR=%~dp0.."
echo ============================================================================
echo   CHAY 2 CUA SO CHOI CHUNG PHOTON CLOUD
echo ============================================================================
start "Player 1" "C:\Users\nam\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" --path "%PROJECT_DIR%" "res://scenes/legacy/MainArena.tscn" --position 20,40
timeout /t 2 >nul
start "Player 2" "C:\Users\nam\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" --path "%PROJECT_DIR%" "res://scenes/legacy/MainArena.tscn" --position 480,80

@echo off
chcp 65001 >nul
set "PROJECT_DIR=%~dp0.."
echo ============================================================================
echo   MO DU AN SURVIVAL HEROES TRONG GODOT 4.7.2 MONO EDITOR
echo ============================================================================
"C:\Users\nam\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" -e --path "%PROJECT_DIR%"

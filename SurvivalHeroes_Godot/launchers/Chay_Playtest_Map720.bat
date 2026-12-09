@echo off
chcp 65001 >nul
set "PROJECT_DIR=%~dp0.."
echo ============================================================================
echo   CHAY CHE DO CHOI THU MOBA - MAP 720M
echo ============================================================================
"C:\Users\nam\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" --path "%PROJECT_DIR%" "res://scenes/playtest/PlaytestMap720.tscn"

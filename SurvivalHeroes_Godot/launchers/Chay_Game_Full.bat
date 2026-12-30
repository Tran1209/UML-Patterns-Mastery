@echo off
title Survival Heroes 3D - Ruins of Avalon (Main)
set "GODOT_EXE=C:\Users\nam\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe"
if not exist "%GODOT_EXE%" (
    echo [LOI] Khong tim thay Godot tai: %GODOT_EXE%
    pause
    exit /b 1
)
start "" "%GODOT_EXE%" --path "%~dp0.."

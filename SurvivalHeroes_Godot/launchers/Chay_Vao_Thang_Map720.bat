@echo off
title Survival Heroes 3D - Vao Thang Map 720 Dark Avalon
set "GODOT_EXE=C:\Users\nam\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe"
if not exist "%GODOT_EXE%" (
    echo [LOI] Khong tim thay Godot tai: %GODOT_EXE%
    pause
    exit /b 1
)
start "" "%GODOT_EXE%" --path "%~dp0.." res://scenes/playtest/PlaytestMap720.tscn

@echo off
set PYTHONPATH=%~dp0;%PYTHONPATH%
echo ========================================================
echo        LAUNCHING GRAVORA MODEL GENERATOR SUITE
echo ========================================================
start "GRAVORA Geometry Engine" cmd /k "set PYTHONPATH=%~dp0 && python backend/main.py"
echo Waiting 2 seconds for Python server to initialize...
timeout /t 2 /nobreak >nul
start "GRAVORA Desktop UI" cmd /k "cd flutter_app && flutter run -d windows"
echo System launched.


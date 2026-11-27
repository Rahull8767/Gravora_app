@echo off
set PYTHONPATH=%~dp0;%PYTHONPATH%
echo ========================================================
echo        GRAVORA MODEL GENERATOR - GEOMETRY ENGINE
echo ========================================================
echo Starting local Python geometry REST server on http://127.0.0.1:8765 ...
python backend/main.py
pause


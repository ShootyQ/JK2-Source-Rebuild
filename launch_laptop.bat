@echo off
REM 1-click Laptop Mode launcher: forces OpenGL 3.3 Compatibility renderer for integrated GPUs
setlocal
cd /d "%~dp0"
where godot >nul 2>&1
if %errorlevel%==0 (
    godot --path "%~dp0" --rendering-method gl_compatibility
) else (
    echo Godot was not found on PATH.
    echo Run your Godot executable with: --path "%~dp0" --rendering-method gl_compatibility
    pause
)

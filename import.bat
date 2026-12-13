@echo off
cd /d "%~dp0"
godot --headless --path . --import
echo.
echo Import complete!
pause

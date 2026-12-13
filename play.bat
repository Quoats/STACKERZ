@echo off
rem Starts STACKERZ with SDL's raw-input controller driver: Windows' XInput only
rem sees 4 Xbox-style pads at once, raw input sees all 12. (Exported builds switch
rem it on by themselves, see Session._ready.)
set SDL_JOYSTICK_RAWINPUT=1
start "" godot --path "%~dp0."

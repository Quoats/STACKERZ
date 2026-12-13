@echo off
rem Runs the tests, then (only if all green) exports and publishes the web build with phone mode.
cd /d "%~dp0"
python tools\run_tests.py moveset_test sim_test map_test net_test level_smoke && python tools\export_beta.py --version "v11" --web --publish-web
pause

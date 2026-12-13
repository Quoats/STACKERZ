@echo off
cd /d "%~dp0"
python tools\make_art.py > art_out.txt 2>&1
echo DONE
type art_out.txt

#!/bin/bash
# The browser build's engine: Godot's own web engine (4.7.2-stable, no threads), built for speed instead of for size.
# Makes web_speed_4.7.2.zip, which the "Web" presets in export_presets.cfg use. Needs: Godot's source for the same version
# (github.com/godotengine/godot, tag 4.7.2-stable) in $1, Emscripten (made with 6.0.12) and SCons on the PATH.
# A new Godot version needs a new one of these (or set custom_template/release back to "" for Godot's own).
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$1"
python -m SCons -j"$(nproc)" platform=web target=template_release threads=no production=yes optimize=speed warnings=no
cp bin/godot.web.template_release.wasm32.nothreads.zip "$HERE/web_speed_4.7.2.zip"

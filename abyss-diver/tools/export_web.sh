#!/usr/bin/env bash
# Rebuild the web version into docs/abyss-diver/ (served by GitHub Pages).
# Needs Godot 4.6.2 on PATH (or GODOT=/path/to/godot) and the 4.6.2 web export templates.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p ../docs/abyss-diver
"$GODOT" --headless --path . --export-release "Web (iPhone / Safari)" ../docs/abyss-diver/index.html
echo "Exported to docs/abyss-diver/ — commit and push, Pages updates in a minute or two."

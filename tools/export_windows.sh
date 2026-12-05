#!/bin/sh
# Builds the standalone Windows demo (x86_64, pck embedded in the exe) into build/windows/FallenAngel-windows.zip.
# Export templates are kept inside the repo in the ignored build/.templates/ (see export_mac.sh); the first run
# downloads them (~1.3 GB, only the Windows x86_64 templates are kept). No rcedit on macOS, so the exe keeps
# Godot's default icon/metadata (application/modify_resources off).
#   sh tools/export_windows.sh
set -e
cd "$(dirname "$0")/.."
VERSION="$(godot --version | sed -E 's/^([0-9.]+)\.stable.*/\1/')"
TEMPLATE="build/.templates/templates/windows_release_x86_64.exe"
if [ ! -f "$TEMPLATE" ]; then
	mkdir -p build/.templates
	echo "Downloading Godot $VERSION export templates..."
	curl -fL -o build/.templates/templates.tpz \
		"https://github.com/godotengine/godot/releases/download/${VERSION}-stable/Godot_v${VERSION}-stable_export_templates.tpz"
	python3 -c "
import zipfile
z = zipfile.ZipFile('build/.templates/templates.tpz')
for n in ('templates/windows_release_x86_64.exe', 'templates/windows_debug_x86_64.exe'):
    z.extract(n, 'build/.templates')
"
	rm build/.templates/templates.tpz
fi
rm -rf build/windows
mkdir -p "build/windows/Fallen Angel"
godot --headless --path . --import
godot --headless --path . --export-release "Windows" "build/windows/Fallen Angel/Fallen Angel.exe"
(cd build/windows && rm -f FallenAngel-windows.zip && zip -qr FallenAngel-windows.zip "Fallen Angel")
echo "Built build/windows/FallenAngel-windows.zip"

#!/bin/sh
# Builds the standalone macOS app (universal, ad-hoc signed) into build/mac/FallenAngel-mac.zip.
# Export templates are kept inside the repo in the ignored build/.templates/ (not in Godot's settings
# folder); the first run downloads them (~1.3 GB, only macos.zip is kept).
#   sh tools/export_mac.sh
set -e
cd "$(dirname "$0")/.."
VERSION="$(godot --version | sed -E 's/^([0-9.]+)\.stable.*/\1/')"
TEMPLATE="build/.templates/templates/macos.zip"
if [ ! -f "$TEMPLATE" ]; then
	mkdir -p build/.templates
	echo "Downloading Godot $VERSION export templates..."
	curl -fL -o build/.templates/templates.tpz \
		"https://github.com/godotengine/godot/releases/download/${VERSION}-stable/Godot_v${VERSION}-stable_export_templates.tpz"
	python3 -c "import zipfile; zipfile.ZipFile('build/.templates/templates.tpz').extract('templates/macos.zip', 'build/.templates')"
	rm build/.templates/templates.tpz
fi
mkdir -p build/mac
godot --headless --path . --import
godot --headless --path . --export-release "macOS" build/mac/FallenAngel-mac.zip
echo "Built build/mac/FallenAngel-mac.zip"

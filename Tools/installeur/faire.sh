#!/bin/bash
# Fait build/Aero-Notch.dmg à partir de build/Aero Notch.app. Lancé par « ./build.sh --dmg ».
# dmgbuild place les icônes et le fond sans ouvrir le Finder. Il s'installe à part, dans .build/dmg.
set -euo pipefail
cd "$(dirname "$0")/../.."
APP="build/Aero Notch.app"; DMG="build/Aero-Notch.dmg"; WORK=.build/dmg
[ -d "$APP" ] || { echo "Il manque $APP : lancer ./build.sh --dmg"; exit 1; }
mkdir -p "$WORK"
if [ ! -x "$WORK/outil/bin/dmgbuild" ]; then
  # dmgbuild 2 demande Python 3.10 ; celui d'Apple est plus ancien.
  python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))' || { echo "Il faut Python 3.10 ou plus récent pour faire l'installeur (python.org)."; exit 1; }
  python3 -m venv "$WORK/outil"; "$WORK/outil/bin/pip" -q --disable-pip-version-check install dmgbuild==2.0.0
fi
swiftc -O Tools/installeur/dessins.swift -o "$WORK/dessins" && "$WORK/dessins" fond "$WORK"
rm -f "$DMG"
"$WORK/outil/bin/dmgbuild" -s Tools/installeur/reglages.py -D app="$APP" -D fond="$WORK/fond.png" "Aero Notch" "$DMG" > "$WORK/journal.txt" 2>&1 || { cat "$WORK/journal.txt"; exit 1; }
# L'app doit ressortir de l'installeur avec une signature intacte, sinon macOS la dit « endommagée ».
VOLUME="$WORK/volume"; mkdir -p "$VOLUME"
hdiutil attach -quiet -nobrowse -noautoopen -readonly -mountpoint "$VOLUME" "$DMG"
codesign --verify --strict --deep "$VOLUME/Aero Notch.app" && SAINE=oui || SAINE=non
hdiutil detach -quiet "$VOLUME"
[ $SAINE = oui ] || { echo "signature abîmée dans l'installeur"; exit 1; }
hdiutil verify -quiet "$DMG" && echo "installeur prêt : $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"

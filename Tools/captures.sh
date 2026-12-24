#!/bin/bash
# Refait les images de docs/images avec l'app d'essai (./build.sh d'abord). Tout ce qu'on y voit est inventé.
#   Tools/captures.sh            → toutes les images
#   Tools/captures.sh claude     → seulement celle-là
# L'app installée est fermée pendant les prises (elle se verrait à travers le verre), puis relancée.
set -uo pipefail
cd "$(dirname "$0")/.."
APP="build/Aero Notch.app/Contents/MacOS/AeroNotch"; OUT=docs/images; T=$(mktemp -d); ONLY="${1:-}"
mkdir -p "$OUT" "$T/Documents"
swiftc -O Tools/decor.swift -o "$T/decor" || exit 1
OLD=$(pgrep -f "^/Applications/Aero Notch.app/Contents/MacOS/AeroNotch" || true); [ -n "$OLD" ] && kill $OLD
trap 'kill $(jobs -p) 2>/dev/null; [ -n "$OLD" ] && open "/Applications/Aero Notch.app"; rm -rf "$T"' EXIT

"$T/decor" logo "$PWD/build/Aero Notch.app" "$OUT/logo.png"
cp "$OUT/logo.png" "$T/Documents/Affiche.png"; sips -s format pdf "$OUT/logo.png" --out "$T/Documents/Programme.pdf" >/dev/null 2>&1

# photo <nom> <haut|droite|bas|coin> <largeur> <hauteur> <options de l'app…>
photo() {
  local name=$1 place=$2 w=$3 h=$4; shift 4
  [ -n "$ONLY" ] && [ "$ONLY" != "$name" ] && return
  local zone; zone=$("$T/decor" zone "$place" "$w" "$h")
  "$T/decor" pose "$zone" & local back=$!
  sleep 0.3
  "$APP" "$@" >/dev/null 2>&1 & local shown=$!
  sleep "${ATTENTE:-1.6}"
  screencapture -x -R"$zone" "$T/$name.png" && sips -s format jpeg -s formatOptions 90 "$T/$name.png" --out "$OUT/$name.jpg" >/dev/null && echo "$name"
  kill $shown $back 2>/dev/null; wait $shown $back 2>/dev/null
}
photo annonce     haut 600 170 --show announce --vitrine
photo compact     haut 600 90  --show compact --vitrine
photo lecture     haut 600 270 --show open --page music --vitrine
ATTENTE=4 photo fichiers    haut 600 270 --show open --page files --vitrine --fichiers "$T/Documents/Affiche.png" "$T/Documents/Programme.pdf"
photo outils      haut 600 170 --show open --page tools --vitrine
photo minuteur    haut 600 270 --show open --page timer --vitrine
photo batteries   haut 600 270 --show open --page batteries --vitrine --appareils-faux
photo raccourcis  haut 600 300 --show open --page shortcuts --vitrine --actes-depart
photo claude      haut 600 300 --show open --page claude --vitrine
photo message     haut 600 170 --show message --depuis-iphone Messages
photo volume      haut 600 130 --show volume --a 0.6
photo casque      haut 600 170 --show casque --instant 0.55
photo alerte      haut 600 170 --show chauffe --instant 0.6
photo bord        droite 420 420 --show compact --halo right --a 0.65
photo coin        coin 420 260 --show compact --halo topLeft
ATTENTE=2.6 photo micro     bas 1000 130 --show compact --lueur

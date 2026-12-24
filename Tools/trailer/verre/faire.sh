#!/bin/bash
# Fabrique le film « La goutte » : les images, la bande-son, puis le montage.
#   ./faire.sh [dossier de sortie] [hauteur 16:9 de référence] [images par seconde]
# 1440 donne du 2560 × 1072. Demande Node, Playwright (avec Chromium), ffmpeg, et le réseau pour les enregistrements.
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-../../../build/trailer-verre}"; height="${2:-1440}"; fps="${3:-24}"
mkdir -p "$out/sons"
grep -vE '^#|^$' sons.txt | while read -r name url; do [ -s "$out/sons/$name" ] || curl -sfL --retry 3 "https://cdn.jsdelivr.net/npm/$url" -o "$out/sons/$name"; done
[ -f "$out/image.mp4" ] || node ../filmer.js "$out" --page verre/index.html --cadre 804 --taille "$height" --ips "$fps"
node son.js "$out/reperes.json" "$out/sons" "$out/son.wav"
# aq-mode 3 garde du débit pour les noirs ; tune film garde le grain.
ffmpeg -y -v error -i "$out/image.mp4" -i "$out/son.wav" -map 0:v -map 1:a -shortest \
  -c:v libx264 -preset slow -tune film -crf 17 -x264-params aq-mode=3:aq-strength=1.0 -profile:v high -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -c:a aac -b:a 320k -movflags +faststart "$out/AeroNotch-goutte.mp4"
echo "$out/AeroNotch-goutte.mp4"

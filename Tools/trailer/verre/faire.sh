#!/bin/bash
# Fabrique le film lent : les images, le bruitage, puis le montage.
#   ./faire.sh [dossier de sortie] [hauteur] [images par seconde]
# Demande Node, Playwright (avec Chromium) et ffmpeg. Compter vingt à trente minutes en 1440p60 sur quatre cœurs.
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-../../../build/trailer-verre}"; height="${2:-1440}"; fps="${3:-60}"
mkdir -p "$out"
[ -f "$out/image.mp4" ] || node ../filmer.js "$out" --page verre/index.html --taille "$height" --ips "$fps"
node son.js "$out/reperes.json" "$out/son.wav"
# aq-mode 3 garde du débit pour les noirs : sans lui, les dégradés sombres se découpent en bandes.
ffmpeg -y -v error -i "$out/image.mp4" -i "$out/son.wav" -map 0:v -map 1:a -shortest \
  -c:v libx264 -preset medium -crf 16 -x264-params aq-mode=3:aq-strength=1.1:deblock=-1,-1 -profile:v high -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -c:a aac -b:a 256k -movflags +faststart "$out/AeroNotch-verre.mp4"
echo "$out/AeroNotch-verre.mp4"

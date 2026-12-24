#!/bin/bash
# Fabrique le trailer : les images, la musique, puis le montage.
#   ./faire.sh [dossier de sortie] [hauteur] [images par seconde]
# Demande Node, Playwright (avec Chromium) et ffmpeg. Compter une demi-heure à trois quarts d’heure en 1440p60 sur quatre cœurs.
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-../../build/trailer}"; height="${2:-1440}"; fps="${3:-60}"
mkdir -p "$out"
[ -f "$out/image.mp4" ] || node filmer.js "$out" --taille "$height" --ips "$fps"
node musique.js "$out/reperes.json" "$out/son.wav"
ffmpeg -y -v error -i "$out/image.mp4" -i "$out/son.wav" -map 0:v -map 1:a -shortest \
  -c:v libx264 -preset slow -crf 17 -profile:v high -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -af "volume=-1.6dB,alimiter=limit=0.72:attack=2:release=60:level=false" -c:a aac -b:a 256k -movflags +faststart "$out/AeroNotch-trailer.mp4"
echo "$out/AeroNotch-trailer.mp4"

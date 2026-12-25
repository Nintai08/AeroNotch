#!/bin/bash
# Les images animées de la page d'accueil du dépôt, tirées de « La goutte ».
#   ./vitrine.sh [dossier du film]      après ./faire.sh ; écrit dans docs/images
# Demande ffmpeg (avec libwebp), Python avec Pillow, Node et Playwright.
set -euo pipefail
cd "$(dirname "$0")"
film="${1:-../../../build/trailer-verre}/image.mp4"; images=../../../docs/images; t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
w=1600; h=670; r=36
# Des coins ronds et transparents : la page est belle en clair comme en sombre.
ffmpeg -y -v error -f lavfi -i "color=black:s=$((w * 2))x$((h * 2)),format=gray,geq=lum='255*lte(hypot(max(abs(X-W/2+.5)-W/2+$((r * 2)),0),max(abs(Y-H/2+.5)-H/2+$((r * 2)),0)),$((r * 2)))',scale=$w:$h:flags=area" -frames:v 1 -update 1 "$t/coins.png"
# boucle <nom> <qualité> <images du film, de…à, une ou deux suites>
boucle() {
  local cut="between(n,$3)"; local join="[0:v]select='$cut',setpts=N/24/TB"
  [ $# = 4 ] && join="[0:v]split[a][b];[a]select='between(n,$3)',setpts=N/24/TB[c];[b]select='between(n,$4)',setpts=N/24/TB[d];[c][d]concat=n=2:v=1:a=0"
  mkdir "$t/$1"; ffmpeg -y -v error -i "$film" -loop 1 -r 24 -i "$t/coins.png" -an -filter_complex "$join,scale=$w:$h:flags=lanczos,format=rgb24[v];[1:v]format=gray[m];[v][m]alphamerge=shortest=1,format=rgba" -r 24 -compression_level 1 "$t/$1/%04d.png"
  # Chaque image est complète (kmax=1) : sinon, le noir garde un fantôme de ce qui le précède.
  python3 -I - "$t/$1" "$images/$1.webp" "$2" <<'PY'
import sys, glob
from PIL import Image
files = sorted(glob.glob(sys.argv[1] + '/*.png')); frames = (Image.open(f) for f in files); first = next(frames)
first.save(sys.argv[2], save_all=True, append_images=frames, duration=[round((i + 1) * 1000 / 24) - round(i * 1000 / 24) for i in range(len(files))], loop=0, quality=int(sys.argv[3]), method=4, kmin=0, kmax=1)
PY
}
# Le nom d'abord : c'est lui qu'on voit en arrivant. Puis le noir, la goutte, et il renaît.
boucle film-nom 82 562,647 482,561 & boucle film-annonces 80 208,345 & boucle film-gestes 80 346,477 & wait
# L'affiche qui ouvre le film, et l'aperçu à mettre dans Settings › Social preview.
ffmpeg -y -v error -ss 8.15 -i "$film" -frames:v 1 -update 1 "$t/affiche.png"
ffmpeg -y -v error -ss 24.6 -i "$film" -vf "crop=2144:1072,scale=1280:640:flags=lanczos" -frames:v 1 -q:v 2 -update 1 "$images/apercu.jpg"
node affiche.js "$t/affiche.png" "$t/film.png" $w $h $r
ffmpeg -y -v error -i "$t/film.png" -c:v libwebp -q:v 90 "$images/film.webp"
ls -l "$images"/film*.webp "$images/apercu.jpg"

# Le trailer

98 secondes, 2560 × 1440, 60 images par seconde. Tout est fabriqué par le code de ce dossier : aucune image de stock, aucun son enregistré, aucune musique sous droits.

```bash
./faire.sh                       # le film complet, dans build/trailer
./faire.sh /tmp/essai 720 10     # un brouillon rapide
node filmer.js /tmp/vues --images 12.5,44   # quelques images seulement
```

| Fichier | Rôle |
|---|---|
| `monde.js` | le MacBook, le fond d'écran, le verre et les halos (WebGL) |
| `icones.js` | les pictogrammes, dessinés à la main |
| `ile.js` | les ressorts de SwiftUI, les tailles et les couleurs de l'app |
| `film.js` | le scénario : caméras, pages, textes, instants des bruitages |
| `filmer.js` | filme la page image par image |
| `musique.js` | compose la musique et pose les bruitages |

L'interface est **recréée** d'après le code Swift, pas filmée : si l'app change, `ile.js` et `film.js` sont à reprendre. Les morceaux, messages et sessions montrés sont inventés. Le texte est en Inter ; sur un Mac, la vraie app utilise SF Pro.

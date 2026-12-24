# Le trailer

Deux films partagent ce dossier : le trailer rapide, décrit ici, et un film lent, dans `verre/` (voir plus bas).

67 secondes, 2560 × 1440, 60 images par seconde, 136 battements par minute. Tout est fabriqué par le code de ce dossier : aucune image de stock, aucun son enregistré, aucune musique sous droits.

```bash
./faire.sh                       # le film complet, dans build/trailer
./faire.sh /tmp/essai 720 10     # un brouillon rapide
node filmer.js /tmp/vues --images 12.5,44   # quelques images seulement
node filmer.js /tmp/essai --bouge            # seulement les passages rapides, avec leur flou
```

| Fichier | Rôle |
|---|---|
| `monde.js` | le MacBook, le fond d'écran, le verre et les halos (WebGL) |
| `icones.js` | les pictogrammes, dessinés à la main |
| `ile.js` | les ressorts de SwiftUI, les tailles et les couleurs de l'app |
| `logotype.js` | le nom « aero notch », dessiné d'un seul trait |
| `film.js` | le scénario : caméras, pages, textes, instants des bruitages, et `MONTAGE`, qui cale chaque scène sur un temps de la musique |
| `filmer.js` | filme la page image par image, avec le flou des mouvements rapides |
| `musique.js` | compose la musique et pose les bruitages |

L'interface est **recréée** d'après le code Swift, pas filmée : si l'app change, `ile.js` et `film.js` sont à reprendre. Les morceaux, messages et sessions montrés sont inventés. Le texte est en Inter ; sur un Mac, la vraie app utilise SF Pro. Le film vouvoie le spectateur, y compris dans l'interface, alors que l'app tutoie.

## Le film lent, dans `verre/`

67 secondes aussi, mais l'inverse : une encoche, une goutte de verre, trois moments seulement (la musique, un message, le silence), puis le nom. Presque pas de musique : cinq notes, et du bruitage.

```bash
verre/faire.sh                                                        # dans build/trailer-verre
node filmer.js /tmp/vues --page verre/index.html --images 16.5,62.6   # quelques images seulement
```

| Fichier | Rôle |
|---|---|
| `verre/monde.js` | le verre épais (réfraction, reflets d'une lampe, goutte), les plis du fond, le nom en relief |
| `verre/film.js` | le scénario, en secondes ; la caméra, la lumière et la lampe suivent des courbes continues |
| `verre/son.js` | les impacts, le verre frotté ou frappé, l'air, la salle (une convolution) et les silences |

La goutte et les ondes du fond sont une liberté du film : l'app utilise le Liquid Glass de macOS, elle ne goutte pas.

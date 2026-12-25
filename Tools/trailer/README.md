# Le trailer

Deux films partagent ce dossier : le trailer rapide, décrit ici, et « La goutte », dans `verre/` (voir plus bas).

67 secondes, 2560 × 1440, 60 images par seconde, 136 battements par minute. Tout est fabriqué par le code de ce dossier : aucune image de stock, aucun son enregistré, aucune musique sous droits. (« La goutte » emploie, elle, de vrais enregistrements.)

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

L'interface est **recréée** d'après le code Swift, pas filmée : si l'app change, `ile.js` et `film.js` sont à reprendre. Les morceaux, artistes, pochettes, messages et sessions montrés sont inventés : ne pas y mettre un vrai disque sans l'accord de ses ayants droit. Le texte est en Inter ; sur un Mac, la vraie app utilise SF Pro. Le film vouvoie le spectateur, y compris dans l'interface, alors que l'app tutoie.

## « La goutte », dans `verre/`

**[Voir le film](../../docs/video/AeroNotch-goutte.mp4)** (version légère, 1920 × 804). Sons : Salamander Grand Piano d'Alexander Holm et tonejs-instruments (CC BY 3.0, modifiés), Sonic Pi / Freesound (CC0), ion.sound et Tuna (MIT) ; le détail est dans [SONS.md](verre/SONS.md).

27 secondes, 2560 × 1072 (cinémascope), 24 images par seconde. Tout se passe devant le Mac : une goutte pend au-dessus de l'encoche, tombe dessus, et sa couronne se couche pour devenir la barre, sans coupe. Ensuite, le film a un tempo (120 battements par minute) : chaque coupe tombe sur un temps. Puis les gestes du trackpad prennent la main : deux touches ouvrent Mission Control, trois coupent le micro (la lueur rouge de l'app monte alors au bas de l'écran), un doigt monte le volume (celui du film aussi), un autre baisse la luminosité jusqu'au noir. Une dernière goutte apparaît, tombe au milieu de l'écran, le rallume, et le nom naît de l'impact, sans coupe jusqu'à la fin.

```bash
verre/faire.sh                                                                    # dans build/trailer-verre
node filmer.js /tmp/vues --page verre/index.html --cadre 804 --images 7.7,10.6    # quelques images seulement
verre/vitrine.sh                                                                  # les images animées du README, tirées du film
```

| Fichier | Rôle |
|---|---|
| `verre/goutte.js` | la goutte et la couronne, en trois dimensions dans la scène du Mac : un rayon par pixel, qui réfracte l'écran ; la couronne finit sur le contour exact de la barre |
| `verre/monde.js` | l'écran : le verre de l'encoche, les plis du fond, le nom en relief |
| `verre/optique.js` | l'objectif : obturateur, profondeur de champ, halo, traînées anamorphiques, vignettage, grain |
| `verre/film.js` | le découpage : `CUT` donne l'instant de chaque plan, `PLANS` et `SHOTS` les caméras |
| `verre/son.js` | la bande-son, montée à partir de vrais enregistrements |
| `verre/vitrine.sh`, `verre/affiche.js` | les boucles, l'affiche et l'aperçu de la page d'accueil du dépôt (`docs/images/film*.webp`, `apercu.jpg`) |
| `verre/sons.txt`, `verre/SONS.md` | la liste des enregistrements, leurs auteurs, leurs licences, et **la ligne de crédits à joindre au film quand il est publié** |

La goutte et les ondes du fond sont une liberté du film : l'app utilise le Liquid Glass de macOS, elle ne goutte pas.

Une première version, plus lente et au son entièrement calculé, reste dans l'historique Git (`verre/`, avant ce découpage).

# Guide d'utilisation

- [Installer, mettre à jour, désinstaller](#installer-mettre-à-jour-désinstaller)
- [Se servir de l'encoche](#se-servir-de-lencoche)
- [Lecture](#lecture)
- [Fichiers](#fichiers)
- [Outils](#outils)
- [Raccourcis du trackpad](#raccourcis-du-trackpad)
- [Notifications](#notifications)
- [Micro coupé](#micro-coupé)
- [Volume et luminosité](#volume-et-luminosité)
- [Branchements et réseau](#branchements-et-réseau)
- [Alertes](#alertes)
- [Claude Code](#claude-code)
- [Réglages](#réglages)
- [Questions fréquentes](#questions-fréquentes)

## Installer, mettre à jour, désinstaller

**Installer** : ouvrir [Aero-Notch.dmg](https://github.com/Nintai08/AeroNotch/releases/latest/download/Aero-Notch.dmg) et glisser l'app dans Applications. Au premier lancement, macOS la bloque : Réglages Système › Confidentialité et sécurité › **Ouvrir quand même**.

**Mettre à jour** : quitter l'app (clic droit sur l'encoche ouverte), puis refaire la même chose avec le nouvel installeur et choisir **Remplacer**. Les réglages sont gardés. L'app ne se met pas à jour seule.

**Désinstaller** : quitter l'app, puis la mettre à la corbeille. Pour tout effacer, enlever aussi de `~/Library` :

- `Preferences/fr.alexismarx.aeronotch.plist`, les réglages ;
- `Application Support/Aero Notch`, les logos des sites ;
- `Application Support/fr.alexismarx.aeronotch`, à regarder avant : des fichiers convertis peuvent y être rangés.

L'utilisation de l'app est soumise aux [conditions d'utilisation](CONDITIONS.md).

## Se servir de l'encoche

Poser la souris sur l'encoche l'ouvre, l'enlever la referme. La traverser rapidement ne fait rien.

Le panneau ouvert a trois onglets à gauche (**Lecture**, **Fichiers**, **Outils**) et deux boutons à droite : **Claude**, s'il y a des sessions ouvertes, et l'**œil barré**, qui masque l'encoche.

Masquée, elle ne montre plus rien jusqu'à ce que la souris repasse sur l'encoche noire. Les notifications retournent alors dans le coin de l'écran.

Quand plusieurs choses arrivent en même temps, la plus importante passe d'abord :

1. une note en cours d'écriture ou un fichier qu'on dépose ;
2. le volume ou la luminosité ;
3. le panneau ouvert ;
4. une notification, puis un branchement ou une alerte ;
5. l'annonce d'un morceau, la lecture ou un temps en cours ;
6. les sessions Claude Code actives.

## Lecture

- L'annonce d'un nouveau morceau dure 4 secondes : pochette ou miniature, titre, artiste ou chaîne. Restent ensuite l'image et les barres du son.
- En pause ou sans lecture, l'encoche redevient invisible. Pour une vidéo en plein écran, elle s'efface après l'annonce.
- Un clic sur la pochette ouvre l'app qui joue.
- Quatre raccourcis : nouvelle note, capture d'écran, micro, mode clair ou sombre.
- **Note** : ⌘↩ la range dans l'app Notes, Échap annule.

Un lecteur qui n'annonce rien à macOS est tout de même repéré s'il fait du son, mais sans durée ni commandes.

## Fichiers

Glisser un fichier vers l'encoche l'ouvre sur deux cases : **Garder ici** et **AirDrop**.

- Un clic choisit un fichier ; le tirer hors de l'encoche en dépose une copie ailleurs.
- **Convertir**, **AirDrop**, **Finder**, **Retirer**. Retirer enlève le fichier de l'encoche, jamais du Mac.
- Le résultat d'une conversion est placé à côté de l'original, sans le remplacer.

| Type | Conversions et actions |
|---|---|
| Image | PNG, JPEG, HEIC, AVIF, TIFF, GIF, BMP, PDF, réduire, détourer, lire le texte, retirer les infos cachées |
| Vidéo | MP4, MOV, M4V, HEVC, son seul, première image, réduire |
| Son | M4A, WAV, AIFF, FLAC |
| PDF | Texte, lire le texte d'un scan, pages en PNG ou JPEG |
| Document et texte | PDF, Word, RTF, ODT, HTML, texte (selon le type de départ) |
| Archive ZIP | Extraire |

Tous les types, sauf les archives, peuvent aussi être compressés en ZIP.

## Outils

- **Minuteur** : une règle à faire glisser, de 1 minute à 3 heures. Elle retient la dernière durée.
- **Chrono** : centièmes et tours. Il continue même après un redémarrage de l'app.
- **Batteries** : le Mac et les appareils Bluetooth qui donnent leur niveau, écouteur par écouteur s'ils diffèrent.
- **Mémoire** : la part utilisée, comme dans le Moniteur d'activité, et les trois apps les plus lourdes.
- **Concentration** : aucune notification ne s'affiche pendant la durée choisie. À la fin, l'encoche dit combien ont attendu, et de quelles apps. Elles restent dans le Centre de notifications. Les alertes avec boutons passent, et le son des notifications n'est pas coupé.
- **Raccourcis** : les gestes du trackpad, ci-dessous.

<img src="images/batteries.jpg" width="560" alt="Batteries du Mac et des appareils connectés">

Un temps en cours reste visible à côté de l'encoche. S'il y en a plusieurs, l'ordre est : minuteur, chrono, concentration.

## Raccourcis du trackpad

Dans **Outils › Raccourcis**, cliquer sur un coin ou un bord du trackpad dessiné, choisir le geste sous le dessin, puis l'action. Le dessin montre le doigt en direct. **Enlever**, ou un clic sur l'action cochée, vide l'emplacement.

Chaque coin répond à **deux** et à **trois touches** ; chaque bord à un doigt **glissé** et à **deux touches**. Cela fait 16 emplacements.

| Endroit | Geste | Au départ |
|---|---|---|
| Coin haut gauche | Double touche | Mission Control |
| Coin haut droit | Double touche | Capture d'écran |
| Coin bas gauche | Double touche | Voir le bureau |
| Coin bas droit | Double touche | Apps |
| Bord gauche | Glisser | Luminosité de l'écran |
| Bord droit | Glisser | Volume |
| Bord du haut | Glisser | Lumière du clavier |
| Bord du bas | Glisser | Rien |

Les trois touches et les doubles touches contre un bord sont vides au départ. Si un coin a les deux gestes, l'action de deux touches attend un tiers de seconde, le temps de savoir si une troisième arrive.

| Famille | Actions |
|---|---|
| Fenêtres | Mission Control, fenêtres de l'app, bureau, Apps, Spotlight, app précédente, moitiés gauche, droite, haute et basse, agrandir, centrer, plein écran, bureau à gauche ou à droite, réduire, masquer l'app ou les autres, fermer, quitter |
| Son et musique | J'aime ce morceau, lecture ou pause, suivant, précédent, reculer ou avancer de 10 s, ouvrir le lecteur, couper le son, couper le micro, changer de sortie |
| Mac | Mode sombre, Night Shift, True Tone, garder allumé, économiseur, éteindre l'écran, verrouiller, suspendre, Wi-Fi, Bluetooth, notifications, centre de contrôle, réglages |
| Captures et fichiers | Capture, tout l'écran, une zone, copier une zone, copier un texte vu à l'écran, copier une couleur, AirDrop, Téléchargements, corbeille |
| Édition et onglets | Copier, coller, coller sans style, annuler, rétablir, tout sélectionner, rechercher, emojis, actualiser, nouvel onglet, rouvrir l'onglet, onglet suivant ou précédent |
| Encoche | Note, minuteur, chronomètre, concentration, ouvrir l'encoche, fichiers, batteries, mémoire, sessions Claude, masquer |
| Apps et Raccourcis | N'importe quelle app installée, n'importe quel raccourci de l'app Raccourcis |

- **J'aime ce morceau** marche avec Spotify et Musique. Spotify passe devant un court instant pour recevoir son propre raccourci (⌥⇧B), puis tout revient en place. Sur un morceau déjà aimé, le geste enlève le j'aime.
- Ranger une fenêtre deux fois au même endroit la remet comme elle était.
- Ranger une fenêtre ou taper une touche demande l'autorisation Accessibilité ; le Bluetooth demande la sienne au premier usage.
- « Garder allumé » dure jusqu'au geste suivant, ou jusqu'à ce que l'app soit quittée.

En glissant sur un bord : volume, luminosité, clavier, avancer dans le morceau, niveau du micro.

Il s'agit de *toucher*, sans enfoncer. Un geste est ignoré avec deux doigts, avec la paume, juste après une touche du clavier, quand on clique vraiment, et pendant un jeu en plein écran.

## Notifications

- Elles s'affichent dans l'encoche à la place du coin de l'écran. Un clic ouvre l'app ; laisser la souris dessus les retient.
- Si plusieurs arrivent ensemble, chacune passe à son tour.
- Celle d'un site, reçue par un navigateur, montre le nom et le logo de ce site.
- Celles qui ont des boutons restent aussi dans leur coin, pour pouvoir y répondre.

Demande l'autorisation Accessibilité.

## Micro coupé

Une lueur rouge, fine et douce, reste en bas de chaque écran tant que le micro est coupé, quelle que soit l'app qui l'a coupé dans macOS. Le bouton muet d'une app d'appel ne coupe que cette app : macOS ne le voit pas, la lueur non plus. Elle se cache pendant un jeu en plein écran, et pendant une vidéo en plein écran si aucune app n'écoute le micro.

## Volume et luminosité

- Une barre sous l'encoche remplace la bulle de macOS. ⌥⇧ règle par quarts de cran.
- Elle se glisse à la souris. L'encoche attend qu'elle parte pour s'ouvrir.
- Encoche masquée, ou jeu en plein écran : les touches retournent à macOS.

Demande l'autorisation Accessibilité.

## Branchements et réseau

- **Appareils** : chargeur, appareil USB, disque, écran, casque, souris, clavier, manette. Un appareil Bluetooth d'un autre genre (montre, imprimante) n'est pas vu.
- **Wi-Fi et Ethernet** : nom du réseau, public (sans mot de passe) ou privé, temps de réponse et débit. Si le réseau demande de se connecter (hôtel, gare), un bouton ouvre sa page, puis le test reprend seul.
- **Partage de connexion d'un iPhone** : animation à part et test plus léger, 4 Mo au lieu de 25 au plus. En mode données réduites, aucun test de débit.

## Alertes

| Alerte | Seuil |
|---|---|
| Batterie faible | 10 % |
| Le Mac chauffe | 95 °C, deux fois de suite |
| Mémoire saturée | Signalée par macOS |
| Disque presque plein | Moins de 10 Go libres |
| App gourmande en arrière-plan | Plus de 1,5 W, sur batterie |
| Son trop fort | Casque sans fil à 80 % pendant 10 secondes, 4 secondes à partir de 95 % |

Le bouton quitte l'app en cause (jamais Terminal ni le Finder), baisse le son à 60 %, ou montre où regarder.

## Claude Code

Le bouton Claude apparaît si une session tourne dans un terminal. La page montre pour chacune si elle travaille, attend une réponse ou se repose, avec sa mémoire et son énergie, programmes lancés compris. Un clic sur une ligne montre sa fenêtre de Terminal.

Le **carré rouge** arrête ce qu'un Claude est en train de faire, comme la touche Échap. Rien n'est fermé : sa fenêtre et sa conversation restent là, et les commandes qu'il a laissées tourner continuent. Il marche avec Terminal ; macOS demande l'autorisation au premier clic.

Au repos, quand rien d'autre ne s'affiche, l'encoche montre une étoile et le nombre de Claude au travail. Ceux qui sont ouverts sans rien faire ne comptent pas.

## Réglages

Clic droit sur l'encoche ouverte : autorisations, notifications, bannière de macOS en plus, nom du Wi-Fi, sessions Claude au repos, son et luminosité, raccourcis du trackpad, lueur du micro coupé, alertes, fond d'écran autour de l'encoche en plein écran, ouverture au démarrage, quitter.

## Questions fréquentes

**Les notifications d'une app n'apparaissent pas.** Vérifier qu'elle est autorisée dans Réglages Système › Notifications. macOS ne transmet rien des apps coupées.

**Les SMS n'arrivent pas.** Ils doivent d'abord arriver sur le Mac : sur l'iPhone, Réglages › Apps › Messages › Transfert de SMS.

**Le nom du Wi-Fi manque.** macOS ne le donne qu'avec l'autorisation Localisation. L'app ne demande jamais la position elle-même.

**Un geste du trackpad se déclenche tout seul.** Mettre « Rien » à cet endroit, ou tout éteindre au clic droit.

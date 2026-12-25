<div align="center">

<img src="docs/images/logo.png" width="128" alt="Logo d'Aero Notch">

# Aero Notch

**L'encoche du MacBook devient utile : musique, notifications, fichiers, outils et raccourcis, dans un verre presque invisible.**

<a href="https://github.com/Nintai08/AeroNotch/releases/latest/download/Aero-Notch.dmg"><img src="docs/images/telecharger.png" width="360" alt="Télécharger Aero Notch pour Mac"></a>

[![Version](https://img.shields.io/badge/version-0.9.3-3b82f6)](https://github.com/Nintai08/AeroNotch/releases/latest)
![macOS](https://img.shields.io/badge/macOS-26%2B-111111)
![Swift](https://img.shields.io/badge/Swift-6.2-f05138)
[![Licence](https://img.shields.io/badge/licence-MIT%20%2B%20Commons%20Clause-8b5cf6)](docs/CONDITIONS.md)

[Installer](#installer) · [Guide](docs/GUIDE.md) · [Conditions d'utilisation](docs/CONDITIONS.md) · [Architecture](docs/ARCHITECTURE.md) · [Historique](CHANGELOG.md)

<img src="docs/images/annonce.jpg" width="640" alt="L'encoche s'agrandit et annonce un nouveau morceau">

</div>

## Installer

**Il faut** un MacBook avec encoche, une puce Apple et macOS 26 ou plus récent.

1. **[Télécharger Aero-Notch.dmg](https://github.com/Nintai08/AeroNotch/releases/latest/download/Aero-Notch.dmg)** et l'ouvrir.
2. **Glisser** Aero Notch dans Applications, puis lancer l'app.
3. **Autoriser** l'app au premier lancement : Réglages Système › Confidentialité et sécurité › **Ouvrir quand même**.

<div align="center"><img src="docs/images/installeur.webp" width="640" alt="Fenêtre de l'installeur : glisser Aero Notch dans Applications"></div>

> [!NOTE]
> L'étape 3 n'est à faire qu'une fois. macOS bloque l'app parce qu'elle n'est pas validée par Apple (notarisée), ce qui demande un compte développeur payant.

<details>
<summary><b>Versions précédentes</b></summary>

| Version | Contenu | Téléchargement |
|---|---|---|
| 0.9.1 | Page des raccourcis plus grande | [Aero-Notch.dmg](https://github.com/Nintai08/AeroNotch/releases/download/v0.9.1/Aero-Notch.dmg) |
| 0.9.0 | Lueur du micro et 74 actions | [Aero-Notch.dmg](https://github.com/Nintai08/AeroNotch/releases/download/v0.9.0/Aero-Notch.dmg) |
| 0.8.1 | Installeur et licence | [Aero-Notch.dmg](https://github.com/Nintai08/AeroNotch/releases/download/v0.8.1/Aero-Notch.dmg) |
| 0.8.0 | Raccourcis du trackpad | [Aero-Notch-0.8.0.zip](https://github.com/Nintai08/AeroNotch/releases/download/v0.8.0/Aero-Notch-0.8.0.zip) |
| 0.7.4 | Menu d'outils, avant les raccourcis | [Aero-Notch-0.7.4.zip](https://github.com/Nintai08/AeroNotch/releases/download/v0.7.4/Aero-Notch-0.7.4.zip) |
| 0.6.1 | Avant le menu d'outils | [Aero-Notch-0.6.1.zip](https://github.com/Nintai08/AeroNotch/releases/download/v0.6.1/Aero-Notch-0.6.1.zip) |

</details>

Pour la fabriquer soi-même : [Compiler depuis les sources](#compiler-depuis-les-sources).

## En bref

Sur un MacBook, l'encoche ne sert à rien. Aero Notch la fait vivre comme la Dynamic Island d'un iPhone : elle s'agrandit quand il se passe quelque chose, montre l'essentiel, puis disparaît. Quand il n'y a rien à dire, elle est invisible.

- **Native** : Swift, SwiftUI et AppKit, sans aucune dépendance externe.
- **Discrète** : pas d'icône dans le Dock, et rien ne s'affiche par-dessus un jeu en plein écran.
- **Privée** : pas de compte, pas de statistiques, aucune donnée collectée. Voir [Confidentialité](#confidentialité).
- **Gratuite, code ouvert** : libre à chacun de l'utiliser, de la modifier et de la partager. Personne ne peut la vendre. Voir [Licence](#licence).

## Ce qu'elle fait

### Musique et vidéo

L'encoche annonce chaque nouveau morceau, prend la couleur de la pochette, puis garde l'image et les barres du son de chaque côté. Elle reconnaît toute lecture annoncée à macOS : Musique, Spotify, YouTube dans un navigateur, films.

| Panneau ouvert | Pendant l'écoute |
|---|---|
| <img src="docs/images/lecture.jpg" alt="Lecteur complet avec barre d'avancement et raccourcis"> | <img src="docs/images/compact.jpg" alt="Pochette et barres du son de chaque côté de l'encoche"> |

### Notifications, son et luminosité

Les notifications s'affichent dans l'encoche au lieu du coin de l'écran. Celles d'un site reçues par un navigateur portent le nom et le logo du site, pas ceux du navigateur. Les barres de volume et de luminosité passent devant tout le reste et se glissent à la souris.

| Notification | Volume |
|---|---|
| <img src="docs/images/message.jpg" alt="Un message affiché dans l'encoche"> | <img src="docs/images/volume.jpg" alt="Barre de volume sous l'encoche"> |

### Raccourcis du trackpad

**Deux ou trois touches dans un coin**, ou deux contre un bord, lancent une action parmi 75 : aimer le morceau en cours, ranger une fenêtre, prendre une capture, copier un texte vu à l'écran, couper le micro… ou une app, ou un raccourci de l'app Raccourcis. Un **doigt glissé le long d'un bord** règle le volume, l'écran, la lumière du clavier, le morceau ou le micro. L'effet sort du bord de l'écran, là où le geste a eu lieu.

<img src="docs/images/raccourcis.jpg" alt="Page de réglage des coins et des bords du trackpad">

| Glisser sur un bord | Double touche dans un coin |
|---|---|
| <img src="docs/images/bord.jpg" width="330" alt="Barre de volume qui sort du bord droit de l'écran"> | <img src="docs/images/coin.jpg" width="420" alt="Mission Control annoncé dans le coin de l'écran"> |

### Micro coupé

Tant que le micro est coupé, une lueur rouge très fine reste en bas de l'écran.

<img src="docs/images/micro.jpg" alt="Lueur rouge, fine et douce, tout en bas de l'écran">

### Outils

Minuteur à règle, chronomètre avec tours, batteries du Mac et des appareils Bluetooth, mémoire, et un mode Concentration qui retient les notifications.

| Menu des outils | Minuteur |
|---|---|
| <img src="docs/images/outils.jpg" alt="Les six outils"> | <img src="docs/images/minuteur.jpg" alt="Règle du minuteur, à faire glisser"> |

### Fichiers

Un fichier glissé vers l'encoche y reste à portée de main. Il se convertit, s'envoie par AirDrop ou se retrouve dans le Finder. Images, vidéos, sons, PDF, documents et archives sont pris en charge, tout se fait sur le Mac.

<img src="docs/images/fichiers.jpg" width="640" alt="Deux fichiers posés dans l'encoche">

### Branchements et alertes

Une animation pour chaque chargeur, casque, disque, écran, clavier, souris ou manette. À la connexion Wi-Fi : le nom du réseau, public ou privé, et son débit mesuré en 2 à 3 secondes. Des alertes préviennent quand le Mac chauffe, manque de mémoire ou de place, ou quand le son est trop fort dans un casque.

| Casque connecté | Alerte |
|---|---|
| <img src="docs/images/casque.jpg" alt="AirPods connectés, avec leur batterie"> | <img src="docs/images/alerte.jpg" alt="Alerte de surchauffe, avec un bouton pour quitter l'app en cause"> |

### Claude Code

Si des sessions Claude Code tournent dans des terminaux, un bouton montre combien travaillent. Sa page dit lesquelles travaillent ou attendent une réponse, et ce qu'elles consomment. Un clic amène à la bonne fenêtre ; le carré rouge arrête le travail en cours sans rien fermer.

<img src="docs/images/claude.jpg" width="640" alt="Trois sessions Claude Code, leur mémoire et leur énergie">

## Compiler depuis les sources

Les outils en ligne de commande d'Apple suffisent (`xcode-select --install`), Xcode n'est pas nécessaire.

```bash
./build.sh             # vérifications, puis version d'essai dans build/
./build.sh --install   # version finale, installée dans /Applications et lancée
./build.sh --dmg       # version finale et son installeur, build/Aero-Notch.dmg
```

Sans le certificat local de l'auteur, l'app est signée « ad hoc » : elle fonctionne, mais macOS redemande les autorisations après chaque nouvelle compilation. Pour utiliser son propre certificat : `IDENTITY="Mon certificat" ./build.sh`.

## Autorisations

Toutes sont facultatives. Sans elles, seules les fonctions concernées manquent.

| Autorisation | Sert à |
|---|---|
| Accessibilité | Lire les notifications qui arrivent, prendre les touches de volume et de luminosité |
| Localisation | Connaître le nom du Wi-Fi : macOS ne le donne qu'ainsi. La position n'est jamais demandée |
| Automatisation (Notes, Terminal, Musique) | Ranger une note dans Notes, montrer ou arrêter une session Claude Code, aimer un morceau dans Musique |

## Confidentialité

- Le contenu des notifications est affiché puis oublié. Rien n'est enregistré.
- La lecture du trackpad ne garde rien : chaque image sert à reconnaître le geste, puis disparaît.
- Côté clavier, seules les touches spéciales (volume, luminosité) sont interceptées. L'app vérifie aussi *quand* une touche a été pressée, jamais laquelle, pour ignorer la main qui frôle le trackpad.
- Les conversions de fichiers se font sur le Mac.
- Deux usages du réseau, et rien d'autre : le test de connexion, vers les serveurs d'Apple (`captive.apple.com`, `mensura.cdn-apple.com`), et le logo d'un site qui envoie une notification, demandé à ce site sans cookie ni compte, puis gardé sur le Mac.

## Limites connues

- **Fonctions privées de macOS.** Le verre net, la lecture en cours, le trackpad et la lumière du clavier n'ont pas d'accès officiel. Une mise à jour de macOS peut les casser, et l'app ne peut pas être proposée sur l'App Store.
- **Notifications de l'iPhone.** L'app sait les afficher, mais elles dépendent de la recopie de l'iPhone, qu'Apple ne propose pas dans l'Union européenne.
- **Notifications coupées.** Une app sans notifications dans Réglages Système n'apparaît pas non plus dans l'encoche.
- **Matériel.** Développée et essayée sur un seul Mac, un MacBook Air M3 sous macOS 26.5.
- **Gestes du trackpad.** Arrivés avec la 0.8.0, complétés par la 0.9.0 : vérifiés avec des gestes simulés, leur sensibilité peut encore changer.
- **Langue.** L'interface n'existe qu'en français.

## Organisation du dépôt

```
Sources/NotchCore     Les règles : quoi montrer, quand, à quelle taille. Sans écran ni horloge.
Sources/AeroNotch     L'app : fenêtres, vues, lecture du système.
Sources/CoreChecks    295 vérifications des règles, lancées à chaque compilation.
Assistant/            Petite bibliothèque qui lit le morceau en cours.
Tools/                Installeur, logo et images de la documentation, générés par du code.
docs/                 Guide, conditions d'utilisation, architecture, images.
```

Le détail est dans [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Pour signaler une panne ou proposer une modification : [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

© 2026 Alexis Marx. Licence [MIT + Commons Clause](LICENSE).

| Utiliser | Modifier | Partager gratuitement | Vendre |
|:---:|:---:|:---:|:---:|
| ✅ Oui | ✅ Oui | ✅ Oui, avec la licence | ❌ Non |

Tout est expliqué en français dans les [conditions d'utilisation](docs/CONDITIONS.md).

Projet indépendant, sans lien avec Apple ni Anthropic. macOS, MacBook, AirPods, AirDrop et Dynamic Island sont des marques d'Apple Inc. ; Claude est une marque d'Anthropic. Les morceaux, messages et sessions visibles sur les images sont inventés.

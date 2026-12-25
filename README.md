<div align="center">

<a href="docs/video/AeroNotch-goutte.mp4"><img src="docs/images/film-nom.webp" width="100%" alt="Une goutte de verre tombe au milieu d'un écran noir, l'allume, et le nom aero notch naît de l'impact"></a>

# Votre encoche prend vie.

**Sur un MacBook, l'encoche ne sert à rien. Aero Notch en fait une goutte de verre :<br>elle s'ouvre quand il se passe quelque chose, montre l'essentiel, puis disparaît.**

<a href="https://github.com/Nintai08/AeroNotch/releases/latest/download/Aero-Notch.dmg"><img src="docs/images/telecharger.png" width="360" alt="Télécharger Aero Notch pour Mac"></a>

[![Version](https://img.shields.io/badge/version-0.9.3-3b82f6)](https://github.com/Nintai08/AeroNotch/releases/latest)
![macOS](https://img.shields.io/badge/macOS-26%2B-111111)
![Swift](https://img.shields.io/badge/Swift-6.2-f05138)
[![Licence](https://img.shields.io/badge/licence-MIT%20%2B%20Commons%20Clause-8b5cf6)](docs/CONDITIONS.md)

[Installer](#installer) · [Guide](docs/GUIDE.md) · [Confidentialité](#confidentialité) · [Architecture](docs/ARCHITECTURE.md) · [Historique](CHANGELOG.md)

<a href="docs/video/AeroNotch-goutte.mp4"><img src="docs/images/film.webp" width="100%" alt="Voir le film : 27 secondes, avec le son"></a>

</div>

| Native | Discrète | Privée | Gratuite |
|:---:|:---:|:---:|:---:|
| Swift, SwiftUI et AppKit. Aucune dépendance externe. | Pas d'icône dans le Dock. Rien par-dessus un jeu en plein écran. | Pas de compte, pas de statistiques, aucune donnée collectée. | Code ouvert, à modifier et à partager. Personne ne peut la vendre. |

## Elle parle quand il faut

<img src="docs/images/film-annonces.webp" width="100%" alt="Un morceau, un message, des écouteurs puis un chargeur s'annoncent tour à tour dans l'encoche">

- **La musique** : chaque nouveau morceau s'annonce, et le verre prend la couleur de la pochette. Musique, Spotify, YouTube dans un navigateur, films.
- **Les messages** : les notifications arrivent dans l'encoche, plus dans le coin de l'écran. Celles d'un site portent son nom et son logo, pas ceux du navigateur.
- **Les branchements** : une animation pour chaque chargeur, casque, disque, écran, clavier, souris ou manette.
- **Le Wi-Fi** : le nom du réseau, public ou privé, et son débit mesuré en 2 à 3 secondes.
- **Les alertes** : le Mac chauffe, manque de mémoire ou de place, le son est trop fort dans le casque.

## Le trackpad devient une télécommande

<img src="docs/images/film-gestes.webp" width="100%" alt="Deux touches ouvrent Mission Control, trois touches coupent le micro, un doigt sur un bord règle le volume puis la luminosité">

- **Deux ou trois touches** dans un coin, ou deux contre un bord : une action parmi 75. Ranger une fenêtre, aimer le morceau, copier un texte vu à l'écran, couper le micro… ou une app, ou un raccourci de l'app Raccourcis.
- **Un doigt le long d'un bord** : le volume, l'écran, la lumière du clavier, le morceau ou le micro.
- **Micro coupé ?** Une lueur rouge très fine reste en bas de l'écran tant qu'il l'est.

Chaque coin et chaque bord se règle dans l'encoche :

<img src="docs/images/raccourcis.jpg" width="100%" alt="Page de réglage des coins et des bords du trackpad">

<sub>Les images animées et l'affiche viennent du film, recréé d'après l'app. Les autres montrent l'app elle-même, avec un contenu inventé.</sub>

## Et elle s'ouvre en grand

<table>
<tr>
<td width="50%" valign="top"><img src="docs/images/lecture.jpg" alt="Lecteur complet avec barre d'avancement et raccourcis"><br><b>Un lecteur complet.</b> Puis la pochette et les barres du son restent de chaque côté de l'encoche.</td>
<td width="50%" valign="top"><img src="docs/images/fichiers.jpg" alt="Deux fichiers posés dans l'encoche"><br><b>Un fichier posé là reste à portée de main.</b> Il se convertit, sur le Mac, ou part par AirDrop.</td>
</tr>
<tr>
<td valign="top"><img src="docs/images/minuteur.jpg" alt="Règle du minuteur, à faire glisser"><br><b>Un minuteur à faire glisser.</b> Et un chronomètre, la mémoire, un mode Concentration qui retient les notifications.</td>
<td valign="top"><img src="docs/images/batteries.jpg" alt="Batteries du Mac et des appareils Bluetooth"><br><b>Toutes les batteries.</b> Celle du Mac et celles des appareils Bluetooth.</td>
</tr>
<tr>
<td valign="top"><img src="docs/images/volume.jpg" alt="Barre de volume sous l'encoche"><br><b>Le son et la lumière.</b> Leurs barres passent devant tout le reste et se glissent à la souris.</td>
<td valign="top"><img src="docs/images/alerte.jpg" alt="Alerte de surchauffe, avec un bouton pour quitter l'app en cause"><br><b>Le Mac chauffe ?</b> L'alerte nomme l'app en cause, avec un bouton pour la quitter.</td>
</tr>
</table>

### Et pour qui code avec Claude

Un bouton montre combien de sessions Claude Code travaillent. Sa page dit lesquelles attendent une réponse et ce qu'elles consomment. Un clic amène à la bonne fenêtre ; le carré rouge arrête le travail en cours sans rien fermer.

<div align="center"><img src="docs/images/claude.jpg" width="640" alt="Trois sessions Claude Code, leur mémoire et leur énergie"></div>

**[Tout ce qu'elle sait faire, dans le guide →](docs/GUIDE.md)**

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

## Confidentialité

- Le contenu des notifications est affiché puis oublié. Rien n'est enregistré.
- La lecture du trackpad ne garde rien : chaque image sert à reconnaître le geste, puis disparaît.
- Côté clavier, seules les touches spéciales (volume, luminosité) sont interceptées. L'app vérifie aussi *quand* une touche a été pressée, jamais laquelle, pour ignorer la main qui frôle le trackpad.
- Les conversions de fichiers se font sur le Mac.
- Deux usages du réseau, et rien d'autre : le test de connexion, vers les serveurs d'Apple (`captive.apple.com`, `mensura.cdn-apple.com`), et le logo d'un site qui envoie une notification, demandé à ce site sans cookie ni compte, puis gardé sur le Mac.

## Autorisations

Toutes sont facultatives. Sans elles, seules les fonctions concernées manquent.

| Autorisation | Sert à |
|---|---|
| Accessibilité | Lire les notifications qui arrivent, prendre les touches de volume et de luminosité |
| Localisation | Connaître le nom du Wi-Fi : macOS ne le donne qu'ainsi. La position n'est jamais demandée |
| Automatisation (Notes, Terminal, Musique) | Ranger une note dans Notes, montrer ou arrêter une session Claude Code, aimer un morceau dans Musique |

## Limites connues

- **Fonctions privées de macOS.** Le verre net, la lecture en cours, le trackpad et la lumière du clavier n'ont pas d'accès officiel. Une mise à jour de macOS peut les casser, et l'app ne peut pas être proposée sur l'App Store.
- **Notifications de l'iPhone.** L'app sait les afficher, mais elles dépendent de la recopie de l'iPhone, qu'Apple ne propose pas dans l'Union européenne.
- **Notifications coupées.** Une app sans notifications dans Réglages Système n'apparaît pas non plus dans l'encoche.
- **Matériel.** Développée et essayée sur un seul Mac, un MacBook Air M3 sous macOS 26.5.
- **Gestes du trackpad.** Arrivés avec la 0.8.0, complétés par la 0.9.0 : vérifiés avec des gestes simulés, leur sensibilité peut encore changer.
- **Langue.** L'interface n'existe qu'en français.

## Compiler depuis les sources

Les outils en ligne de commande d'Apple suffisent (`xcode-select --install`), Xcode n'est pas nécessaire.

```bash
./build.sh             # vérifications, puis version d'essai dans build/
./build.sh --install   # version finale, installée dans /Applications et lancée
./build.sh --dmg       # version finale et son installeur, build/Aero-Notch.dmg
```

Sans le certificat local de l'auteur, l'app est signée « ad hoc » : elle fonctionne, mais macOS redemande les autorisations après chaque nouvelle compilation. Pour utiliser son propre certificat : `IDENTITY="Mon certificat" ./build.sh`.

## Organisation du dépôt

```
Sources/NotchCore     Les règles : quoi montrer, quand, à quelle taille. Sans écran ni horloge.
Sources/AeroNotch     L'app : fenêtres, vues, lecture du système.
Sources/CoreChecks    295 vérifications des règles, lancées à chaque compilation.
Assistant/            Petite bibliothèque qui lit le morceau en cours.
Tools/                Installeur, logo, images de la documentation et films, générés par du code.
docs/                 Guide, conditions d'utilisation, architecture, images, film.
```

Le détail est dans [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Pour signaler une panne ou proposer une modification : [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

© 2026 Alexis Marx. Licence [MIT + Commons Clause](LICENSE).

| Utiliser | Modifier | Partager gratuitement | Vendre |
|:---:|:---:|:---:|:---:|
| ✅ Oui | ✅ Oui | ✅ Oui, avec la licence | ❌ Non |

Tout est expliqué en français dans les [conditions d'utilisation](docs/CONDITIONS.md).

Projet indépendant, sans lien avec Apple ni Anthropic. macOS, MacBook, AirPods, AirDrop et Dynamic Island sont des marques d'Apple Inc. ; Claude est une marque d'Anthropic. Les morceaux, messages et sessions visibles sur les images sont inventés.

Sons du film : Salamander Grand Piano d'Alexander Holm et tonejs-instruments ([CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), modifiés), Sonic Pi / Freesound (CC0), ion.sound et Tuna (MIT). Le détail est dans [SONS.md](Tools/trailer/verre/SONS.md) ; le film lui-même est [fabriqué par du code](Tools/trailer/README.md).

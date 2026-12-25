# Architecture

## Vue d'ensemble

```mermaid
flowchart LR
  subgraph Système
    A[Lecture en cours]
    B[Notifications]
    C[Touches et trackpad]
    D[Branchements, réseau, santé]
  end
  subgraph AeroNotch
    L[Lecteurs<br/>Player, Banners, Levels, Pad,<br/>Devices, Wifi, Vitals, Claudes]
    I[Island<br/>fenêtre et souris]
    V[Vues SwiftUI]
    H[Halo<br/>effet au bord de l'écran]
  end
  N[NotchCore<br/>règles pures]
  A & B & C & D --> L --> I
  I <--> N
  I --> V
  I --> H
```

Trois modules, sans dépendance externe :

- **NotchCore** décide quoi montrer, quand et à quelle taille. Il ne connaît ni l'écran ni l'heure : on les lui donne. C'est ce qui permet de tout vérifier sans interface.
- **AeroNotch** lit le système, dessine et exécute les actions.
- **CoreChecks** est un petit programme de 295 vérifications, car XCTest n'existe pas sans Xcode.

## Les visages

`Brain.face(at:)` choisit un seul visage à la fois. L'ordre de priorité est celui du code :

| Priorité | Visage | Quand |
|---|---|---|
| 1 | `note` | Une note est en cours d'écriture |
| 2 | `idle` | Un jeu couvre l'écran |
| 3 | `drop` | Un fichier approche |
| 4 | `level` | Volume, luminosité ou lumière du clavier |
| 5 | `open` | La souris est sur l'encoche |
| 6 | `idle` | L'encoche est masquée |
| 7 | `message`, `notice` | Notification, branchement ou alerte |
| 8 | `announce`, `compact` | Lecture ou temps en cours |
| 9 | `claude`, `idle` | Sessions Claude Code actives, sinon rien |

Une barre de volume repousse ce qu'elle recouvre : chaque annonce garde le temps qu'il lui restait.

## NotchCore

| Fichier | Rôle |
|---|---|
| `Brain.swift` | Choix du visage, durées, tailles (`Metrics`), pages |
| `Gestures.swift` | Reconnaissance des gestes du trackpad |
| `Level.swift` | Crans du volume et de la luminosité |
| `Track.swift`, `Palette.swift` | Morceau en cours, couleur tirée de la pochette |
| `Origin.swift`, `Site.swift` | Provenance d'une notification : app, site, iPhone |
| `Turns.swift`, `Arrivals.swift` | Passage à tour de rôle, tri des appareils qui s'annoncent plusieurs fois |
| `Health.swift`, `Link.swift` | Seuils des alertes, décision d'annoncer un réseau |
| `Countdown.swift`, `Tools.swift` | Minuteur, chronomètre |
| `ClaudeSession.swift` | Fiche d'une session Claude Code |

## AeroNotch

| Fichier | Rôle |
|---|---|
| `Island.swift` | La fenêtre, la souris, le passage d'un visage à l'autre, les actions |
| `IslandModel.swift`, `IslandView.swift` | Ce que l'encoche affiche, et son dessin |
| `LiquidGlass.swift` | Le verre |
| `Pages.swift`, `ToolPages.swift`, `ShortcutsPage.swift`, `ClaudePage.swift`, `Dial.swift` | Les pages du panneau |
| `Player.swift`, `Wave.swift` | Lecture en cours, barres du son |
| `Banners.swift`, `Logos.swift` | Notifications, logos des sites |
| `Levels.swift`, `LevelView.swift` | Touches de volume et de luminosité, barre |
| `Pad.swift`, `Acts.swift`, `Halo.swift` | Trackpad, actions, effet au bord de l'écran |
| `Files.swift`, `Shelf.swift` | Conversions, fichiers posés |
| `Devices.swift`, `Wifi.swift`, `Arrival.swift` | Branchements, réseau, animations |
| `Vitals.swift`, `Gauges.swift` | Alertes, batteries et mémoire |
| `Claudes.swift` | Sessions Claude Code |
| `Mac.swift`, `Strip.swift` | Son, luminosité, écrans, espaces, bande du plein écran |

## Choix techniques

**Le verre.** Le style « clear » d'Apple floute tout. L'app prend la variante privée n° 11 de `NSGlassEffectView`, nette au centre, qui ne déforme que les bords. Si macOS la retire, l'app retombe sur « clear ».

**Le dégradé.** Noir depuis l'encoche, puis la couleur de la pochette, puis rien avant les bords. Il doit rester diffus : des contours nets ont été essayés et écartés.

**La lecture en cours.** Depuis macOS 15.4, seuls les programmes d'Apple peuvent lire le morceau en cours. `Assistant/lecture.m` est donc une petite bibliothèque chargée par `/usr/bin/perl`, qui écrit une ligne JSON à chaque changement.

**Les notifications.** Elles sont lues par l'Accessibilité dans la fenêtre du Centre de notifications, puis cette fenêtre est poussée hors de l'écran. macOS en crée une neuve à chaque bannière, donc rien ne reste déplacé. Quand le Centre lui-même est ouvert, l'app n'y touche pas.

**Le trackpad.** `Pad.swift` reçoit la position des doigts de MultitouchSupport. `Gestures.swift` reconnaît une double touche à moins de 15 mm d'un coin, ou un glissé qui part à moins de 7 mm d'un bord. Un contact de plus de 17 mm est une paume. Pendant un glissé, le pointeur est immobilisé, et rendu au plus tard après 12 secondes.

**Le réseau.** Le test n'appelle que les serveurs d'Apple. Une micro-coupure ou une sortie de veille sur le même réseau n'est pas annoncée. Un iPhone se reconnaît à l'adresse 172.20.10.1.

**Les sessions Claude Code.** Lues dans `~/.claude/sessions` et comparées aux programmes qui tournent. La mémoire et l'énergie ne sont mesurées que panneau ouvert. Si une version de Claude Code change ces fichiers, `ClaudeSession.swift` et `Claudes.swift` sont à revoir.

**La consommation.** Rien n'est mesuré tant que personne ne regarde. Les animations continues sont confiées à Core Animation : en SwiftUI, une seule coûtait un quart de cœur.

## Bibliothèques privées

| Bibliothèque | Usage | Si elle change |
|---|---|---|
| AppKit (`NSGlassEffectView`, variante 11) | Verre net | Verre officiel, plus flou |
| MediaRemote | Lecture en cours | Plus de détails sur le morceau |
| SkyLight | Fenêtres au-dessus des espaces | L'encoche ne suit plus le plein écran |
| MultitouchSupport | Doigts sur le trackpad | Plus de raccourcis du trackpad |
| DisplayServices, CoreBrightness | Lumière de l’écran et du clavier, Night Shift, True Tone | Plus de réglage de la lumière |
| login | Verrouiller l'écran | Plus d'action « Verrouiller » |

## Développer

```bash
APP="build/Aero Notch.app/Contents/MacOS/AeroNotch"
./build.sh
```

| Commande | Effet |
|---|---|
| `"$APP" --show open --page tools` | Fige un visage : `announce`, `compact`, `open`, `message`, `note`, `volume`, `lumiere`, `chargeur`, `casque`, `chauffe`… |
| `… --vitrine` | Morceau et sessions Claude inventés |
| `"$APP" --show casque --instant 0.4` | Arrête une animation à un instant donné |
| `"$APP" --show compact --halo right --a 0.6` | Fige l'effet d'un geste |
| `"$APP" --gestes 60` | Compte les gestes que le vrai trackpad déclencherait, sans rien faire |
| `"$APP" --parcours` | Rejoue 47 secondes d'utilisation, sans toucher au son ni à la souris |
| `"$APP" --wifi`, `--debit` | Teste le réseau actuel |
| `"$APP" --sante` | Affiche les mesures du moment |
| `"$APP" --convertir image.png` | Essaie toutes les conversions d'un fichier |
| `Tools/captures.sh` | Refait les images de la documentation |
| `./build.sh --dmg` | Fait l'installeur (`Tools/installeur/`). dmgbuild place les icônes sans ouvrir le Finder ; il demande Python 3.10 |

Règles suivies pour les essais : jamais de souris simulée sur l'écran, jamais de changement du volume réel, jamais de vrais messages dans les images.

## Publier une version

1. Changer `VERSION` dans `build.sh`, compléter `CHANGELOG.md` et mettre à jour le numéro affiché en haut du `README.md`.
2. `./build.sh --install`, puis essayer l'app installée.
3. `Tools/captures.sh` si l'apparence a changé, `Tools/trailer/verre/vitrine.sh` si le film a changé.
4. `./build.sh --dmg`, puis ouvrir l'installeur pour le regarder.
5. Créer l'étiquette `vX.Y.Z` et la Release GitHub avec `build/Aero-Notch.dmg`. Garder ce nom de fichier : le bouton « Télécharger » du README pointe toujours vers le dernier.

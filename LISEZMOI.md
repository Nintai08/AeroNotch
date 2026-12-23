# Aero Notch

L'encoche du Mac, façon Dynamic Island, en Liquid Glass net.

- **Une musique ou une vidéo démarre** : l'encoche s'agrandit 4 secondes (pochette ou miniature, titre, artiste ou chaîne), puis garde l'image et les barres du son de chaque côté. En pause ou sans rien, elle redevient invisible. Pour une vidéo regardée en plein écran, elle s'efface après l'annonce.
- **Souris sur l'encoche** : trois onglets à gauche.
  - *Lecture* : le lecteur et quatre raccourcis (note, capture, micro, clair/sombre). Un clic sur la pochette ouvre l'app.
  - *Fichiers* : ce qu'on a posé. Un clic choisit un fichier, le tirer l'emporte ailleurs (copie). Convertir, AirDrop, Finder, Retirer (le fichier, lui, n'est jamais effacé).
  - *Outils* : un petit menu de cinq icônes. Ce qui tourne se lit dessus, et un nouveau clic sur l'onglet y ramène.
    - *Minuteur* : une règle à faire glisser, de 1 minute à 3 heures, qui retient la dernière durée.
    - *Chrono* : centièmes et tours. Il continue même après un redémarrage de l'app.
    - *Batteries* : le Mac et les appareils Bluetooth connectés qui donnent leur niveau, écouteur par écouteur s'ils diffèrent.
    - *Mémoire* : la part utilisée, comme dans le Moniteur d'activité, et les trois apps les plus lourdes.
    - *Concentration* : pendant la durée choisie, aucune notification ne s'affiche ; à la fin, l'encoche dit combien ont attendu et de quelles apps. Elles sont dans le Centre de notifications du Mac. Les alertes avec boutons passent, et le son des notifications n'est pas coupé.
    - Le temps du minuteur, du chrono ou de la concentration reste visible à côté de l'encoche, dans cet ordre.
- **Glisser un fichier vers l'encoche** : elle s'ouvre avec deux cases, « Garder ici » et « AirDrop ».
- **Conversions** : celles de Cyril (`Files.swift`, copie du 23/12/2026). Le résultat va à côté de l'original.
- **Notifications** : elles s'affichent dans l'encoche à la place du coin de l'écran. Un clic ouvre l'app, laisser la souris dessus la retient. Si plusieurs arrivent ensemble, chacune passe à son tour. Seules les apps autorisées dans Réglages Système › Notifications apparaissent : macOS ne transmet rien des autres. Une notification reçue par un navigateur montre le nom et le logo du site (Snapchat, pas Chrome) : ceux de l'app du même nom si elle est installée, sinon ceux du site, demandés une fois puis gardés dans `Application Support/Aero Notch/logos`. Celles de l'iPhone aussi, avec un petit dessin d'iPhone sur l'icône, si « Autoriser les notifications de l'iPhone » est allumé dans ces mêmes réglages. Les alertes avec boutons restent aussi dans leur coin. Demande l'autorisation Accessibilité.
- **Note** : ⌘↩ la range dans l'app Notes, Échap annule.
- **À droite, le bouton Claude** (seulement si un Claude tourne dans un terminal) : combien sont ouverts, lesquels travaillent, leur mémoire et leur énergie, programmes lancés compris. Un clic sur une ligne montre sa fenêtre de Terminal.
- **Volume et luminosité** : une barre sous l'encoche, à la place de la bulle de macOS. ⌥⇧ règle par quarts de cran. Encoche ouverte, masquée ou sous un jeu en plein écran : les touches retournent à macOS. Demande l'autorisation Accessibilité.
- **Claude au repos** : quand il n'y a ni média, ni minuteur, ni alerte, l'encoche montre une étoile et le nombre de Claude actifs. C'est ce qui passe en dernier. La souris dessus ouvre la page Claude. Se coupe au clic droit.
- **À droite, l'œil barré** : masque l'encoche. Plus rien ne s'affiche jusqu'à ce que la souris repasse sur l'encoche noire ; les notifications retournent dans leur coin.
- **Branchements** : animation pour le chargeur, tout appareil USB (adaptateurs compris), un disque, un écran, un casque filaire ou sans fil, une souris, un clavier ou une manette sans fil. Limite : un appareil Bluetooth d'un autre genre (une montre, une imprimante) n'est pas vu.
- **Wi-Fi et Ethernet** : à la connexion, le nom du réseau, public (sans mot de passe) ou privé, le temps de réponse et le débit, mesurés en 2 à 3 secondes. Si le réseau demande de se connecter (hôtel, gare), un bouton ouvre sa page, puis le test reprend tout seul.
- **Partage de connexion** : un iPhone a sa propre animation (deux maillons) et un test plus léger, 4 Mo au lieu de 25 au plus. En mode données réduites, pas de test de débit.
- **Alertes de performance**, avec les seuils de Cyril : batterie à 10 %, puce à 95 °C deux fois de suite, mémoire saturée, moins de 10 Go libres, app en arrière-plan à plus de 1,5 W sur batterie. Le bouton quitte l'app en cause (jamais Terminal ni le Finder) ou montre où regarder.
- **Son trop fort** : casque sans fil à 80 % ou plus pendant 10 secondes (4 à partir de 95 %). « Baisser » descend à 60 %. macOS ne donne pas les décibels, seulement le volume.
- **Plein écran** : la bande de macOS reste noire (choix du 23/12). En option, au clic droit, le haut du fond d'écran la remplace. Rien ne s'affiche par-dessus un jeu en plein écran.
- **Clic droit sur l'encoche ouverte** : réglages, ouverture au démarrage, quitter.

## Construire

```
./build.sh             # vérifications + version d'essai dans build/
./build.sh --install   # version finale dans /Applications, puis lancement
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --show open   # fige un visage : announce, compact, notice, casque, note
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --show open --page files --minuteur 25 --fichiers a.png b.pdf
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --parcours    # rejoue une souris simulée, un dépôt compris
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --show chargeur --instant 0.4   # ou casque, disque, ecran, chauffe, memoire, plein, vide, fort
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --branchements   # trois animations de suite
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --wifi   # teste le réseau actuel ; avec --iphone ou --telephone, comme si c'était un partage
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --debit   # trois tests de suite
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --sante   # les mesures du moment
"build/Aero Notch.app/Contents/MacOS/AeroNotch" --convertir a.png   # essaie toutes les conversions, à côté du fichier
```

## Ce qu'il faut savoir

- **Le verre** (`LiquidGlass.swift`) : le style « clear » d'Apple floute tout. On prend la variante privée n° 11, nette au centre, qui ne déforme que les bords. Si une mise à jour de macOS la retire, l'app retombe sur « clear ».
- **La musique** (`Assistant/lecture.m`) : depuis macOS 15.4, seuls les programmes d'Apple peuvent lire le morceau en cours. L'assistant est donc chargé par `/usr/bin/perl`.
- **Le dégradé** (`IslandView.swift`, `glass`) : noir depuis l'encoche, puis la couleur de la pochette, puis rien avant les bords. Des contours nets ont été essayés le 23/12 et refusés : il doit rester diffus.
- **Les notifications** (`Banners.swift`) : lues dans la fenêtre du Centre de notifications par l'Accessibilité, puis cette fenêtre est poussée hors de l'écran. macOS en recrée une neuve à chaque bannière, donc rien ne reste déplacé. Quand le Centre lui-même est ouvert (`AXNotificationListItems`), on n'y touche pas. Rien n'est enregistré.
- **Les lecteurs muets** (`Player.swift`, `listen`) : si rien n'est annoncé à macOS, on cherche une app de vidéo ou de musique qui fait du son. Pas de durée ni de commandes dans ce cas.
- **Les Claude** (`Claudes.swift`) : lus dans `~/.claude/sessions`, un fichier par Claude ouvert, vérifié contre les programmes qui tournent. Mémoire et énergie : seulement quand le panneau est ouvert. Panneau fermé, les fiches sont juste relues toutes les 3 secondes. Si une version de Claude Code change ces fichiers, c'est là qu'il faut regarder.
- **Les branchements** (`Devices.swift`) : registre de macOS, sans autorisation. Tout se tait 8 secondes à la sortie de veille, où chaque appareil se réannonce.
- **Le réseau** (`Wifi.swift`, règles dans `NotchCore/Link.swift`) : macOS ne donne le nom du Wi-Fi qu'avec l'autorisation Localisation ; la position n'est jamais demandée. Le test n'appelle que les serveurs d'Apple (`captive.apple.com`, `mensura.cdn-apple.com`). Une micro-coupure ou une sortie de veille sur le même réseau n'est pas annoncée. Un iPhone se reconnaît à l'adresse 172.20.10.1.
- **Volume et luminosité** (`Levels.swift`) : seules les touches spéciales sont écoutées, jamais ce qui est tapé. Le volume qui change autrement (tige des AirPods, centre de contrôle) s'affiche aussi ; la luminosité automatique, non.
- **L'animation** (`Arrival.swift`) : tout se déduit d'un seul nombre de 0 à 1, qu'on peut figer avec `--instant`.
- **Les alertes** (`Vitals.swift`, règles dans `NotchCore/Health.swift`) : un coup d'œil toutes les 20 secondes, le casque toutes les 5.
- Une minuterie ordinaire de macOS peut avoir du retard : le minuteur en utilise une stricte (`Strict`).
- Aucune souris simulée sur l'écran.

## Revenir à une ancienne version

Dans `versions/`, un dossier par version gardée : double-clic sur « Revenir à la ….command » pour remettre l'app. `sources.tgz` contient le code de cette version.

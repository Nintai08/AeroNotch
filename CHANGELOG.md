# Historique

Les versions suivent la forme `majeure.mineure.correctif`. Le code des versions 0.6.1, 0.7.4, 0.8.0, 0.8.1, 0.9.0, 0.9.1 et 0.9.3 est disponible par étiquette Git ; les étapes intermédiaires n'ont pas été conservées.

## 0.9.3 — 24 décembre 2026

### Ajouté
- Page Claude : un bouton arrête ce qu'un Claude est en train de faire, comme la touche Échap. Sa fenêtre et sa conversation restent ouvertes.

### Modifié
- L'encoche au repos et le bouton Claude ne comptent que les Claude au travail, plus les fenêtres ouvertes.

### Corrigé
- Un Claude au repos avec une commande derrière lui n'est plus affiché comme s'il travaillait.

## 0.9.2 — 24 décembre 2026

### Ajouté
- Action « J'aime ce morceau », pour Spotify et Musique.

### Modifié
- Une carte montre l'action de l'endroit choisi, avec un bouton **Enlever**. Un clic sur l'action cochée l'enlève aussi.

### Corrigé
- Une action déjà choisie n'empêche plus de regarder les autres familles.

## 0.9.1 — 24 décembre 2026

### Modifié
- La page des raccourcis est plus grande et plus aérée. Les onglets restent à leur place quand l'encoche s'élargit.

## 0.9.0 — 24 décembre 2026

### Ajouté
- Micro coupé : une lueur rouge, fine et douce, reste tout en bas de l'écran. Elle s'éteint au clic droit sur l'encoche.
- 74 actions pour les raccourcis du trackpad, rangées par familles, et n'importe quelle app installée : ranger les fenêtres, piloter la musique, Night Shift, Wi-Fi, captures, texte ou couleur pris à l'écran, copier-coller, onglets, pages de l'encoche.
- Deux gestes de plus : trois touches dans un coin, deux touches contre un bord.
- Deux réglages de plus en glissant : avancer dans le morceau, niveau du micro.

### Corrigé
- Un clic sur une session Claude mène enfin à son onglet de Terminal. L'app perdait sa trace en route et ne faisait rien.

## 0.8.1 — 24 décembre 2026

L'app se comporte comme la 0.8.0. Seules sa distribution et sa licence changent.

### Ajouté
- Installeur `Aero-Notch.dmg` : une fenêtre où glisser l'app dans Applications (`./build.sh --dmg`).
- Licence MIT + Commons Clause, jointe à l'app : utilisation, modification et partage libres, vente interdite.
- Conditions d'utilisation en français, guide de contribution, formulaires pour signaler une panne ou proposer une idée.

## 0.8.0 — 24 décembre 2026

### Ajouté
- Raccourcis du trackpad : double touche dans les coins, doigt glissé le long des bords, page de réglage dans le menu des outils.
- Actions au choix, dont les raccourcis de l'app Raccourcis.
- Effet de verre et de lumière qui sort du bord de l'écran, à l'endroit du geste.
- Réglage de la lumière du clavier.
- Compilation possible sans le certificat de l'auteur.
- Documentation complète, avec des images refaites par un script.

## 0.7.4 — 23 décembre 2026

### Modifié
- Les barres de volume et de luminosité passent devant tout le reste, qui revient ensuite avec le temps qu'il lui restait.
- La barre se glisse à la souris ; l'encoche attend qu'elle parte pour s'ouvrir.

## 0.7.3 — 23 décembre 2026
- Nouveau logo, dessiné par le code (`Tools/make-icon.swift`).

## 0.7.2 — 23 décembre 2026
- Une notification reçue par un navigateur montre le nom, le logo et la couleur du site.

## 0.7.1 — 23 décembre 2026
- Affichage des notifications de l'iPhone, là où macOS les transmet.

## 0.7.0 — 23 décembre 2026
- Menu d'outils : minuteur, chronomètre, batteries, mémoire, concentration.

## 0.6.1 — 23 décembre 2026
- Des notifications qui arrivent ensemble passent chacune à leur tour.

## 0.6.0 — 23 décembre 2026
- Volume et luminosité dans l'encoche, à la place de la bulle de macOS.
- Minuteur réduit à sa règle.

## 0.5.0 — 23 décembre 2026
- Sessions Claude Code actives visibles au repos, quand rien d'autre ne s'affiche.

## 0.4.0 — 23 décembre 2026
- Animations pour tous les périphériques.
- Connexion Wi-Fi : nom, public ou privé, débit, accès à la page de connexion ; partage de connexion reconnu à part.

## 0.3.0 — 23 décembre 2026
- Page Claude Code, bouton pour masquer l'encoche, règle du minuteur.
- Alertes de performance et de son trop fort.

## 0.2.0 — 23 décembre 2026
- Dépôt et conversion de fichiers, notifications, minuteur, prise en charge de toute lecture audio ou vidéo.

## 0.1.0 — 23 décembre 2026
- Première version : lecture en cours, verre net, dégradé à la couleur de la pochette.

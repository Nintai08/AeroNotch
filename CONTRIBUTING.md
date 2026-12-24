# Contribuer

Une panne ou une idée : ouvrir un [ticket](https://github.com/Nintai08/AeroNotch/issues/new/choose).

## Proposer une modification

1. Pour un gros changement, en parler d'abord dans un ticket.
2. Copier le dépôt (*fork*), puis créer une branche.
3. Lancer `./build.sh` : les vérifications doivent toutes passer. Les commandes d'essai sont dans [Développer](docs/ARCHITECTURE.md#développer).
4. Ouvrir une *pull request* qui dit ce qui change et comment cela a été essayé.

## Règles du projet

- **Les règles d'un côté, l'écran de l'autre.** Ce qui décide va dans `NotchCore`, avec sa vérification dans `CoreChecks`.
- **Aucune dépendance** dans l'app.
- **Le visuel reste diffus.** Verre net, dégradés doux, pas de contours nets.
- **Rien de privé dans les images.** `Tools/captures.sh` les refait avec des données inventées.
- **Aucun essai qui dérange** : pas de souris simulée, pas de changement du volume réel.

## Licence

Une contribution est publiée sous la même licence que le projet : [MIT + Commons Clause](LICENSE), vente interdite.

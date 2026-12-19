# La Salle des ventes — règles pour Claude

Jeu Godot 4.5 (GDScript). Roguelite d'enchères de tableaux, Paris 1958. Vendu sur Steam (7,99 $), démo web.
Architecture complète : https://claude.ai/artifact/8jHvqudwy49fgS5mG39cz9

## Règles d'or
- `core/` est le cerveau : logique pure, aucune image, aucun son, aucun nœud. Il ne référence jamais
  `scenes/`, `fx/`, ni les autoloads (`Game`, `Events`, `Audio`). Un test le vérifie.
- Toute modification de la partie passe par `Rules.apply(état, action) -> événements`.
  L'affichage (`scenes/`) envoie des actions et rejoue les événements.
- Tout le hasard passe par `SeededRng` (même graine = même partie).
- Le contenu (peintres, toiles, faussaires, rivaux) vit dans `data/*.tres`, jamais dans le code.
  Les chiffres réglables vivent dans `core/balance.gd` (valeurs par défaut) / `data/balance.tres`.
- Chaque faux doit porter au moins un défaut, et chaque défaut ne se voit qu'avec un outil
  (`core/defects.gd`). C'est ce qui rend le jeu juste.
- Gabarit d'écran commun : colonne gauche (dette, échéance, argent, jour, demande, vitesse), barre
  haute (outils), centre (l'écran du jour), bouton bleu à gauche (avancer), rouge à droite (refuser).
- Pas de casino simulé (machine à sous, roulette), pas d'achat dans le jeu.

## Commandes
    godot --headless --path . --import                       # après un nouveau class_name
    godot --headless --path . -s tests/run_tests.gd          # tests unitaires
    godot --headless --path . -s tests/sim/simulate.gd -- 1000   # équilibrage
    godot --headless --path . -s tests/e2e/smoke.gd          # parcours d'une semaine
    xvfb-run godot --path . -s tests/e2e/smoke.gd -- /tmp/shots   # avec captures d'écran
    godot --headless --path . -s tools/make_test_content.gd  # régénère le contenu de test

GDScript : typer les variables quand l'inférence échoue (`var x: int = ...`), sinon erreur de parse.

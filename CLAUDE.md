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
- La semaine tient en 3 temps (exposition, vente, vernissage), puis Vautrin et le Café
  (cahier des charges : /mnt/project-files/salle-des-ventes/refonte/cahier-des-charges.md).
- Écran : AUCUNE barre latérale, AUCUN panneau rectangulaire (jul : « ça fait IA »). Toute l'info est
  un objet de la scène : billet de Vautrin épinglé en haut à gauche (traite + trait d'encre), pièce +
  argent, 8 points de semaines ; le reste n'apparaît que dans le temps où il sert. Action principale :
  pilule bleu Klein #1F3BD1 en bas à gauche ; le rouge #E0412B ne sert qu'au danger.
- Retours : passer par `Juice.feedback(niveau, position)` (fx/juice.gd). Chaque action a un retour
  image + son en moins de 100 ms. Respecter les réglages (tremblement, éclairs, mouvements).
- Pas de casino simulé (machine à sous, roulette), pas d'achat dans le jeu.

## Commandes
    godot --headless --path . --import                       # après un nouveau class_name
    godot --headless --path . -s tests/run_tests.gd          # tests unitaires
    godot --headless --path . -s tests/sim/simulate.gd -- 1000   # équilibrage
    godot --headless --path . -s tests/e2e/smoke.gd          # parcours de 2 semaines
    xvfb-run godot --path . -s tests/e2e/smoke.gd -- /tmp/shots   # avec captures d'écran
    godot --headless --path . -s tools/make_test_content.gd  # régénère le contenu de test

GDScript : typer les variables quand l'inférence échoue (`var x: int = ...`), sinon erreur de parse.

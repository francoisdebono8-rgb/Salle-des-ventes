# Restauration (Roblox) — règles pour Claude

- `src/shared/Rules/` est le cerveau : Luau pur, aucune Instance ni service Roblox, testé avec
  `luau tests/run.luau`. Toute modification d'une partie passe par `Atelier.apply`.
- Le client ne décide de rien. Le serveur vérifie chaque demande (type, taille, débit) avant
  `Atelier.apply`. Ne jamais envoyer au client la valeur, le peintre ou la qualité d'une toile
  non révélée : passer par `View`.
- Tout le hasard passe par `Rules/Rng.luau` (état gardé dans la sauvegarde).
- Les chiffres vivent dans `Rules/Balance.luau`, les tableaux dans `Content/`.
- Ne jamais renommer `Config.STORE_NAME` après publication (sauvegardes perdues).
- Pas d'achat payant au hasard. Pas de casino simulé.
- Avant de pousser : tests, `stylua --check src tests`, analyse luau-lsp (voir README).

## Skills Roblox
Les skills `roblox-*` de `.claude/skills/` (roblox-brain, licence MIT, version df19f25) tiennent les
pièges récents de l'API Roblox. Avant de changer, corriger, relire ou planifier quoi que ce soit ici :
charger chaque skill `roblox-*` qui correspond (par exemple `roblox-ui` pour les écrans,
`roblox-data` pour la sauvegarde, `roblox-networking` pour les échanges, `roblox-audio` pour le son,
`roblox-animation-vfx` pour les effets), lire tout le `SKILL.md`, et préférer les skills à la mémoire.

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

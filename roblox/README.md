# Restauration (Roblox)

Simulateur de restauration de tableaux, Paris 1958, adapté de La Salle des ventes (Godot, à la
racine du dépôt). Gratuit, avec des pass.

## Jouer dans Roblox Studio

- Le plus simple : ouvrir `restauration.rbxl` (construit par `rojo build`) dans Roblox Studio,
  puis Play. Sans accès aux API de données, la sauvegarde passe en mode factice.
- Pour travailler : `rokit install`, puis `rojo serve` et le plugin Rojo dans Studio.

## Organisation

- `src/shared/Rules/` : les règles, en Luau pur (aucune Instance). `Atelier.apply(état, action,
  contexte) -> événements` est le seul endroit qui modifie une partie. `View` filtre ce que voit
  le client (la qualité d'une toile encrassée reste cachée).
- `src/shared/Content/` : les tableaux (domaine public). Les chiffres réglables sont dans
  `Rules/Balance.luau`.
- `src/server/Systems/` : sauvegarde (ProfileStore), pass, service de l'atelier (vérifie
  chaque demande du client, limite le débit, fait avancer le temps).
- `src/client/Controllers/` : l'écran.

## Vérifications

    luau tests/run.luau                 # règles (hors Roblox)
    stylua --check src tests            # mise en forme
    rojo sourcemap default.project.json -o sourcemap.json
    luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json \
      --ignore="src/server/Vendor/**" src   # types, avec l'API Roblox

ProfileStore (MAD STUDIO, loleris) est inclus tel quel dans `src/server/Vendor/`, licence
Apache 2.0 dans `licenses/`.

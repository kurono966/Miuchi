# Crownlands: The Marches

A Godot 4.x, GDScript-first playable vertical slice for a medieval inheritance and county strategy game.

## Project structure

- `scripts/game_state.gd` — deterministic, UI-independent campaign state, yearly simulation, succession, and JSON persistence.
- `scripts/map_view.gd` — polygon county rendering and map selection/pan/zoom input.
- `scripts/main.gd` — main map and dynasty interface, composing UI from reusable Godot controls.
- `scenes/main.tscn` — application entry scene.

Campaign data is keyed by stable person, house, and county IDs. County ownership points to a person ID; house color is resolved through the holder's house. Family links are person IDs. The interface reads `GameState` and sends commands such as `advance_year`, `save_game`, and `load_game`.

## Run

Open this folder in Godot 4.x and press **F6/F5** (or run the project). Click counties and people, use the mouse wheel to zoom and drag to pan, and use **Advance Year** to age characters and process deaths and inheritance. **Save Chronicle** and **Load Chronicle** use `user://crownlands_save.json`.

## Browser build and GitHub Pages

The `Web` export preset writes to `build/web/index.html`. The GitHub Actions workflow in `.github/workflows/deploy-web.yml` exports with Godot 4.7.1 and publishes the result to GitHub Pages whenever `main` or `master` is updated. Set **Pages → Build and deployment → Source** to **GitHub Actions** in the repository settings. The resulting address will be `https://<owner>.github.io/<repository>/`.

## Current scope

Included: a seven-county fixed map, three houses and nine people, county ownership colors, county/person selection, family links, yearly aging, deterministic age-threshold deaths, heir selection, inheritance, line extinction redistribution, and local save/load.

Not yet included: marriage proposals, births, economy actions, CPU turns, combat, diplomacy, multiplayer networking, and a separate full-screen family-tree canvas. The dynasty panel currently provides a selectable, text-based family view.

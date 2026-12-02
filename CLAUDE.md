# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Project: Bunshik Hell, a 3D side-view (2.5D) platformer. Godot 4.7.x, GDScript. Godot project root is `game/`.

## Before you start
- Read the latest log in `documentation/logs/` first.
- Follow the production docs in `documentation/production/`. Newer documents win over older ones.
- Do not edit anything in `documentation/` unless the task says to.

## Hard rules
- Never run `git add`, `git commit` or `git push`. The human does that.
- Never read or write `~/.ssh`, `~/.sui`, or any wallet or key files.
- No mainnet transactions. All chain access goes through `ChainBridge`, which is an off-chain stub for now.
- Never load `.tres` or `.res` files from outside the game (`user://`, downloads, saves, player-made content). Outside data is JSON only.

## Conventions
- Our own content is data: `.tres` custom Resources (enemy definitions, items, skills, reaction table). Saves and anything from outside are JSON.
- Static typing everywhere in GDScript.
- Tests ship with every system. Unit tests instantiate fresh script instances and must not rely on autoload state (physics suites are the exception).
- Autoloads live in `game/systems/`: `GameState`, `SaveSystem`, `Settings`, `AudioManager`, `ChainBridge`.
- Keep changes minimal and in scope. No addons or plugins without being asked.

## Commands
Run from the repo root. On the Windows PC, Godot is not on PATH:
`& 'C:\Users\smeefer\nhmh\tools\godot\Godot_v4.7.2-stable_win64_console.exe'`
(on the Linux laptop it is `godot`).

    godot --headless --path game --import                          # after adding files; creates .uid files
    godot --headless --path game -s res://tests/test_runner.gd     # fast tests
    godot --headless --path game -s res://tests/test_runner.gd -- --physics
    godot --headless --path game -s res://tests/test_runner.gd -- --only=jjigi
    godot --path game -e                                           # editor; F5 plays

- `--only=` matches test file names, not method names. Add `--physics` to match physics files.
- The full physics run takes over 10 minutes: run it in the background. Run it before work that touches movement or combat is called done.
- `-- --fixtures-only` must exit 1 (it proves the runner can fail).
- There is no separate linter or build step.
- Debug builds only, after `--`: `--start-at=<checkpoint or jjigi id>`, `--screenshot=<png>` (needs `--start-at` and a real window), `--flag-off=<story flag>`, `--spawn-pick=<choice>:<spot>`.
- Debug keys: 8 finishes the prologue, 9 shows the debug HUD, 0 loads the save.

## Architecture
- **Maps are data.** `game/maps/ep01/map01_bunsikjip/map01.gd` runs the prologue (`game/prologue/`, rules in `PrologueDirector`), then hands over to `game/maps/layout/map_flow.gd`. That reads `game/data/maps/ep01/map01_layout.tres`; `section_builder.gd` builds the geometry and spawns.
- **Layout validators:** `progress_graph.gd` (no soft-locks) and `lane_rules.gd` (no non-colliding decor in the character lane), both in `game/maps/layout/`. Layout changes must pass both. Anything needed to progress is `required_for_progress` and respawns.
- **Combat goes through one table.** Attack × material gives reactions, in `game/data/reaction_table.tres`. An enemy is an `EnemyDef` `.tres` plus `game/enemies/enemy_base.gd`, with a small subclass only to override hooks. Don't hardcode "X kills Y".
- **State:** `GameState` holds the run (hearts are in half-hearts); `SaveSystem` writes it as JSON. New save keys are additive, so `save_version` stays 1. Map ids resolve to scenes only through `game/systems/map_catalog.gd`.
- **Input:** gameplay reads presses through `GameplayInput.just_pressed`, so the press that closes a menu doesn't also act.
- **Scale:** the player's size is fixed and the world is scaled around him from real centimetres (`game/systems/world_scale.gd`).
- **Dependencies:** scripts reference each other with `const XScript := preload(...)`. Follow that pattern.
- **Tests:** unit suites extend `game/tests/base_test.gd`. `game/tests/physics/` loads real scenes and drives them with input actions; those suites use and reset the `GameState` autoload.

## Working rules
- Never change the Korean lines, or anything not asked for. Offer suggestions only when asked.
- Gameplay tests use real input, not direct function calls.
- Report test totals against the latest log's baseline, plus deviations, untested items and playtest steps.
- If you write a commit block for the human: no `Co-Authored-By` or session trailers, and add files by name, including new `.uid` files.
- Licensing: code is AGPL-3.0; art, audio and writing are All Rights Reserved.

# Architecture

Everything starts in `main.tscn`, which holds `scripts/main.gd`. Line numbers move, so search for the names given here.

## Who does what

| File | Holds | Remember |
|---|---|---|
| `data.gd` | All tables of content, and pure functions that read a build (`works`, `kinds`, `totals`, `candles`, `growth`) | The first place for nearly every change |
| `sim.gd` | Every rule of a run. No drawing, no nodes | Must run without a screen. The same seed must give the same run |
| `elements.gd` | What the five elements do, and the rites that change one | |
| `forms.gd` | Two times two changes for each main skill, as numbers | `text()` writes the sentence from the numbers, so text and rule cannot disagree |
| `trials.gd` | Trials of the bosses. State lives in `sim.trial` | `refuge()` tells the bot where to go, so every trial needs a case there |
| `land.gd` | Ground plan from a seed: road, side ways, walls, solids | 80 units per cell |
| `loot.gd` | Random items: kinds, bases, modifiers, mythic powers, bench | |
| `tree.gd` | The passive tree. `SECTORS`, `OUTER`, `FAR` are the content, `SLOTS` the positions | `describe()` writes the text of a stone |
| `main.gd` | Progress, saves, the build that is being edited, start and end of a run | `_checked()` repairs any build that is loaded |
| `code.gd` | Progress as a code of letters | |
| `view.gd` | Draws a run in 3D from the state of `sim` | Reads, never decides |
| `actor.gd` | One animated body with weapon and outline | |
| `outfit.gd` | Which shape and colours a worn item has, joined to one mesh with the hero | |
| `wild.gd` | Grass and plants | |
| `batch.gd` | Many equal things in one draw call | |
| `models.gd`, `figure.gd` | Lists of models and animations, proportions of bodies | Changing them bakes the models again |
| `hud.gd` | Input and all menus | |
| `run_hud.gd` | The display during a run | |
| `look.gd` | Colours, fonts, styles of the interface | Every colour of a menu comes from here |
| `slot_art.gd`, `chain_art.gd`, `tree_view.gd` | Frames, chains, the drawn tree | |
| `audio.gd` | Plays sounds by name | |
| `tools/` | Runs only on GitHub: Blender scripts, baking, sounds | See `art.md` |
| `tests/` | See `testing.md` | |

## How a run works

`main.gd` creates `Sim.new(map_level, seed, hero, build, uniques, map, ranks, loot, skill_levels)` and calls `step(dt, move)` with fixed steps. `view.gd` looks at the state afterwards and draws it.

- 32 units are one metre. The hero has `pos`, enemies are `Enemy` objects in `enemies`.
- Things that wait are plain dictionaries in lists: `strikes` (blows of the hero that land soon), `telegraphs` (blows of a boss with a red mark), `bolts`, `shots`, `zones`, `waves`, `pools`, `minions`, `fx`.
- `fx` is only for the eye. `_fx(kind, place, radius, seconds)` adds one, and `view.gd` answers in `_started` (once) and `_draw_effect` (each frame).
- `sfx(name)` adds to `sounds`, which `audio.gd` plays. The name has to be in `audio.gd` `NAMES`.
- `rng` belongs to the fight, `luck` to what drops. An extra roll of `rng` changes every later event of that seed, so effects for the eye use neither.

## How damage works

1. A `Link` is one skill in a socket with the supports beside it. `lead` is the main skill, the others have a button or a trigger.
2. While a skill acts, `cur` is its `Link`. It decides which supports count. `_cast_from` and `_use_main` set and clear it. Whatever hits later has to carry it (`"main": cur` in a bolt or strike), or the supports are lost.
3. `power(mult, tags)` gives the damage and sets `el`, the element of the hit. Call it right before the hit.
4. `_hurt(enemy, damage, push)` or `_hurt_boss(damage)` deals it. `_area` does it for a circle, `_drop` and `_strike` a moment later.
5. `_final` changes the number for this target (weakness, critical hit, distance). `_on_hit` does what follows a hit: burning, shock, leech, triggers. `_die` and `_heralds` answer a death.

Where a new rule belongs: more damage always, in `power`. More damage to certain targets, in `_final`. Something extra at each hit, in `_on_hit`. At each use of a skill, in `_after_use`. At a death, in `_hurt` where `sickle` stands. Damage to the hero, in `hurt_player`.

Helpers to ask: `sup("id")` whether the acting skill has that support, `has("id")` for uniques, passives, keystones and mythic powers, `m("key")` for the sum of all bonuses of a kind, `f("key")` for a number of the chosen changes of the main skill, `up("id")` for upgrades taken in this run, `lit.get("v_x", 0.0)` for the strength of a burning aura, `_hex("h_x", enemy)` for a hex on a target.

## How a build is stored

`{"weapon", "lead", "passives": [2], "tree": [ids], "links": {"weapon": [6], "armor": [6], "helmet": [4], "gloves": [4], "shoes": [4]}, "forms"}`. An empty socket is `""`. Sockets belong to the place on the body and not to the item, so changing items never breaks a build. A saved build in `main.presets` is `{"name", "hero", "build", "gear"}`, always a copy. Tests may use the older short form with `main`, `supports`, `move`, `second`. `Data.linked` translates it.

## Speed

The game holds 120 frames per second on the owner's phone with more than a hundred enemies, and that is to be kept.

- Enemies that look alike are drawn together (`batch.gd`). Never give each enemy a node.
- Finding neighbours goes through the grid (`_near(place, radius)`), not through all enemies for each bolt.
- Lists have limits (`zones.size() < 16`, `strikes.size() > 120`). A new list needs one.
- The report prints triangles and draw calls of each map: about 250,000 to 820,000 and 85 to 150 in v0.18. Bots print `slowest`, the longest single step on a slow shared machine, usually below 40 ms.

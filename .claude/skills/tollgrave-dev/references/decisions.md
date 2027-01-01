# What the owner wants, what was decided, what comes next

Add to this file after each version. Newest at the bottom of each list.

## What the game is

Hordes like Magic Survival, heroes and duels with bosses like The World RPG, building like Path of Exile. Its motto is **freedom**: with any hero, any build. The owner wants a large project with as much content as possible, but each piece finished.

## Said by the owner, and still valid

- Controls are comfortable with both thumbs, and the game runs at a steady 120 frames per second even with Flicker Strike. Keep both.
- The weapon is only for the basic attack. The main skill is something else and has its linked supports.
- Each kind of slot must look different.
- Skill, support and trigger as in Path of Exile: what has "Cast on ..." comes only by its trigger, never by a button. A critical Cyclone in one piece casts skills in another.
- Sockets are free: any socket holds a skill or a support.
- The main skill must be possible to stop, because Flicker Strike runs into the mechanics of a boss.
- Do not only raise the HP of bosses. Vary their mechanics.
- Obstacles have to be real, not decoration one can walk through. Maps have a start and a boss at the far end, and a new shape each time.
- Characters are fierce, not cute. This replaced an earlier cute style.
- The look of the new graphics on all maps. Loud skill effects.
- Sounds and music need more action.
- Heroes have a menu of their own, because more will come.
- More levels to climb without a wall (12 before the king), larger maps, progress as a code.
- A fuller passive tree. Equipment is to be seen on the hero.
- Builds can be saved as presets.
- Items belong in a storage with frames, not in a list of text.
- Unique items came too often, and they should not simply be the best items.
- Elites need modifiers of their own that can be taken over, like a famous belt in Path of Exile does.
- Maps are chosen on a road like an atlas.
- Pressing Back at the title asks before it quits, instead of doing nothing or leaving at once.
- The Atlas road has more maps so it looks fuller and branches more, like a skill tree.
- The game has to be possible to continue with other, cheaper assistants without losing quality. That is why this skill exists.

## Decided, with the reason

- Godot, not Rust and Bevy: it already runs at 120 frames, and models from Blender scripts give the same look.
- Models are made by scripts instead of downloaded, so they fit together and have no licence problems.
- Sockets belong to the place on the body, so a new item never breaks a build.
- Skill levels belong to the skill and count for all heroes, so trying another hero costs nothing.
- Changes at skill level 10 and 20 can be swapped for free. Experiments are the motto.
- Auras lock spirit. Blood Wick (one aura) or the keystone Blood Wax (all) lock HP instead, for builds that live on little HP.
- Five rarities by iron nails and colour. Unique items are a way of their own and never rolled.
- What was cast by a trigger never sets off another trigger. Without that rule builds would play themselves and phones would stop.
- A saved build holds the hero and the items as well, because a build is all of it. If an item was broken, the hero keeps what is worn there. Items of saved builds are safe from breaking in bulk, not from breaking one by one.
- Unique items: the first win on a map gives one for sure, later about every second win does (`Data.FINDS`). Before v0.20 it was two in each win, more than legendary items. A new game must still get its first ones quickly, that is why the first win counts.
- Unique items change a rule, legendary (x1.6) and mythic (x2.1) items have the higher numbers. So both have a place in one build.
- Elite powers are rows in `Data.ELITES`: what they lend is a number where possible, and what they do is in `_elite_acts`.
- A prompt to choose between two things beats a third small bonus.
- On v0.20 (owner feedback): FPS steady, unique drop rate feels good, new Items page is comfortable. Early level 1-2 boss damage is intentionally gentle for learning patterns.
- For v0.21: map items carry 1 to 4 mechanical modifiers (`Data.MAP_MODS`) and are spent when a run ends, while plain maps remain free. 6 new maps extend the Atlas to 20 maps using 2 new shapes (`cross` and `rings`) and share themed unique pools with the 14 original core maps. A 17-stone Map tree (`atlas.gd`) gives 1 point per beaten map, free to reset.
- For v0.22: the Android Back key (and Escape) at the title opens a "Leave the game?" dialog instead of doing nothing, since the owner expected a quit prompt. Six new horde maps (fen, barrow, thicket, cinder, maw, eclipse) reuse the twelve bosses and thirteen monster kinds and fill the empty Atlas grid columns, so the road branches more and looks like a tree. Fen and barrow are gated behind the abbey and the village, not the graveyard, so the first win still opens exactly two maps.

- For the Atlas radial tree: the 25-stone tree is drawn by a new `scripts/atlas_view.gd` as a single radial field (eight branches from the Atlas Gate, stones radius 22 small / 26 start / 34 notable, real taps pick the nearest within 48 units) instead of 92px grid buttons, so no lines cross and no stones overlap. Positions are polar (ring, angle) in `atlas.gd`; EDGES/valid/neighbors are unchanged, so saves and reset are unaffected. Flat 88px Buttons with `MOUSE_FILTER_IGNORE` sit on top only for the fits check (>=87.9px) and the shots.gd find/press; they never intercept a real tap, so overlapping targets cannot mis-route one, and the test emits their pressed signal directly. The test is not loosened.

- For map prerequisites: fen, thicket, cinder and maw now open after the map that features the same boss (Crypt, Wood, Forge, Catacombs) instead of a different line's map. The Barrow stays after the Village, because moving it to the graveyard would make the first win open three maps instead of two. Eclipse was already after the Spire. A map won before a re-gate still stays open (`main.gd` open_level:183). Shipped as build 110.
- For the map choice radial + 6 new maps (build 116): the grid becomes a radial field by depth from the Graveyard (`scripts/map_field.gd`) with roads drawn and pick-nearest taps, and 6 maps (Drowned Chapel, Bramble Crown, Cinder Deep, Marrow Deep, Starfall Terrace, Last Gauntlet) chain onto existing branches, so the unlock graph and core gates are unchanged (still 32 maps). 88px IGNORE targets for the fits/shots, real taps go through the field's pick-nearest.
- For the zoomable map field (build 120): the 88px button targets overlapped badly at 32 maps, so the field was rewritten to mirror `tree_view.gd` (zoom/pan canvas, pinch/drag/wheel). A zoomable/pannable field must NOT have buttons on it, because a zoomed button leaves the screen and fails the fits check; the UI test drives `_pick(id)` directly. Maps spread STEP=118px apart so icons never overlap. Also completes the 6 maps from build 116 (they were in Data.MAPS but missing icons, CHIEFS, sim.gd monsters, view.gd STYLE, ATLAS, and absent from CI matrices, so they were never load- or bot-tested before).

## Versions

| | |
|---|---|
| 0.4 to 0.7 | passives, minions, sound, sockets for one skill, 3D |
| 0.8 to 0.9 | nine places for items, 14 maps from seeds, 12 bosses, trials |
| 0.10 to 0.12 | five elements, sockets in all equipment, triggers, auras, shouts, soul shield |
| 0.13 to 0.14 | new graphics, fierce bodies, heroes page |
| 0.15 | free sockets, chains of triggers, new run display |
| 0.16 | random items, skill levels, 12 heroes, 90 unique items |
| 0.17 | levels 1 to 12 open, larger maps, new look on all maps, progress code |
| 0.18 | two changes for each main skill, tree with 260 stones, equipment seen on the hero |
| 0.19 | saved builds |
| 0.20 | storage, road of maps, 12 elite powers, rarer unique items, stronger legendary items |
| 0.21 | 6 new maps (20 total), `cross` and `rings` shapes, map items with 10 modifiers, 17-stone Atlas Map tree |
| 0.22 | Back key asks before quitting; 6 more maps fill the Atlas road to 26 places |
| 0.23 | The Atlas map tree grows from 17 to 25 stones: four cardinal branches (Long Road, Deep, Old Way, Crown) join the four diagonal ones, filling the whole 5x5 grid |

| 0.24 | Radial Atlas tree (`atlas_view.gd`, one drawn field, pick-nearest taps, 88px IGNORE test targets) + fen/thicket/cinder/maw re-gated behind their boss's line; shipped as build 110.
| 0.25 | Radial map choice (`scripts/map_field.gd`, depth layout, roads, pick-nearest taps) + 6 new maps (32 total) chained onto existing branches, unlock graph/core gates unchanged; shipped as build 116.
| 0.26 | Map field zoomable/pannable (mirrors `tree_view.gd`, no buttons on field, test drives `_pick` directly) + completes the 6 new maps (icons, CHIEFS, sim.gd, view.gd STYLE, ATLAS, CI matrices); shipped as build 120. |

## Ideas for next, not yet agreed with the owner

1. Changes at level 10 and 20 for skills with a button and for supports. Only main skills have them so far.
2. Balance at level 11 and above, starting with the weak ones in `testing.md`.
3. More heroes, each with a trait that suggests a build nobody plays yet.
4. A reason to return to a map: modifiers a player puts on a map for better finds. The road of maps from v0.20 is the place for it.
5. More kinds of monsters. 13 kinds share 8 bodies.

Ask the owner how the last version felt before you choose. Their answer is worth more than this list.

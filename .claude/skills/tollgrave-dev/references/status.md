# Where the work stands

Written after v0.22. **Rewrite this file at the end of each session**, also when you stop in the middle. It is the first thing the next assistant reads after `SKILL.md`. Check it against `git log` and `gh release list`, because those are never out of date.

## Now

- Newest release: **v0.22.0**, on `main` once `ci.py release` finishes. Branch `atlas-web` held the work (quit dialog + 6 new maps), merged to `main`.
- The full test passed on the branch: run `52974569382`, 0 errors, 259 UI/map checks, all 26 maps, all 12 heroes. (One earlier run `52970445291` exited 1 on a Godot shutdown "resources still in use at exit" warning, which is harmless per `traps.md`; the re-run passed clean.)
- Owner has **not said yet** how v0.22 plays on the phone.

## What changed in v0.22

1. **Back key asks before quitting.** `hud.go_back()` at the title (no menu open) now opens a `show_quit()` "Leave the game?" dialog with Stay/Quit, instead of doing nothing. `main.leave()` is unchanged. Test in `shots.gd` ("back at the title asks before quitting", snap `2-quit`). The Settings "Quit game" button still works as before.
2. **Six new horde maps** fill the Atlas road to 26 places, so it looks fuller and branches more like a tree:
   - `fen` (The Frozen Fen, ringer, isles, after abbey) - ice-blue marsh.
   - `barrow` (The Barrow Downs, keeper, fork, after village) - grassy mounds.
   - `thicket` (The Bramble Thicket, huntress, winding, after abbey) - dark hedge maze.
   - `cinder` (The Cinder Wastes, smith, cross, after village) - burnt ruins, embers.
   - `maw` (The Maw, colossus, cave, after bastion) - deep bone cavern.
   - `eclipse` (The Eclipse, seer, rings, after spire) - dark star sky.
   - All reuse the 12 existing bosses and 13 monster kinds; new monster tables in `HORDE`, new `CHIEFS`, new `STYLE` entries, icon `p_<id>.svg` each. Drops reuse the themed unique pool of the sibling map.
   - **Gating:** fen and barrow are NOT after the graveyard (that would open 4 maps on the first win and break the "first win opens two maps" check). Fen is after the abbey, barrow after the village. The first graveyard win still opens exactly abbey + village. Locked by a new block in `smoke.gd` `_check_saves`.

## Ask the owner first

1. Do the 6 new maps look and feel distinct on the phone? (I could not get a vision tool to read the CI pictures, so they were checked only by the test passing and by the LOAD log: triangle and draw-call counts were in the normal range.)
2. Is the Back-key quit dialog comfortable, or should it also offer "background" instead of fully quitting?
3. Are the new gating choices (fen after abbey, barrow after village) good, or should some of the six open straight off the graveyard?

## Suggested next ideas (not yet agreed with the owner)

1. Changes at skill level 10 and 20 for button skills and supports (only main skills have them so far).
2. Balance at level 11 and above, starting with the weak ones below.
3. More kinds of monsters (13 kinds share 8 bodies). The 6 new maps reuse them, so new bodies would make the new maps feel fresher.
4. More map-tree (atlas.gd) stones, since the owner likes the tree shape: the road is now fuller than the 17-stone tree.

## Known weak points

From v0.21 bot run `52634363691` (20 maps, 960 fights at lv 1/5, 480 at lv 11). The 6 new maps have no separate bot numbers yet (they reuse bosses/monsters, so expect similar).

| What | How bad |
|---|---|
| Overall base / free / loot | lv 1: 98% / 94%, lv 5: 94% / 90%, lv 11: 69% / 51% / 54% |
| Random builds of Gravebinder at lv 11 | 5% |
| Reaver, Witch and Monk with rolled items only | 17%, 17%, 27% |
| Hardest maps at lv 11 | belfry 34%, bastion 40%, crypt 43%, causeway 43%, forge 45%, village 45% |
| Anchorite reaches the boss slowly | 275 s median in v0.20 |

More numbers are in `testing.md`, more ideas in `decisions.md`.

## Words the owner uses

Short messages carry a decision. "Oke lanjutkan" or "ikut saranmu" accepts your last suggestion. "Deploy aja" means publish. Several wishes in one message are one version if they fit together. "Hehe" at the end marks a wish they would enjoy, not a joke.

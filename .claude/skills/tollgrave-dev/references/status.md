# Where the work stands

Written after build 110 (merged to `main`). **Rewrite this file at the end of each session**, also when you stop in the middle. It is the first thing the next assistant reads after `SKILL.md`. Check it against `git log` and `gh release list`, because those are never out of date.

## Now

- Newest release: **build 120** (merged to `main` at `55ba3b1`, CI green 0 errors, 291 checks, `tollgrave.apk` attached at https://github.com/ululazq/survival-arpg/releases/tag/build-120). The map choice is now a **zoomable, pannable radial field** (`scripts/map_field.gd`, rewritten to mirror `tree_view.gd`): maps on depth rings spread STEP=118px apart so icons never overlap, roads drawn, pinch/drag/wheel zoom (0.2 to 1.6), off-screen cull, labels at zoom>0.42. No buttons on the field (a zoomed button leaves the screen and fails fits); the UI test drives `_pick(id)` directly like the passive-tree test. Also **completes the 6 maps** added in build 116 (chapel, crown, deep, marrow, terrace, gauntlet) which were in `Data.MAPS` but missing icons, CHIEFS, sim.gd monsters, view.gd STYLE, ATLAS, and were absent from the CI matrices, so they were never load- or bot-tested before; all added now.
- Nothing in progress; `map-zoom` is merged to `main` and released. `main` is clean and in sync with `origin/main`.
- Owner has **not said yet** how build 120 plays on the phone. Especially: does the zoom/pan feel right on the map field, and do the 6 new maps look/play well (they reuse existing bosses/bodies/plants, so their look is a tint/prop remix of their parent map). I cannot see the render; the maths says no icon overlap (STEP=118 >> ICON=30), but only the owner's eyes confirm the zoom/pan feels good on a phone.

## Shipped in build 110 (was branch `atlas-radial`)

- Atlas tree now radial (`atlas_view.gd`): replaces the 5x5 grid of 92px buttons with a drawn 600x600 field. Stones radius 22 small / 26 start / 34 notable; branch angles spread so no two stones overlap and no two edges cross (checked in Python). Real taps pick the nearest stone within 48 units and show its details; the page re-renders around the pick. The detail panel and Take/Remove action are unchanged. Flat 88px transparent Buttons on top (tooltip = stone name, `MOUSE_FILTER_IGNORE`) carry the UI test's find/press and the >=87.9px size check; they never intercept a real tap, so overlapping targets can't mis-route one.
- Prerequisite regates (`data.gd`): fen after crypt, thicket after wood, cinder after forge, maw after catacombs. `tests/smoke.gd` updated: asserts the new gates, asserts the old Abbey/Village gate no longer opens fen/thicket/cinder, and keeps barrow after village and eclipse after spire.

## Shipped in build 116 (branch `map-radial`)

- **Radial map choice** (`scripts/map_field.gd`, new file): replaces the grid in `show_maps` with a 604px radial field laid out by depth from the Graveyard (roads from `Data.roads`, icons on rings), real taps pick the nearest map within 48 units, and the detail panel/_map_pick logic is unchanged. Flat 88px `MOUSE_FILTER_IGNORE` targets (tooltip = map name) carry the UI test/size check and never intercept a real tap.
- **6 new maps** (`data.gd`): Drowned Chapel (after Barrow), Bramble Crown (after Thicket), Cinder Deep (after Cinder), Marrow Deep (after Maw), Starfall Terrace (after Eclipse), Last Gauntlet (after Sanctum, two-boss duel). All chain onto existing branches, so the existing unlock graph and the core gates are unchanged; total 32 maps.

## Shipped in build 120 (branch `map-zoom`)

- **Zoomable map field** (`scripts/map_field.gd`, rewritten): the radial map choice now mirrors `tree_view.gd`: a zoom/pan canvas (pinch, drag, wheel; 0.2 to 1.6) with maps on depth rings spread STEP=118px apart so icons never overlap, roads drawn, off-screen cull, labels at zoom>0.42. No buttons on the field (a zoomed/panned button leaves the screen and fails the fits check), so the UI test drives `_pick(id)` directly (new `pick_map` helper in `tests/shots.gd`), like the passive-tree test. Replaces the fixed 88px button targets from build 116, which overlapped badly at 32 maps.
- **Completes the 6 maps** from build 116: they were in `Data.MAPS` but missing `p_<id>.svg` icons, `CHIEFS` minibosses, `sim.gd` monster tables, `view.gd` STYLE, and `ATLAS` entries, and were absent from the `build.yml` props/maps/bots matrices, so they were never load- or bot-tested before. All added: icons cloned from parent map, CHIEFS/minions/styles remixed from parent, and added to CI matrices. Build 120 is the first time the 6 maps actually load and run bots.

## Ask the owner first

1. Does the radial tree look clean and readable on the phone (no crowding), or does it still need work? (I cannot see the render; the maths says no overlaps or crossings, but only the owner's eyes confirm it.)
2. How did v0.22 (Back quit dialog + 6 new maps) and v0.23 (25-stone tree) feel on the phone?

## Suggested next ideas (not yet agreed with the owner)

1. Changes at skill level 10 and 20 for button skills and supports (only main skills have them so far).
2. Balance at level 11 and above, starting with the weak ones in `testing.md`.
3. More heroes, each with a trait that suggests a build nobody plays yet.
4. New monster bodies (13 kinds share 8); the 6 new maps reuse them, so new bodies would refresh them.
5. A new Atlas mod key for a future cardinal branch: movement speed, cooldown, or max HP.
6. Map modifiers as a reason to return to a map (the road of maps from v0.20 is the place for it).

## Known weak points

From v0.21 bot run `52634363691` (20 maps, 960 fights at lv 1/5, 480 at lv 11). The 6 new maps (v0.22) and 8 new tree stones (v0.23) have no separate bot numbers yet; the tree stones reuse existing mods, so expect the same. The regated maps (fen/thicket/cinder/maw) change when they open, not their balance, so expect the same. Build 110 re-ran the full suite with 0 errors and the same load numbers.

| What | How bad |
|---|---|
| Overall base / free / loot | lv 1: 98% / 94%, lv 5: 94% / 90%, lv 11: 69% / 51% / 54% |
| Random builds of Gravebinder at lv 11 | 5% |
| Reaver, Witch and Monk with rolled items only | 17%, 17%, 27% |
| Hardest maps at lv 11 | belfry 34%, bastion 40%, crypt 43%, causeway 43%, forge 45%, village 45% |
| Anchorite reaches the boss slowly | 275 s median in v0.20 |

More numbers are in `testing.md`, more ideas in `decisions.md`.

## Words the owner uses

Short messages carry a decision. "Oke lanjutkan" or "ikut saranmu" accepts your last suggestion. "Deploy aja" means publish. Several wishes in one message are one version if they fit together. "Hehe" at the end marks a wish they would enjoy, not a joke. When a clarifying question times out, decide the small thing yourself and say what you decided.
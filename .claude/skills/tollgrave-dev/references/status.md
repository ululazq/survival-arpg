# Where the work stands

Written after v0.23 and the in-progress atlas-radial work. **Rewrite this file at the end of each session**, also when you stop in the middle. It is the first thing the next assistant reads after `SKILL.md`. Check it against `git log` and `gh release list`, because those are never out of date.

## Now

- Newest release: **v0.23.0**, on `main` once the CI run passes and `ci.py release` finishes.
- In progress on branch `atlas-radial` (committed, **not merged, not released**): (1) the Atlas tree is drawn radial by `scripts/atlas_view.gd` - one field, eight branches from the Atlas Gate, no crossing lines, no overlapping stones, tap-pick-nearest within 48 units; `atlas.gd` positions are polar (ring, angle) and EDGES/valid are unchanged, so saves and reset are safe; (2) fen, thicket, cinder and maw are gated behind their own boss's line (Crypt, Wood, Forge, Catacombs) instead of a different line's map; the Barrow stays after the Village (moving it to the graveyard would make the first win open three maps instead of two); eclipse was already after the Spire. A map won before a re-gate still stays open (`main.gd` open_level:183). The smoke test asserts the new gates and that the old Abbey/Village gate no longer opens them.
- Full CI is running on `atlas-radial`; the result and the fetched pictures decide the next step. Then docs, merge to `main`, `ci.py release`.
- Owner has **not said yet** how v0.22 or v0.23 plays on the phone.

## What changed in v0.23

The Atlas map tree (`atlas.gd`) grew from 17 to 25 stones, filling the whole 5x5 grid. Four cardinal branches join the four diagonal ones, each a small stone leading to a notable:

- **The Long Road** (up): Keen Eye, The Collector (find + dust) - farming uniques.
- **The Deep** (down): Restless Dead, The Horde (spawn + elite) - denser crowds.
- **The Old Way** (left): Quick Study, The Scholar (xp + skill_xp) - faster learning.
- **The Crown** (right): Sure Strike, The King's Bane (bossdmg + stun_dmg) - boss killing.

All eight reuse the existing Atlas mod keys (no new rule in `sim.gd` or `main.gd`), so balance is unchanged. 26 maps give 26 points; 25 stones (root included) cost 25, so a full tree still leaves one point over. Icons reuse existing `assets/icons` SVGs (blink, chalice, breath, banner, cantor, brand, axe, bough) - no new art.

The four diagonal branches (Hunt, Relic, Vault, Throne) and all their stones are unchanged; old saves with `atlas_tree` are safe.

## In progress on `atlas-radial` (see Now)

- Atlas tree now radial (`atlas_view.gd`): replaces the 5x5 grid of 92px buttons with a drawn 600x600 field. Stones: radius 22 small / 26 start / 34 notable; branch angles spread so no two stones overlap and no two edges cross (checked in Python); one tap selects the nearest stone within 48 units and shows its details; the page re-renders around the pick. The detail panel and Take/Remove action are unchanged.
- Prerequisite regates (`data.gd`): fen after crypt, thicket after wood, cinder after forge, maw after catacombs. `tests/smoke.gd` updated: asserts the new gates, asserts the old Abbey/Village gate no longer opens fen/thicket/cinder, and keeps barrow after village and eclipse after spire.

## Ask the owner first

1. Does the radial tree look clean and readable on the phone (no crowding), or does it still need work? (I cannot see the render; the maths says no overlaps or crossings, but only the owner's eyes confirm it.)
2. How did v0.22 (Back quit dialog + 6 new maps) and v0.23 (25-stone tree) feel on the phone?

## Suggested next ideas (not yet agreed with the owner)

1. Changes at skill level 10 and 20 for button skills and supports (only main skills have them so far).
2. Balance at level 11 and above, starting with the weak ones in `testing.md`.
3. More heroes, each with a trait that suggests a build nobody plays yet.
4. New monster bodies (13 kinds share 8); the 6 new maps reuse them, so new bodies would refresh them.
5. A new Atlas mod key for a future cardinal branch: movement speed, cooldown, or max HP.

## Known weak points

From v0.21 bot run `52634363691` (20 maps, 960 fights at lv 1/5, 480 at lv 11). The 6 new maps (v0.22) and 8 new tree stones (v0.23) have no separate bot numbers yet; the tree stones reuse existing mods, so expect the same. The regated maps (fen/thicket/cinder/maw) change when they open, not their balance, so expect the same.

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
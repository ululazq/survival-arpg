# Where the work stands

Written after v0.23. **Rewrite this file at the end of each session**, also when you stop in the middle. It is the first thing the next assistant reads after `SKILL.md`. Check it against `git log` and `gh release list`, because those are never out of date.

## Now

- Newest release: **v0.23.0**, on `main` once the CI run passes and `ci.py release` finishes. Branch `atlas-tree` held the work (8 new Atlas-tree stones), merged to `main`.
- The full test passed on the branch (run number goes here once CI finishes). `_check_atlas_tree` gained two checks for the cardinal branches.
- Owner has **not said yet** how v0.22 or v0.23 plays on the phone.

## What changed in v0.23

The Atlas map tree (`atlas.gd`) grew from 17 to 25 stones, filling the whole 5x5 grid. Four cardinal branches join the four diagonal ones, each a small stone leading to a notable:

- **The Long Road** (up): Keen Eye, The Collector (find + dust) - farming uniques.
- **The Deep** (down): Restless Dead, The Horde (spawn + elite) - denser crowds.
- **The Old Way** (left): Quick Study, The Scholar (xp + skill_xp) - faster learning.
- **The Crown** (right): Sure Strike, The King's Bane (bossdmg + stun_dmg) - boss killing.

All eight reuse the existing Atlas mod keys (no new rule in `sim.gd` or `main.gd`), so balance is unchanged. 26 maps give 26 points; 25 stones (root included) cost 25, so a full tree still leaves one point over. Icons reuse existing `assets/icons` SVGs (blink, chalice, breath, banner, cantor, brand, axe, bough) - no new art.

The four diagonal branches (Hunt, Relic, Vault, Throne) and all their stones are unchanged; old saves with `atlas_tree` are safe.

## Ask the owner first

1. Does the fuller tree look like a skill tree on the phone now? Is it readable, or do the stones crowd?
2. Are the four cardinal branches' themes worth taking, or should one be swapped for something new (a new mod key, e.g. cooldown or movement)?
3. How did v0.22 feel (back-key quit dialog + 6 new maps) if you have tried it?

## Suggested next ideas (not yet agreed with the owner)

1. Changes at skill level 10 and 20 for button skills and supports (only main skills have them so far).
2. Balance at level 11 and above, starting with the weak ones in `testing.md`.
3. More heroes, each with a trait that suggests a build nobody plays yet.
4. New monster bodies (13 kinds share 8); the 6 new maps reuse them, so new bodies would refresh them.
5. A new Atlas mod key for a future cardinal branch: movement speed, cooldown, or max HP.

## Known weak points

From v0.21 bot run `52634363691` (20 maps, 960 fights at lv 1/5, 480 at lv 11). The 6 new maps (v0.22) and 8 new tree stones (v0.23) have no separate bot numbers yet; the tree stones reuse existing mods, so expect the same.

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

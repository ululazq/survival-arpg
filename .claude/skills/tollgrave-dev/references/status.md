# Where the work stands

Written after v0.21. **Rewrite this file at the end of each session**, also when you stop in the middle. It is the first thing the next assistant reads after `SKILL.md`. Check it against `git log` and `gh release list`, because those are never out of date.

## Now

- Newest release: **v0.21.0, build-96**, on `main`. The full test passed with no errors (`390` UI/map checks, all 20 maps, all 12 heroes).
- Nothing is half finished. Branch `atlas` is merged, so start a new branch from `main`.
- Owner confirmed for v0.20: FPS steady, unique drop rate feels good, new Items page is comfortable. Early level 1-2 boss damage felt gentle, confirmed normal under current scaling (`x1.00` at level 1, `x1.22` at level 2).
- The owner has **not said yet** how v0.21 plays on the phone.

## Ask the owner first

1. How comfortable is scrolling the 6x5 Atlas web and tapping stones in the new Map tree on the phone?
2. Are the map item modifier bonuses and drop rates (1 per win, 35% on loss with a trophy) rewarding enough without feeling mandatory?
3. Do the 6 new maps feel distinct to play (`cross` and `rings` layouts)?
4. Should early level 1-2 boss damage stay gentle or hit harder?

## Suggested next ideas (not yet agreed with the owner)

1. Changes at skill level 10 and 20 for button skills and supports (only main skills have them so far).
2. Balance at level 11 and above, starting with the weak ones below.
3. More kinds of monsters (13 kinds share 8 bodies).
4. Atlas Map tree expansion: deeper outer ring or more notable choices tied to specific map types/bosses.

## Known weak points

From v0.21 bot run `52634363691` (20 maps, 960 fights at lv 1/5, 480 at lv 11):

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

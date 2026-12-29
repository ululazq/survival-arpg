# Where the work stands

Written after v0.20. **Rewrite this file at the end of each session**, also when you stop in the middle. It is the first thing the next assistant reads after `SKILL.md`. Check it against `git log` and `gh release list`, because those are never out of date.

## Now

- Newest release: **v0.20, build-92**, on `main`. The full test passed with no errors.
- Nothing is half finished. All branches are merged, so start a new one from `main`.
- The owner has **not said yet** how v0.20 plays on the phone.

## Ask the owner first

1. Is it still a steady frame rate, above all with many elites on a map? The owner last confirmed it for v0.17.
2. Do unique items come too rarely now? They went from two or three in each win to about one in two wins.
3. Is the new Items page comfortable to use with a thumb?

## Suggested next: v0.21, maps as items

This was **proposed to the owner and not answered yet**. Ask before you build it. If the owner simply says "lanjutkan" right after reading the proposal, that is a yes.

The wish behind it: a reason to go back to a map that is already won, and a choice of how much danger to take. As in Path of Exile, but with names and numbers of our own.

A plan that fits the code. Change it if you find something better:

1. **Data.** A table `MAP_MODS` beside `ELITES` in `data.gd`. Each row has a name, a text with a real number, what it does and how much better the finds become. Aim for mechanics, not only more HP: elites have one more power, the ground burns where monsters die, bosses hold one more trial, healing is halved.
2. **The item.** A map item is a small dictionary: map id, level, list of modifiers. Rarity can follow the five kinds of `Loot.KINDS`. Keep it apart from `bag`, which holds 120 things to wear, and give it a limit of its own.
3. **Rules.** `Sim._init` gets the list as a last argument with an empty default, so no existing call or test changes. Look at how `lent_mods` feeds `m()` for a pattern of modifiers that come from outside the build.
4. **Finds.** `find_chance` in `main.gd` is the one place for unique items. Give it the bonus there.
5. **Page.** `show_maps` in `hud.gd` has the road and a panel on the right. The modifiers belong in that panel, above the button to enter. The panel is already full for The Hollow Throne, so take the longest case first.
6. **Saves.** Add the new part to `PLACES` in `main.gd`, so the progress code carries it, and let an old save load without it. Extend `_check_saves`.
7. **Tests.** Each modifier must change a fight (see `_check_elites` for the pattern). A run with the worst modifiers has to be possible to win, and one without any must stay exactly as it is now.

## Known weak points

| What | How bad |
|---|---|
| Random builds of the Gravebinder at level 11 | bots win 3% |
| Nine rolled legendary and mythic items against nine unique ones | bots win 55% against 72%, but they do not choose items that suit the build |
| Reaver, Witch and Monk with rolled items only | 14%, 17%, 25% |
| Anchorite needs very long to reach the boss | 275 seconds in the middle, once 679 |

More numbers are in `testing.md`, more ideas in `decisions.md`.

## Words the owner uses

Short messages carry a decision. "Oke lanjutkan" or "ikut saranmu" accepts your last suggestion. "Deploy aja" means publish. Several wishes in one message are one version if they fit together. "Hehe" at the end marks a wish they would enjoy, not a joke.

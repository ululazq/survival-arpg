# Testing, balance, publishing

## What runs where

| Job | Does | Fails when |
|---|---|---|
| `build` | Builds or fetches models, checks scripts, plays through all menus (`tests/shots.gd`), pictures of looks and figures, makes and signs the APK | a script error, `CLICK FAIL`, a wrong key |
| `maps` | Each map up to its boss, every trial of every boss, pictures (`tests/maps.gd`) | a boss is not reached, a trial does not run or end |
| `bots` | Four heroes on one map, 20 fights each: default build and random builds, at level 1, 5 and 11. The job with `reaver` on `graveyard` also runs all `_check_*` of `tests/smoke.gd` | script error, no boss reached, a run that never ends |
| `publish` | Only on `main`: a release `build-N` with the APK | |

`ci.py full` starts it for the branch, `ci.py report <run>` reads it again, `ci.py rates <run>` shows win rates. `ci.py looks` runs only the pictures of the graphics.

## Writing a check

- Rules belong in `tests/smoke.gd`. Build a `Sim` with exactly what you test, step it, compare with a fight without it. On a defect: `printerr("SCRIPT ERROR: what is wrong: ", values)`. That phrase makes the run fail.
- Menus belong in `tests/shots.gd`: `press("text")`, `check("what should be true", condition)`, `await fits("name")`, `await _snap("name")`.
- Print the values that help to find the cause. The next reader only has the log.
- Set seeds. Use the worst case on purpose instead of waiting for it.
- **"Changes something" is the minimum for content.** To prove it, use a hero who cannot fall, two strengths of enemies and enough time. Weak enemies die of one hit either way, strong ones hide what happens at a kill.
- If you find a defect that the tests missed, write the check first and see that it would fail.

## Win rates to compare with

From v0.18, 672 fights at level 1 and 5, 336 at level 11, for all heroes and maps.

| | level 1 | level 5 | level 11 |
|---|---|---|---|
| default builds | 98% | 93% | 65% |
| random builds | 94% | 88% | 47% |

- The bot plays carefully but not cleverly, so a person does better. Random builds should lose more often. That shows that building well matters.
- Level 11 of a hero has 28 fights. Below 30% or above 95% for a default build is worth a look. A difference of 15 points between two versions may be chance.
- Known weak at level 11 in v0.18: Gravebinder (default 28%, random 0%), random builds of Alchemist (25%) and Crow (28%), default Reaver (39%).
- Hardest maps at level 11: crypt 27%, causeway 35%, forge 39%. Easiest: the maps with only bosses, about 80%.
- To make something harder, prefer a mechanic to HP. To make something easier, first ask what killed the bot.

## Publishing

1. Version in `export_presets.cfg` (`version/name`). The number of the build counts by itself.
2. README, DESIGN, CREDITS, `decisions.md`.
3. A full run of the branch has passed, and you have looked at the pictures.
4. `git switch main && git merge --ff-only <branch> && git push`
5. `python .claude/skills/tollgrave-dev/scripts/ci.py release` waits for the run and lists the releases.
6. Is the APK attached? `gh release view build-N --json assets`
7. Tell the owner, with the link to the release.

If the run on `main` fails, nothing is published. Repair it on a branch and merge again. A build that is already published and broken is answered with a new one, never by deleting: phones cannot go back to a lower number without losing the saves.

## Local checks

Without Godot, only these work here: `content.py`, `git diff --check`, and reading. For a rule with difficult numbers, a few lines of Python that repeat the formula are quick and worth it.

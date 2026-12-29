# Recipes

Contents: [the method](#the-method-for-everything) · [main skill](#main-skill) · [skill with a button](#skill-with-a-button) · [support](#support) · [trigger](#trigger) · [aura or hex](#aura-or-hex) · [passive](#passive-of-a-build) · [change of a main skill](#change-of-a-main-skill) · [unique item](#unique-item) · [random items](#random-items) · [stone or keystone](#stone-or-keystone) · [hero](#hero) · [map](#map) · [monster](#monster-and-miniboss) · [boss, move, trial](#boss-move-trial) · [screen](#screen-or-setting)

## The method for everything

1. Pick the most similar thing that exists, and `grep -n '"<its id>"' -r scripts tests tools`. The lists below are what that gave when they were written.
2. Give the new thing an id: short, lower case, not used anywhere (`grep -rn '"newid"' scripts`). Ids of skills, supports, items, passives and powers are asked with the same functions, so two things must never share one. An id is forever, because it is in saves.
3. Add the row in the table, then the rule, then icon, sound, effect, then test, then counts in README.
4. Run `content.py`. It finds a missing icon, look, drop, style and many others.

Icons: `python .claude/skills/tollgrave-dev/scripts/icons.py find skull`, then `icons.py newid=lorc/skull-mask`. Choose a picture that says what the thing does and still reads at 24 pixels.

Texts of the game are short English sentences that say exactly what happens, with the real numbers: "Hits have a 25% chance to shock. Shocked enemies take 25% more damage." No praise, no buzzwords, no em dash. A number in the text must be the number in the rule. Change both together.

Start values: copy the numbers of the sibling and change as little as possible. Then let the bots tell.

## Main skill

Works by itself, and can also stand in another socket with a button or trigger. So it needs both ways.

- `data.gd` `MAINS`: `rate` (seconds), `mult` (damage), `range`, `kinds` (what supports fit: melee, proj, area, minion, use ...), `tags` (element and what bonuses count), `text`
- `data.gd` `SKILLS`: name, `cd`, text for the way with a button
- `data.gd` `LONG_MAIN` or `LONG` if it lasts, `BUILD_UPS` for upgrades that fit it
- `sim.gd` `_use_main`: what one use does. `_cast`: what the button does, stronger, because it comes seldom
- `sim.gd` `SOUND_MAIN` and `SOUND_OF`, and `SHOTS` if "one more" means one more projectile
- `sim.gd` `_bolt` and `_bolts` if it is a projectile with a way of its own to fly
- `forms.gd` `ALL`: two steps with two changes each, and `THINGS` if one counts something ("n")
- `view.gd` `_swing_now`: the movement of the hero. `_draw_bolt`, `_started`, `_draw_effect`: what it looks like
- `tests/shots.gd`: one row in the list of combinations, so there is a picture
- README: number of active skills and of main skills

Shape example: `caustic` (projectile that leaves something), `rend` (melee), `nova` (around the hero), `corpse` (needs something to aim at), `skeletons` (minions).

## Skill with a button

`SKILLS`, `KINDS` (what supports fit), the table of elements in `Data.element` if it deals damage, `_cast` in `sim.gd`, `SOUND_OF`, effect in `view.gd`. A movement skill also goes into `MOVES`. It must move the hero out of danger at once, and walls must stop it. Example: `golem`, `ward`, `vault`.

`_cast` returns whether something happened. If a skill needs a target and there is none, return `false`, so the button does not start to recharge for nothing.

## Support

- `SUPPORTS`: name, `need`, text. `need` says where it fits: `""` skills with damage, `"any"`, `"lead"` only the main skill, `"proj"`, `"area"`, `"melee"`, `"minion"`, `"long"`, `"aura"`, `"cry"`, `"use"`. Every case is in `Data.works`. If it does nothing for a skill, `works` has to say no, because the menu tells the player what a support changes.
- Rule: only a number means a row in `MORE` in `sim.gd`. Anything else is `sup("id")` at the right place (see `architecture.md`, "Where a new rule belongs").
- It must work for a main skill and for one with a button or trigger. Test both.
- Give strong ones a price: slower, weaker in another way, costs HP.

Example: `heavy` (number), `mounting` (condition), `bloodcry` (shouts), `ricochet` (projectiles).

## Trigger

A support with `"trigger": true` and need `cast`. Call `_trigger("id")` where the event happens. `_triggers` does the rest: order, rest and the rule that nothing cast by a trigger sets off another. The event must be possible for every build. Add it to the list `cast` in `_use_everything`. `_check_links` tests each one for 90 seconds and may need help to bring the event about, as `onbreak` shows.

## Aura or hex

`AURAS` with the share of spirit it locks, and `r` for a hex (its reach). `SKILLS` for name and text. Vigils start with `v_`, heralds and hexes with `h_`. The rule asks `lit.get("v_x", 0.0)` or `_hex("h_x", enemy)`, which already hold strength and level. Give a boss about half of a hex, as `h_lead` does. Colour in `view.gd` `VIGILS`. Never draw a hex in red. Count in README.

## Passive of a build

`PASSIVES`, and `has("id")` in `sim.gd`, or only `mods`. Each build has two, so it should shape the build and not be a small bonus.

## Change of a main skill

`forms.gd`. Both choices of a step must be worth taking. The first step (level 10) changes how many, how large or how fast. The second (level 20) changes what the skill is. A new kind of number needs a line in `text()` and a rule with `f("key")` in `sim.gd`. `_check_forms` compares fights with and without each change and lists those that do nothing.

## Unique item

- `UNIQUES`: name, slot, `type` for weapons, few `mods`, a text with one rule nobody else has
- rule with `has("id")` in `sim.gd`
- a map that drops it, in `drops` of `MAPS`
- `outfit.gd` `UNIQUES`: shape, dye, colour of the trim. Rings and earrings have none. A new shape: see `art.md`
- icon, count in README

A good one makes somebody think of a build they would not play otherwise. A state for it (a timer, a counter) is a variable of `sim.gd` with a comment that says for whom.

## Random items

`loot.gd`: `MODS` for lines with their values for each tier and the places they can be on, `BASES` for bases (then `outfit.gd` `BASES` as well), `POWERS` for mythic powers, asked with `has("y_id")`. A new key of a bonus needs a text in `tree.gd` `LABELS` or a case in `describe()`, and a rule that reads `m("key")`.

## Stone or keystone

`tree.gd`. Each of the six sectors has the same slots, so a new slot appears six times: a position in `SLOTS`, its ways in `_build`, content in `FAR` or `OUTER` for all six. Keep every loop closed so that paths have choices. A keystone changes a rule and has a price: id, name, text, icon `k_<id>.svg`, `has("id")` in `sim.gd`. `_check_keystones` compares fights with and without each. Ids of stones (`3xk`) are in saves: never move content of one slot to another. README holds the number of stones and keystones.

## Hero

- `HEROES`: name, `sector` (start in the tree), HP, speed, a `text` with one trait, a `build` that uses every socket well. Every support in it has to change something, and its auras have to burn at the start. Tests check both.
- the trait in `sim.gd`, by `hero_id == "x"`. It helps many builds and never forbids one.
- `models.gd` `HEROES`, `tools/make_figures.py`: a function of that name, and its place in `ALL`
- `tests/figures.gd` weapon for the picture, `tests/shots.gd` list of pictures
- `build.yml` job `bots`, list `heroes`: jobs have a time limit, so start a new group rather than a fifth hero in one
- README

The body must be told from its shadow alone, with a hidden face and glowing eyes. See `DESIGN.md`, "Bodies".

## Map

- `MAPS`: name, `bosses`, `enter` (text of the button), `after` (which maps open it), `plan` for `land.gd`, `text`, `drops`
- `CHIEFS`: two minibosses with names and moves
- `sim.gd`: the table of monsters by time, near `"orchard": [[SIREN`
- `view.gd` `STYLE`: tone, ground, edges, props, plants, air
- `main.gd` `start`: which music
- `build.yml`: job `maps` (a pair of maps for each machine), job `bots`, and the list for `tests/props.gd`
- README

`_check_lands` proves for many seeds that the road can be walked. A new `shape` is a function in `land.gd`. Look at `plan-<map>-*.png` from above and all `map-<map>-*.png`. Someone who sees the picture without text should know which map it is.

## Monster and miniboss

A kind in the `enum` and in `KINDS` of `sim.gd` (always at the end, because tables use the number), its behaviour in `_enemies`, its body in `view.gd` `SHEET` and `KIND_TINT`. One colour of its own. A miniboss is a row in `CHIEFS`, and his moves are in `_chief_moves`.

## Boss, move, trial

- `BOSSES`: weak and strong element, HP as a factor, speed, `shy` (keeps away), `moves`, `trials`
- a new move: a case in `_boss_move` of `sim.gd`, animation in `_step_boss` of `view.gd`. Every blow is announced: a red mark for at least 0.8 seconds, and there is always a safe place
- a new trial in `trials.gd`: `hint` (what to do, in a few words), its start, its step, `refuge` for the bot, then drawing in `_draw_trial`. In `ROUNDS` if it goes in rounds. Red burns and candle light is safe, in every trial
- `BOSS_LOOK` in `view.gd`, and the map that holds him

`tests/maps.gd` plays every trial of every boss and takes its picture. A trial has to be possible for each hero, also with 1 HP, and while the main skill is switched off.

## Screen or setting

In `hud.gd`. Read `art.md` first. A screen is a function `show_x()` that starts with `_open(back)`. Use the helpers `_col`, `_row`, `_label`, `_button`, `_line`, `_tile`. In `tests/shots.gd` walk there with `press("text")`, call `await fits("name")`, check that each control does what it says, and take a picture with `_snap`. A setting is a variable in `main.gd` that is loaded in `_ready` and written in `save()`. If it is progress and not a setting, it goes into `PLACES`, and then the progress code holds it too.

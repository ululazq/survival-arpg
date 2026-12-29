# Anything drawn

`DESIGN.md` in the root is the direction, chosen by the owner. This file is how to work with it.

## Interface

The interface is 1280 by 720 units, landscape, on a phone held with two thumbs.

- At least 88 units for everything that can be tapped. `fits()` in the tests checks that, and that nothing leaves the screen or its button.
- **Think of the longest content**, not of the example you see: a mythic item with five lines and a power, the name of the longest boss, the last level of everything. Test exactly that.
- Text has a contrast of at least 4.5 to 1 on its ground, 3 to 1 from 24 units on. Colours come from `look.gd`.
- Candle colour marks what is chosen or ready, and one main button on a screen. Used everywhere it says nothing.
- Every control does something at once, or it is not there. An empty state says why it is empty and what fills it. A refusal says the reason ("Only 3 skills can have a button").
- The frame tells what a thing is: slab weapon, eight sides skill, round support, diamond passive, gravestone item, disc aura.
- No boxes in boxes, no pills, no glow in menus, no emoji, no arrows as decoration, no gradients without a purpose, no words like "epic" or "ultimate".
- Buttons say what happens: "Enter the crypt", not "Start".
- Everything works with keys too, and Back or Esc always leads one step back.
- Before a new screen, write one sentence: what does the player decide here? That thing is the largest.

## Effects

- An effect has a body: solid shapes in a few flat tones, one clear outline, short. Not a cloud of light.
- Each element keeps its colour everywhere. Ask `_hue(el, plain)`, so rites recolour a skill.
- **Red on the ground means "leave", always and only that.** Nothing of the hero may look like it or cover it.
- Everything has three settings (`looks` 0, 1, 2) and obeys "Less motion" (`_calm()`).
- Building blocks in `view.gd`: `burst`, `chip`, `mote`, `flare`, `stain`, `form`, `_boom`, `_blast`, `_ice`, `_tongue`, `_arc`, `_fork`, `_dome`, `_flat`, `_bill`. Combine them before you write a new one.
- Judge an effect in the middle of a crowd, not alone.

## Models

Nobody has Blender. Scripts in `tools/` run on GitHub with Blender as a Python module and write the models, `bake_models.gd` turns them into what the game loads.

- `make_figures.py`: heroes, dead, plain weapons. `make_gear.py`: what is worn, and weapons of unique items. `make_props.py`: things that stand on a map.
- A shape is a function that adds parts: `ball`, `box`, `lathe`, `path`, `slab`, `plate`, `cloth`, `spike`, `hoop`, moved with `move(part, turn(...), at(...))`, given with a colour and the bones that carry them. Read the nearest sibling and change it.
- **A new worn shape:** a function in `make_gear.py`, its name in `WORN` or `HELD`, then in `outfit.gd`. What takes the colour of the rarity goes through `trim(...)`. If it replaces a part of the body, see how `helmet` shapes cut the head. Bows lie along the arm: `LAID` in `models.gd`.
- Large shapes first. From the camera a hero is about as high as a thumb nail, so small details vanish and the outline is all that counts.
- Triangles are limited in each script (`finish(name, fine, limit)`). Keep the limits.
- Changing these files builds all models again, which makes the run a few minutes longer.

## Judging pictures

`ci.py` puts them into `shots/ci/<run>/`. `sheet.py <run> 32-* 33-*` makes sheets of six.

| Pictures | Show |
|---|---|
| `1-` to `15-` and named ones | menus and the course of a run (`tests/shots.gd`) |
| `32-*`, `33-*` | everything that can be worn (`tests/figures.gd`) |
| `map-<map>-1` to `-4`, `plan-*` | each map, and its plan from above (`tests/maps.gd`) |
| `boss-*`, `trial-*` | moves and trials |

For each picture you changed, answer in words: What do I see first, and should it be that? Can I read every text? Where is the hero, where is danger? Does anything float, flicker, stick through something or lie in front of the feet? Would I know which map or item it is without the text? Then compare with the picture of the last release.

If you cannot look at pictures, say so to the owner, and send them the sheets with precise questions. Never write that something looks good if you did not see it.

## Sound

`tools/make_sounds.mjs` (Node) makes the sounds from recorded CC0 hits and from synthesis, and the files are in `assets/sounds`. A new one also goes into `audio.gd` `NAMES`, with `VOLUME`, and `GAP` if it can come often. The owner wants action: heavy blows with weight, driving music in a run.

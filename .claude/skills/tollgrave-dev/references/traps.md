# Traps

Each of these has cost time once. Search here for a word of your error first.

## GDScript and Godot

- **`:=` cannot infer a type** from an untyped value (`sim.x`, an entry of a dictionary, the result of `call`). Write `var x: float = ...`. This is the most common failure of the step "Check scripts".
- **A changed copy.** `PackedArray` inside an array is a copy: change it, then put it back. `Dictionary` and `Array` are shared: use `duplicate(true)` when a table from `data.gd` is changed.
- **A lambda copies local numbers.** `var n := 0` changed inside a `func()` stays 0 outside. Use an array or dictionary, or a member.
- **A texture loaded inside `_draw` shows nothing**, because it is freed before it is drawn. Keep it in a variable, as `_icon` does.
- **Anchors and offsets.** After `add_child`, use `set_anchors_and_offsets_preset`. Only `set_anchors_preset` leaves the control with size zero or outside.
- **A list that does not scroll under a finger:** buttons in it need `mouse_filter = MOUSE_FILTER_PASS`.
- **`main.view` is null** in a test until the first frames have passed. Wait four frames, then set `main.view.wild.at_once = true`, or grass is missing in the pictures.
- **Colours look pale or too bright** in the compatibility renderer, or `instance` data does not arrive in a shader: copy the way an existing shader in `shaders/` does it.
- **Works with a window, fails headless:** `sim.gd` must not touch nodes, textures or the size of the screen. Bots run without models.
- **`match` without a case does nothing** and says nothing. If a new id seems to have no effect, look for the `match` that lacks it.
- **Tabs.** GDScript here uses tabs. Mixed indentation is a parse error.

## Rules of the fight

- **Supports have no effect on a delayed hit:** the strike, bolt or zone does not carry its `Link`, or `cur` was already cleared.
- **The hit has the element of the hit before it:** `power()` sets `el`, and it was not called right before.
- **The same seed gives another run:** something rolled `rng` for drawing, or went through a dictionary whose order depends on earlier events.
- **An endless chain:** an effect of a hit that calls `_hurt` sets off the same effect again. Use `plain := true` or a flag such as `chaining`.
- **Bots die much more after a harmless change:** look first whether an extra roll of `rng` moved all fights. Compare the whole table, not one hero on one map. 28 fights at level 11 swing by 15 points without any reason.
- **Two effects of one kind add up without limit.** Shares that reduce something need `minf`, see armour and hexes.

## Models and Blender

- **`import bpy` first**, before `bmesh` and `mathutils`, or they are not found.
- **`lathe` closes both ends** with discs. For an open ring use `hoop` or `link`.
- **Dark spots on worn things:** the mannequin casts shade. Leave out the part that the piece replaces (`ghost(without=...)`).
- **A model does not change on GitHub:** models are cached by a hash of their sources, listed in three places in `build.yml`. A new source file has to be added in all three.
- **A hero looks right from the front only.** Look at the pictures from the back and while running.

## GitHub

- **A run was cancelled:** a second one was started on the same branch. `ci.py` refuses to do that.
- **A pushed branch does nothing.** Only `main` starts by itself. Branches are started by `ci.py`.
- **`grep` finds errors that are none:** the log repeats the commands of the workflow, and they contain the words. `ci.py` leaves those lines out.
- **"resources still in use at exit"** at the end of a picture run is harmless. `SCRIPT ERROR`, `SHADER ERROR`, `Parse Error` and `CLICK FAIL` never are.
- **`shots/15-king.png` missing at the end of a build run** is Godot 4.8 headless crashing at exit (memory leak after hundreds of scenes), not a code regression: every `CLICK` check before it passed, and the `maps` job proves the king's trials separately. The `ls shots/15-king.png` line in `build.yml` is a warning, not a failure, for this reason. If real king logic broke, the `maps` job fails first.
- **The release exists but the link gives 404:** the APK is still being uploaded. Wait for the job `publish`.
- **Time limits.** Jobs end after 15 to 30 minutes. If one comes near, split it on more machines, do not test less. The same bots take 460 seconds on one machine and 715 on another, so a job that ends without its `SMOKE` line and without an error was stopped by the `timeout` in `build.yml`: count the lines of each hero.
- **A check that waits for a moment can miss it:** a strong hero broke the stake of a trial before the picture. Make the thing last until the check has seen it, then give it its real strength back.
- **Network errors** happen a few times a day. Reading may be repeated. Look whether a run started before you start it again.

## Windows and Git Bash

- Paths like `/tmp/x` inside a script do not reach Python. Give paths as arguments or relative.
- Open files in Python with `encoding="utf-8"` and write with `newline="\n"`.
- When editing by a script, make sure the old text occurs exactly once before you replace it. Files of the interface (`hud.gd`, `run_hud.gd`, `look.gd`, `slot_art.gd`, `chain_art.gd`, `tree_view.gd`) are edited by hand, not by scripts, because small differences there matter.

## Ways to fool yourself

- "It compiles" is not "it works". "The test passes" is not "it looks right".
- A picture that shows no error may not show your change. Make sure that the thing is in it, large enough to judge.
- A test that never failed may test nothing. Break the rule once in your mind: would the test notice?
- A rare failure is a real one that needs luck to appear. Make the test bring it about every time.
- A number in README that nobody counted is probably wrong. `content.py` counts.

extends Node3D
## Draws the sim in 3D. Everything here is visual: rules never read from this file.
## 32 sim units are one metre. Crowds, marks and sparks are batches (batch.gd), heroes and the boss are actors (actor.gd).

const Data = preload("res://scripts/data.gd")
const Models = preload("res://scripts/models.gd")
const Actor = preload("res://scripts/actor.gd")
const Batch = preload("res://scripts/batch.gd")
const Trials = preload("res://scripts/trials.gd")
const Wild = preload("res://scripts/wild.gd")
const Look = preload("res://scripts/look.gd")
const U := 32.0
const FIRE := Color(1.0, 0.5, 0.14)
const COLD := Color(0.5, 0.85, 1.0)
const SPARK := Color(0.62, 0.74, 1.0)
const BONEDUST := Color(0.85, 0.8, 0.7)
const STEEL := Color(0.8, 0.9, 1.0)
const DANGER := Color(1.0, 0.25, 0.16)
const ROT := Color(0.6, 1.0, 0.28)
const TINTS := {"fire": FIRE, "cold": COLD, "light": SPARK, "poison": ROT}
const TEAL := Color(0.35, 1.0, 0.78)
enum { DISC, RING, LIGHT, SPLINTER, CRACKS, BEAM, SMOKE, RUNE, FLAME, SLAB, WEDGE, BAND }
const MAX_MOTES := 360
## Solid shapes of an effect: a tongue of flame, a puff of fire or smoke, a crystal.
enum { TONGUE, PUFF, ICE }
const MAX_FORMS := 130
const GHOST := Color(0.62, 0.5, 1.0)
## The game's own models, used from medium graphics on: [model, size beside the one it replaces]. A map can swap some for others.
const FINE := {"gravestone": ["goth_stone_a", 1.0], "gravemarker_A": ["goth_stone_b", 0.95], "gravemarker_B": ["goth_cross", 0.85], "coffin": ["goth_tomb", 1.05], "grave_A": ["goth_obelisk", 1.0],
	"grave_B": ["goth_mourner", 1.0], "tree_dead_medium": ["goth_tree_b", 1.0], "tree_dead_large": ["goth_tree_a", 1.15], "fence": ["goth_fence", 1.0], "fence_broken": ["goth_fence_broken", 1.0], "crypt": ["goth_chapel", 0.95],
	"tree_dead_small": ["goth_tree_b", 0.78], "tree_dead_large_decorated": ["goth_tree_a", 1.2], "tree_pine_orange_large": ["goth_weep_a", 1.2], "tree_pine_orange_medium": ["goth_weep_a", 0.95], "tree_pine_yellow_large": ["goth_weep_b", 1.25], "tree_pine_yellow_medium": ["goth_weep_b", 1.0],
	"hall_wall": ["goth_wall", 1.0], "hall_wall_window_closed": ["goth_wall_blind", 1.0], "hall_wall_archedwindow_open": ["goth_wall_window", 1.0], "hall_wall_broken": ["goth_wall_broken", 1.0], "hall_wall_cracked": ["goth_wall_cracked", 1.0],
	"hall_wall_gated": ["goth_wall_gate", 1.0], "hall_wall_pillar": ["goth_wall_king", 1.0], "hall_barrier": ["goth_rail", 1.0], "hall_barrier_column": ["goth_rail_post", 1.0], "hall_rubble_large": ["goth_rubble", 1.0],
	"hall_pillar": ["goth_pillar", 1.0], "hall_pillar_decorated": ["goth_pillar_rich", 1.0], "pillar": ["goth_pier", 1.0], "hall_column": ["goth_stump", 1.0], "fence_pillar_broken": ["goth_stump", 0.75],
	"hall_barrel_large": ["goth_barrel", 1.0], "hall_barrel_small_stack": ["goth_barrels", 1.0], "hall_keg": ["goth_keg", 0.95], "hall_crates_stacked": ["goth_crates", 1.0], "hall_box_stacked": ["goth_crates", 1.5], "hall_bed_frame": ["goth_bed", 1.0],
	"hall_table_medium_broken": ["goth_table", 1.1], "bench": ["goth_pew", 1.0], "coffin_decorated": ["goth_coffin", 1.0], "shrine_candles": ["goth_candles", 1.0], "candle_triple": ["goth_candle", 1.0], "post_lantern": ["goth_lamp", 1.0],
	"lantern_standing": ["goth_lantern", 1.0], "skull": ["goth_skull", 1.0], "skull_candle": ["goth_skull_candle", 1.0], "post_skull": ["goth_skull_post", 1.0], "ribcage": ["goth_ribs", 1.1],
	"pumpkin_orange": ["goth_pumpkin", 1.0], "pumpkin_orange_jackolantern": ["goth_pumpkin_face", 1.0], "shrine": ["goth_shrine", 1.0], "plaque_candles": ["goth_altar", 1.0], "hall_chest_gold": ["goth_chest", 1.0]}

## Walk speed of the baked cycle for each kind, in cycles per second.
const PACE := [1.0, 1.7, 1.0, 0.85, 0.9, 1.0, 1.0, 1.5]
const SIZE := [0.82, 0.8, 0.86, 1.2, 0.92, 0.8, 0.86, 0.86]
## The living of the abbey are burnt and faded, so they never look like a hero.
const TINT := [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color(0.62, 0.6, 0.72), Color(0.6, 0.85, 0.6), Color(0.85, 0.42, 0.7), Color(1.05, 0.5, 0.4)]
## Baked sheet of each kind in sim.gd. The last four borrow a body and get a colour of their own.
const SHEET := [0, 1, 2, 3, 0, 4, 5, 6, 7, 0, 6, 5, 3]
const KIND_TINT := {9: Color(0.42, 0.9, 1.0), 10: Color(0.4, 0.75, 1.25), 11: Color(0.95, 0.72, 0.4), 12: Color(1.0, 0.72, 0.62)}
## Body of each boss: model, weapon, size, colour, colour while enraged.
const BOSS_LOOK := {
	"keeper": ["keeper", "axe", 2.1, Color(1.0, 0.92, 1.12), Color(1.5, 0.7, 0.6)],
	"abbot": ["abbot", "fire", 1.9, Color(1.1, 0.82, 0.62), Color(1.5, 0.7, 0.6)],
	"ringer": ["brute", "axe", 2.0, Color(0.42, 0.78, 0.95), Color(0.6, 0.75, 1.5)],
	"huntress": ["sniper", "bow", 1.8, Color(1.2, 1.2, 1.35), Color(1.6, 0.85, 0.85)],
	"plaguer": ["plague", "fire", 1.9, Color(0.62, 0.95, 0.4), Color(1.1, 1.2, 0.3)],
	"gaoler": ["penitent", "sword", 2.2, Color(0.62, 0.6, 0.66), Color(1.4, 0.6, 0.5)],
	"matron": ["abbot", "fire", 1.9, Color(1.2, 0.75, 1.0), Color(1.6, 0.6, 0.8)],
	"duelist": ["dancer", "sword", 1.8, Color(1.4, 0.42, 0.42), Color(1.9, 0.5, 0.3)],
	"colossus": ["keeper", "axe", 3.0, Color(1.15, 1.1, 0.95), Color(1.6, 0.8, 0.5)],
	"smith": ["reaver", "axe", 2.3, Color(1.1, 0.6, 0.4), Color(1.9, 0.7, 0.25)],
	"seer": ["sage", "fire", 1.9, Color(0.6, 0.7, 1.5), Color(1.1, 0.7, 1.8)],
	"king": ["king", "sword", 2.7, Color(1.35, 1.0, 0.5), Color(1.7, 0.6, 0.3)],
}
## Look of each map. "edge" stands on the border of the floor, "low" on the side of the camera, "" leaves a gap. "beyond" grows
## outside, "near" where tall things would hide the hero. "deep" is what lies there: 0 dark earth, 1 water, 2 abyss, 3 lava, 4 stars.
## The rest is for medium and high graphics. "tint" colours the props, "swap" uses other models here, "big" is [model, how often] and stands alone.
## "tile" is a paved floor: width, depth, shift of each row and how different the dark tiles are. "moss" grows on it, its alpha is how much.
## "pools" is how much of it is wet, "ember" glows in the cracks. "cover" is what grows: two colours, height, how many, and if it grows outside.
## "mist" has its thickness in alpha. "air" drifts by: colour, size, fall, 1 for leaves or 0 for sparks.
const STYLE := {
	"graveyard": {"big": ["goth_ruin", 0.09], "tone": Vector3(0.8, 0.86, 1.08), "dirt": 0.55, "deep": 0, "edge": ["fence", "fence", "fence", "fence_broken"], "low": ["fence", "fence_broken"],
		"beyond": ["tree_dead_large", "tree_pine_orange_large", "grave_A", "grave_B", "gravestone"], "near": ["gravestone", "gravemarker_A", "gravemarker_B"], "fill": 0.34,
		"small": ["bone_A", "path_A", "path_B", "bone_C"], "lamp": ["post_lantern", 0.8, 2.3],
		"moss": Color(0.62, 0.98, 0.5, 0.62), "pools": 1.0,
		"cover": [Color(0.32, 0.47, 0.36), Color(0.72, 0.64, 0.42), 1.0, 1.0, true], "mist": Color(0.075, 0.095, 0.17, 0.5), "air": []},
	"village": {"tone": Vector3(0.92, 0.96, 0.8), "dirt": 0.42, "deep": 0, "edge": ["fence", "fence_broken", "hall_barrier", ""], "low": ["hall_barrier", "fence_broken", ""],
		"beyond": ["tree_pine_yellow_large", "tree_dead_medium", "pumpkin_orange", "hall_crates_stacked", "hall_barrel_large"], "near": ["pumpkin_orange", "pumpkin_orange_jackolantern", "hall_keg"], "fill": 0.3,
		"small": ["path_A", "path_B", "path_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(1.0, 0.96, 0.84), "big": ["goth_house", 0.2], "moss": Color(0.8, 0.9, 0.38, 0.6), "pools": 0.8,
		"cover": [Color(0.5, 0.48, 0.26), Color(0.78, 0.66, 0.36), 0.95, 0.9, true], "mist": Color(0.1, 0.115, 0.06, 0.45), "air": [Color(0.55, 0.62, 0.3, 0.5), 0.05, 0.12, 0]},
	"abbey": {"tone": Vector3(1.0, 0.88, 0.86), "dirt": 0.68, "deep": 0, "edge": ["hall_wall", "hall_wall", "hall_wall_archedwindow_open", "hall_wall_window_closed", "hall_wall_broken"], "low": ["hall_barrier"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "candle_triple"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(1.02, 0.93, 0.92), "tile": Vector4(1.9, 1.25, 0.5, 0.0), "moss": Color(0.95, 0.85, 0.8, 0.3), "pools": 0.0,
		"cover": [], "mist": Color(0.12, 0.09, 0.1, 0.35), "air": [Color(0.8, 0.72, 0.66, 0.5), 0.045, 0.3, 0]},
	"gaol": {"tone": Vector3(0.74, 0.8, 0.86), "dirt": 0.6, "deep": 0, "edge": ["hall_wall_gated", "hall_wall", "hall_wall_cracked", "hall_wall_gated"], "low": ["hall_barrier", "hall_barrier_column"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "bone_C", "bone_C"], "lamp": ["candle_triple", 1.3, 0.9],
		"tint": Color(0.82, 0.88, 0.94), "swap": {"candle_triple": ["goth_brazier", 0.85], "hall_box_stacked": ["goth_cage", 1.25]}, "tile": Vector4(1.25, 1.25, 0.0, 0.0), "moss": Color(0.55, 0.8, 0.6, 0.5), "pools": 1.0,
		"cover": [], "mist": Color(0.06, 0.085, 0.1, 0.35), "air": []},
	"crypt": {"tone": Vector3(0.62, 0.92, 0.98), "dirt": 0.72, "deep": 1, "edge": ["", "", "", "hall_barrier"], "low": ["", "", "hall_barrier"],
		"beyond": ["pillar", "grave_B", "coffin"], "near": ["coffin"], "fill": 0.05, "small": ["bone_A", "bone_C"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.72, 0.98, 1.0), "tile": Vector4(1.6, 1.1, 0.5, 0.0), "moss": Color(0.4, 0.95, 0.7, 0.75), "pools": 1.5,
		"cover": [Color(0.2, 0.42, 0.36), Color(0.42, 0.56, 0.4), 1.5, 0.35, true], "mist": Color(0.045, 0.13, 0.14, 0.6), "air": [Color(0.4, 1.0, 0.85, 0.5), 0.045, -0.12, 0]},
	"wood": {"tone": Vector3(0.86, 0.9, 0.76), "dirt": 0.36, "deep": 0, "edge": [""], "low": [""],
		"beyond": ["tree_dead_large", "tree_dead_large_decorated", "tree_dead_medium", "tree_dead_large"], "near": ["tree_dead_small", "gravemarker_B"], "fill": 0.62,
		"small": ["bone_A", "path_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(0.9, 0.92, 0.84), "big": ["goth_gallows", 0.05], "moss": Color(0.5, 0.9, 0.36, 0.95), "pools": 0.6,
		"cover": [Color(0.2, 0.34, 0.2), Color(0.42, 0.46, 0.24), 1.35, 1.1, true], "mist": Color(0.08, 0.11, 0.1, 0.75), "air": [Color(0.42, 0.33, 0.2, 0.9), 0.11, 0.55, 1]},
	"orchard": {"tone": Vector3(1.0, 0.86, 0.68), "dirt": 0.34, "deep": 0, "edge": ["fence_broken", "", ""], "low": ["", "", "fence_broken"],
		"beyond": ["tree_pine_orange_large", "tree_pine_yellow_large", "tree_pine_yellow_medium"], "near": ["pumpkin_orange", "tree_dead_small"], "fill": 0.55,
		"small": ["path_A", "path_B", "bone_A"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(1.05, 0.95, 0.84), "moss": Color(1.25, 0.72, 0.3, 0.85), "pools": 0.7,
		"cover": [Color(0.66, 0.42, 0.18), Color(0.8, 0.62, 0.28), 0.8, 1.1, true], "mist": Color(0.13, 0.095, 0.075, 0.45), "air": [Color(0.85, 0.42, 0.14, 0.95), 0.13, 0.7, 1]},
	"causeway": {"tone": Vector3(0.86, 0.86, 0.94), "dirt": 0.82, "deep": 2, "edge": ["hall_barrier", "hall_barrier_column", "hall_barrier", ""], "low": ["hall_barrier", "hall_barrier_column", ""],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "path_B"], "lamp": ["lantern_standing", 1.1, 0.7],
		"tint": Color(0.92, 0.92, 1.0), "tile": Vector4(2.1, 1.0, 0.5, 0.0), "moss": Color(0.6, 0.75, 0.6, 0.35), "pools": 0.8,
		"cover": [], "mist": Color(0.1, 0.11, 0.15, 0.85), "air": [Color(0.8, 0.85, 1.0, 0.45), 0.04, 0.5, 0]},
	"ossuary": {"tone": Vector3(1.08, 0.98, 0.84), "dirt": 0.4, "deep": 0, "edge": ["hall_rubble_large"], "low": ["hall_rubble_large"], "size": 0.42, "out": 0.5,
		"beyond": ["ribcage", "bone_C"], "near": ["ribcage", "bone_B"], "fill": 0.2, "small": ["bone_A", "bone_B", "bone_C", "bone_C"], "lamp": ["skull_candle", 1.0, 1.1],
		"tint": Color(1.12, 1.0, 0.86), "swap": {"skull": ["goth_skulls", 1.0]}, "big": ["goth_ribs_big", 0.14], "moss": Color(1.1, 1.0, 0.78, 0.6), "pools": 0.0,
		"cover": [], "mist": Color(0.13, 0.11, 0.075, 0.4), "air": [Color(0.8, 0.7, 0.5, 0.45), 0.045, 0.15, 0]},
	"forge": {"tone": Vector3(0.84, 0.72, 0.7), "dirt": 0.7, "deep": 3, "edge": ["hall_barrier_column", "", "", "hall_barrier"], "low": ["", "", "hall_barrier"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "bone_C"], "lamp": ["candle_triple", 1.3, 0.9],
		"tint": Color(0.86, 0.66, 0.62), "swap": {"candle_triple": ["goth_brazier", 0.85], "hall_barrel_small_stack": ["goth_anvil", 1.15]}, "tile": Vector4(2.2, 2.2, 0.5, 0.0), "moss": Color(0.5, 0.4, 0.4, 0.5), "pools": 0.0, "ember": Vector3(0.95, 0.24, 0.03),
		"cover": [], "mist": Color(0.13, 0.045, 0.02, 0.4), "air": [Color(1.0, 0.42, 0.1, 0.9), 0.05, -0.9, 0]},
	"observatory": {"tone": Vector3(0.82, 0.82, 1.14), "dirt": 0.86, "deep": 4, "edge": ["hall_wall_broken", "hall_wall_archedwindow_open", "", "", ""], "low": ["", "", "hall_barrier"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["candle_triple", "path_A"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.86, 0.86, 1.14), "swap": {"shrine": ["goth_sphere", 1.0]}, "tile": Vector4(1.6, 1.6, 0.0, 0.42), "moss": Color(0.7, 0.7, 1.2, 0.3), "pools": 0.7,
		"cover": [], "mist": Color(0.07, 0.06, 0.17, 0.45), "air": [Color(0.7, 0.78, 1.0, 0.8), 0.04, -0.1, 0]},
	"pit": {"tone": Vector3(1.06, 0.92, 0.8), "dirt": 0.45, "deep": 0, "edge": ["hall_rubble_large"], "low": ["hall_rubble_large"], "size": 0.42, "out": 0.5,
		"beyond": ["ribcage", "post_skull"], "near": ["ribcage"], "fill": 0.3, "small": ["bone_A", "bone_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(1.08, 0.96, 0.84), "big": ["goth_ribs_big", 0.16], "moss": Color(1.0, 0.85, 0.62, 0.5), "pools": 0.0,
		"cover": [Color(0.46, 0.36, 0.24), Color(0.66, 0.54, 0.36), 0.7, 0.4, true], "mist": Color(0.13, 0.095, 0.065, 0.4), "air": [Color(0.8, 0.65, 0.45, 0.45), 0.045, 0.2, 0]},
	"night": {"tone": Vector3(0.7, 0.74, 1.1), "dirt": 0.8, "deep": 4, "edge": ["hall_barrier_column", "hall_barrier", ""], "low": ["hall_barrier_column", ""],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.8, 0.84, 1.14), "tile": Vector4(1.9, 1.9, 0.5, 0.2), "moss": Color(0.6, 0.65, 1.1, 0.35), "pools": 1.1,
		"cover": [], "mist": Color(0.05, 0.06, 0.16, 0.6), "air": [Color(0.75, 0.82, 1.0, 0.7), 0.04, 0.25, 0]},
	"throne": {"tone": Vector3(0.86, 0.76, 0.98), "dirt": 0.85, "deep": 0, "edge": ["hall_wall_pillar", "hall_wall_archedwindow_open", "hall_wall_archedwindow_open"], "low": ["hall_barrier_column"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.94, 0.84, 1.0), "tile": Vector4(1.7, 1.7, 0.0, 0.5), "moss": Color(0.9, 0.7, 0.9, 0.25), "pools": 0.8,
		"cover": [], "mist": Color(0.1, 0.06, 0.12, 0.4), "air": [Color(1.0, 0.78, 0.4, 0.6), 0.04, -0.15, 0]},
	"bastion": {"tone": Vector3(0.9, 0.7, 0.66), "dirt": 0.72, "deep": 3, "edge": ["hall_wall_gated", "hall_barrier_column", "", "hall_wall_cracked"], "low": ["hall_barrier", ""],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "bone_C"], "lamp": ["candle_triple", 1.3, 0.9],
		"tint": Color(0.92, 0.68, 0.6), "swap": {"candle_triple": ["goth_brazier", 0.85], "hall_box_stacked": ["goth_cage", 1.25]}, "tile": Vector4(1.5, 1.5, 0.0, 0.2), "moss": Color(0.6, 0.35, 0.3, 0.4), "pools": 0.0, "ember": Vector3(1.0, 0.32, 0.04),
		"cover": [], "mist": Color(0.16, 0.055, 0.03, 0.45), "air": [Color(1.0, 0.5, 0.14, 0.9), 0.05, -0.8, 0]},
	"belfry": {"tone": Vector3(0.6, 0.84, 1.04), "dirt": 0.76, "deep": 1, "edge": ["", "hall_barrier", "", "hall_barrier_column"], "low": ["", "hall_barrier"],
		"beyond": ["pillar", "coffin"], "near": ["coffin"], "fill": 0.06, "small": ["bone_A", "bone_C"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.66, 0.9, 1.08), "tile": Vector4(1.8, 1.2, 0.5, 0.15), "moss": Color(0.35, 0.85, 0.75, 0.7), "pools": 1.4,
		"cover": [Color(0.18, 0.4, 0.42), Color(0.38, 0.54, 0.5), 1.4, 0.3, true], "mist": Color(0.04, 0.11, 0.17, 0.65), "air": [Color(0.45, 0.85, 1.0, 0.55), 0.045, 0.18, 0]},
	"moor": {"tone": Vector3(0.76, 0.9, 0.66), "dirt": 0.4, "deep": 1, "edge": [""], "low": [""],
		"beyond": ["tree_dead_medium", "tree_dead_large", "pumpkin_orange"], "near": ["tree_dead_small", "pumpkin_orange"], "fill": 0.2,
		"small": ["path_A", "path_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(0.84, 0.94, 0.72), "moss": Color(0.55, 0.95, 0.3, 0.9), "pools": 1.3,
		"cover": [Color(0.3, 0.44, 0.2), Color(0.55, 0.58, 0.28), 1.25, 1.0, true], "mist": Color(0.075, 0.125, 0.06, 0.78), "air": [Color(0.6, 0.9, 0.32, 0.6), 0.055, -0.1, 0]},
	"spire": {"tone": Vector3(0.74, 0.78, 1.18), "dirt": 0.88, "deep": 4, "edge": ["hall_barrier_column", "", "", "hall_wall_archedwindow_open"], "low": ["", "hall_barrier_column"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["candle_triple", "bone_A"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.8, 0.82, 1.18), "swap": {"shrine": ["goth_sphere", 1.0]}, "tile": Vector4(1.4, 1.4, 0.5, 0.46), "moss": Color(0.65, 0.65, 1.2, 0.28), "pools": 0.8,
		"cover": [], "mist": Color(0.055, 0.06, 0.19, 0.55), "air": [Color(0.78, 0.8, 1.0, 0.85), 0.045, -0.22, 0]},
	"catacombs": {"tone": Vector3(0.96, 0.94, 0.88), "dirt": 0.58, "deep": 2, "edge": ["hall_wall", "hall_rubble_large", "hall_wall_cracked"], "low": ["hall_barrier", "hall_rubble_large"],
		"beyond": ["ribcage", "coffin"], "near": ["ribcage", "skull"], "fill": 0.12, "small": ["bone_A", "bone_B", "bone_C"], "lamp": ["skull_candle", 1.0, 1.1],
		"tint": Color(1.04, 1.0, 0.94), "swap": {"skull": ["goth_skulls", 1.0]}, "big": ["goth_ribs_big", 0.14], "tile": Vector4(1.8, 1.2, 0.5, 0.12), "moss": Color(0.9, 0.88, 0.78, 0.42), "pools": 0.0,
		"cover": [], "mist": Color(0.1, 0.1, 0.13, 0.58), "air": [Color(0.85, 0.82, 0.74, 0.5), 0.04, 0.14, 0]},
	"sanctum": {"tone": Vector3(0.92, 0.7, 0.84), "dirt": 0.84, "deep": 4, "edge": ["hall_wall_pillar", "hall_wall_archedwindow_open", "hall_barrier_column"], "low": ["hall_barrier_column"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "candle_triple"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(1.0, 0.76, 0.9), "tile": Vector4(1.8, 1.8, 0.0, 0.42), "moss": Color(1.0, 0.65, 0.72, 0.25), "pools": 0.9,
		"cover": [], "mist": Color(0.14, 0.055, 0.11, 0.45), "air": [Color(1.0, 0.58, 0.3, 0.75), 0.045, -0.35, 0]},
	"fen": {"tone": Vector3(0.74, 0.92, 1.06), "dirt": 0.4, "deep": 1, "edge": [""], "low": [""],
		"beyond": ["tree_dead_medium", "tree_dead_large", "pumpkin_orange"], "near": ["tree_dead_small", "pumpkin_orange"], "fill": 0.2,
		"small": ["path_A", "path_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(0.8, 0.94, 1.08), "moss": Color(0.5, 0.85, 0.95, 0.7), "pools": 1.3,
		"cover": [Color(0.24, 0.4, 0.46), Color(0.4, 0.5, 0.58), 1.25, 1.0, true], "mist": Color(0.06, 0.1, 0.16, 0.78), "air": [Color(0.6, 0.85, 1.0, 0.6), 0.055, -0.1, 0]},
	"barrow": {"tone": Vector3(0.94, 0.96, 0.86), "dirt": 0.42, "deep": 0, "edge": ["fence", "fence_broken", "hall_barrier", ""], "low": ["hall_barrier", "fence_broken", ""],
		"beyond": ["tree_pine_yellow_large", "tree_dead_medium", "pumpkin_orange", "hall_crates_stacked", "hall_barrel_large"], "near": ["pumpkin_orange", "pumpkin_orange_jackolantern", "hall_keg"], "fill": 0.3,
		"small": ["path_A", "path_B", "path_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(1.0, 0.98, 0.9), "big": ["goth_house", 0.2], "moss": Color(0.7, 0.92, 0.42, 0.6), "pools": 0.8,
		"cover": [Color(0.44, 0.5, 0.28), Color(0.74, 0.7, 0.4), 0.95, 0.9, true], "mist": Color(0.12, 0.12, 0.1, 0.4), "air": [Color(0.66, 0.7, 0.5, 0.45), 0.05, 0.12, 0]},
	"thicket": {"tone": Vector3(0.7, 0.78, 0.66), "dirt": 0.36, "deep": 0, "edge": [""], "low": [""],
		"beyond": ["tree_dead_large", "tree_dead_large_decorated", "tree_dead_medium", "tree_dead_large"], "near": ["tree_dead_small", "gravemarker_B"], "fill": 0.62,
		"small": ["bone_A", "path_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(0.78, 0.84, 0.74), "big": ["goth_gallows", 0.05], "moss": Color(0.42, 0.7, 0.3, 0.9), "pools": 0.6,
		"cover": [Color(0.16, 0.28, 0.16), Color(0.34, 0.38, 0.2), 1.35, 1.1, true], "mist": Color(0.06, 0.09, 0.08, 0.8), "air": [Color(0.32, 0.26, 0.16, 0.9), 0.11, 0.55, 1]},
	"cinder": {"tone": Vector3(0.82, 0.62, 0.58), "dirt": 0.72, "deep": 3, "edge": ["hall_wall_gated", "hall_barrier_column", "", "hall_wall_cracked"], "low": ["hall_barrier", ""],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "bone_C"], "lamp": ["candle_triple", 1.3, 0.9],
		"tint": Color(0.86, 0.6, 0.54), "swap": {"candle_triple": ["goth_brazier", 0.85], "hall_box_stacked": ["goth_cage", 1.25]}, "tile": Vector4(1.5, 1.5, 0.0, 0.2), "moss": Color(0.5, 0.28, 0.24, 0.4), "pools": 0.0, "ember": Vector3(1.0, 0.32, 0.04),
		"cover": [], "mist": Color(0.18, 0.05, 0.03, 0.5), "air": [Color(1.0, 0.42, 0.08, 0.9), 0.05, -0.8, 0]},
	"maw": {"tone": Vector3(0.74, 0.72, 0.66), "dirt": 0.4, "deep": 0, "edge": ["hall_rubble_large"], "low": ["hall_rubble_large"], "size": 0.42, "out": 0.5,
		"beyond": ["ribcage", "bone_C"], "near": ["ribcage", "bone_B"], "fill": 0.2, "small": ["bone_A", "bone_B", "bone_C", "bone_C"], "lamp": ["skull_candle", 1.0, 1.1],
		"tint": Color(0.8, 0.78, 0.72), "swap": {"skull": ["goth_skulls", 1.0]}, "big": ["goth_ribs_big", 0.14], "moss": Color(0.7, 0.68, 0.6, 0.5), "pools": 0.0,
		"cover": [], "mist": Color(0.07, 0.065, 0.05, 0.55), "air": [Color(0.5, 0.46, 0.38, 0.45), 0.045, 0.15, 0]},
	"eclipse": {"tone": Vector3(0.6, 0.58, 1.12), "dirt": 0.88, "deep": 4, "edge": ["hall_barrier_column", "", "", "hall_wall_archedwindow_open"], "low": ["", "hall_barrier_column"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["candle_triple", "bone_A"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.66, 0.62, 1.14), "swap": {"shrine": ["goth_sphere", 1.0]}, "tile": Vector4(1.4, 1.4, 0.5, 0.46), "moss": Color(0.5, 0.48, 1.1, 0.25), "pools": 0.8,
		"cover": [], "mist": Color(0.04, 0.04, 0.18, 0.7), "air": [Color(0.6, 0.56, 1.0, 0.85), 0.045, -0.25, 0]},
	"chapel": {"tone": Vector3(0.86, 0.94, 0.96), "dirt": 0.5, "deep": 0, "edge": ["fence", "fence_broken", "hall_barrier", ""], "low": ["hall_barrier", "fence_broken", ""],
		"beyond": ["tree_pine_yellow_large", "tree_dead_medium", "pumpkin_orange", "hall_crates_stacked", "hall_barrel_large"], "near": ["pumpkin_orange", "pumpkin_orange_jackolantern", "hall_keg"], "fill": 0.3,
		"small": ["path_A", "path_B", "path_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(0.92, 0.98, 1.0), "big": ["goth_house", 0.2], "moss": Color(0.6, 0.85, 0.7, 0.6), "pools": 1.0,
		"cover": [Color(0.4, 0.5, 0.46), Color(0.7, 0.78, 0.6), 0.95, 0.9, true], "mist": Color(0.1, 0.14, 0.16, 0.45), "air": [Color(0.6, 0.74, 0.7, 0.45), 0.05, 0.1, 0]},
	"crown": {"tone": Vector3(0.66, 0.74, 0.6), "dirt": 0.36, "deep": 0, "edge": [""], "low": [""],
		"beyond": ["tree_dead_large", "tree_dead_large_decorated", "tree_dead_medium", "tree_dead_large"], "near": ["tree_dead_small", "gravemarker_B"], "fill": 0.62,
		"small": ["bone_A", "path_C", "bone_B"], "lamp": ["post_lantern", 0.8, 2.3],
		"tint": Color(0.72, 0.8, 0.66), "big": ["goth_gallows", 0.05], "moss": Color(0.36, 0.66, 0.28, 0.9), "pools": 0.6,
		"cover": [Color(0.14, 0.26, 0.14), Color(0.3, 0.34, 0.18), 1.35, 1.1, true], "mist": Color(0.05, 0.08, 0.07, 0.8), "air": [Color(0.28, 0.24, 0.14, 0.9), 0.11, 0.55, 1]},
	"deep": {"tone": Vector3(0.82, 0.58, 0.52), "dirt": 0.78, "deep": 3, "edge": ["hall_wall_gated", "hall_barrier_column", "", "hall_wall_cracked"], "low": ["hall_barrier", ""],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "bone_C"], "lamp": ["candle_triple", 1.3, 0.9],
		"tint": Color(0.86, 0.54, 0.48), "swap": {"candle_triple": ["goth_brazier", 0.85], "hall_box_stacked": ["goth_cage", 1.25]}, "tile": Vector4(1.5, 1.5, 0.0, 0.2), "moss": Color(0.46, 0.24, 0.2, 0.4), "pools": 0.0, "ember": Vector3(1.0, 0.3, 0.03),
		"cover": [], "mist": Color(0.2, 0.04, 0.02, 0.5), "air": [Color(1.0, 0.4, 0.06, 0.9), 0.05, -0.85, 0]},
	"marrow": {"tone": Vector3(0.7, 0.68, 0.62), "dirt": 0.4, "deep": 0, "edge": ["hall_rubble_large"], "low": ["hall_rubble_large"], "size": 0.42, "out": 0.5,
		"beyond": ["ribcage", "bone_C"], "near": ["ribcage", "bone_B"], "fill": 0.2, "small": ["bone_A", "bone_B", "bone_C", "bone_C"], "lamp": ["skull_candle", 1.0, 1.1],
		"tint": Color(0.76, 0.74, 0.68), "swap": {"skull": ["goth_skulls", 1.0]}, "big": ["goth_ribs_big", 0.14], "moss": Color(0.66, 0.64, 0.56, 0.5), "pools": 0.0,
		"cover": [], "mist": Color(0.06, 0.055, 0.04, 0.55), "air": [Color(0.46, 0.42, 0.34, 0.45), 0.045, 0.15, 0]},
	"terrace": {"tone": Vector3(0.56, 0.54, 1.08), "dirt": 0.88, "deep": 4, "edge": ["hall_barrier_column", "", "", "hall_wall_archedwindow_open"], "low": ["", "hall_barrier_column"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["candle_triple", "bone_A"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.62, 0.58, 1.1), "swap": {"shrine": ["goth_sphere", 1.0]}, "tile": Vector4(1.4, 1.4, 0.5, 0.46), "moss": Color(0.46, 0.44, 1.06, 0.25), "pools": 0.8,
		"cover": [], "mist": Color(0.03, 0.03, 0.17, 0.7), "air": [Color(0.56, 0.52, 0.96, 0.85), 0.045, -0.25, 0]},
	"gauntlet": {"tone": Vector3(0.9, 0.68, 0.82), "dirt": 0.84, "deep": 4, "edge": ["hall_wall_pillar", "hall_wall_archedwindow_open", "hall_barrier_column"], "low": ["hall_barrier_column"],
		"beyond": [], "near": [], "fill": 0.0, "small": ["bone_A", "candle_triple"], "lamp": ["shrine_candles", 0.8, 1.2],
		"tint": Color(0.98, 0.72, 0.88), "tile": Vector4(1.8, 1.8, 0.0, 0.42), "moss": Color(0.96, 0.62, 0.7, 0.25), "pools": 0.9,
		"cover": [], "mist": Color(0.13, 0.05, 0.1, 0.45), "air": [Color(0.98, 0.56, 0.28, 0.75), 0.045, -0.35, 0]},
}
const CHUNK := 12.0 # metres
const ELITE := Color(0.8, 0.45, 1.0)
const HOLY := Color(1.0, 0.86, 0.5)

var main
var sim
var calm_now := false
var cam := Camera3D.new()
var arena := Node3D.new() # what only shows during a run
var hero_node: Actor
var hero_key := ""
var boss_node: Actor
var boss_nodes := {} # boss id -> Actor, made before the run so nothing loads in the middle of it
var boss_id := ""
var boss_anim := ""
var boss_gone := 0.0 # seconds since a boss fell while others are still to come
var ground: MeshInstance3D
var lamps_for: Array = [] # materials that need the lamps
var crowd: Array = []
var marks_below: Batch
var glows: Batch
var arcs: Batch
var solids: Batch
var stones: Batch
var domes: Batch
var blades: Batch
var axes: Batch
var props := {} # chunk -> [[kind, place, basis]]
var prop_batches := {}
var see_through: Array = [] # materials that open where they would hide the hero
var lanterns: Array = []
var shade: Texture2D
var wild := Wild.new() # grass and mist
var fine := false      # the setting allows the new look
var dress: Dictionary = STYLE.graveyard # of the map that is shown
var looks := 2         # copy of the setting, see main.gd
var tongues: Batch
var puffs: Batch
var crystals: Batch
var cuts: Batch
var forms: Array = []  # solid shapes of effects
var jag := RandomNumberGenerator.new() # for shapes that must stay the same over some frames

var motes: Array = []  # sparks and smoke
var bits: Array = []   # flying splinters of bone, stone and ice
var stains: Array = [] # cracks and scorch marks that fade slowly
var flares: Array = [] # short lamps
var minion_yaw := {}
var clock := 0.0
var end_age := 0.0
var shake := 0.0
var step_dust := 0.0
var focus := Vector3.ZERO
var zoom := 1.0
var last_age := 9.0
var last_basic := 9.0
var last_casts := 0
var last_dash := 0.0
var blows := 0
var right := Vector3.RIGHT
var up := Vector3.UP
var toward := Vector3.BACK

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.105, 0.11, 0.14))
	cam.fov = 34.0
	cam.near = 0.5
	cam.far = 140.0
	add_child(cam)
	cam.current = true
	shade = _shade()
	var stone := load(Models.DIR + "floor_tile_large.res")
	var noise := load(Models.DIR + "noise.res")
	var plane := PlaneMesh.new()
	plane.size = Vector2(104, 84)
	plane.subdivide_width = 72
	plane.subdivide_depth = 58
	ground = MeshInstance3D.new()
	ground.mesh = plane
	ground.custom_aabb = AABB(Vector3(-99, -9, -99), Vector3(198, 18, 198))
	ground.material_override = _shader("ground", true)
	ground.material_override.set_shader_parameter("stone", stone)
	ground.material_override.set_shader_parameter("earth", load(Models.DIR + "floor_dirt_large.res"))
	ground.material_override.set_shader_parameter("noise", noise)
	ground.material_override.render_priority = -10
	add_child(ground)
	add_child(arena)
	for i in Models.MONSTERS.size():
		var paint := _shader("monster", true)
		var dark := _shader("monster_shadow")
		for m in [paint, dark]:
			m.set_shader_parameter("frames", load(Models.DIR + "monster_%d_frames.res" % i))
		crowd.append(Batch.new(self, load(Models.DIR + "monster_%d.res" % i), paint, 330))
		crowd[i].add_twin(self, load(Models.DIR + "monster_%d_shadow.res" % i), dark, -2)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var glow := _shader("glow")
	glow.set_shader_parameter("noise", noise)
	marks_below = Batch.new(self, quad, glow, 700, -5)
	glows = Batch.new(self, quad, glow.duplicate(), 1100, 5)
	var arc := _shader("arc")
	arc.set_shader_parameter("noise", noise)
	arcs = Batch.new(self, _ring_mesh(), arc, 160, 6)
	var ball := SphereMesh.new()
	ball.radial_segments = 24
	ball.rings = 12
	ball.radius = 1.0
	ball.height = 2.0
	domes = Batch.new(self, ball, _shader("dome"), 24, 4)
	solids = Batch.new(self, _crystal_mesh(), _shader("solid", true), 900)
	var rock := SphereMesh.new()
	rock.radial_segments = 9
	rock.rings = 5
	rock.radius = 1.0
	rock.height = 2.0
	stones = Batch.new(self, rock, _shader("solid", true), 80)
	blades = Batch.new(self, Actor.Outfit.weapon("sword"), _shader("solid", true), 90)
	axes = Batch.new(self, Actor.Outfit.weapon("hatchet"), _shader("solid", true), 60)
	var blaze := _shader("blaze")
	blaze.set_shader_parameter("noise", noise)
	tongues = Batch.new(self, _tongue_mesh(), blaze, 150)
	var lump := SphereMesh.new()
	lump.radial_segments = 14
	lump.rings = 8
	lump.radius = 1.0
	lump.height = 2.0
	puffs = Batch.new(self, lump, blaze.duplicate(), 150)
	var ice := _shader("ice", true)
	ice.set_shader_parameter("noise", noise)
	crystals = Batch.new(self, _shard_mesh(), ice, 260)
	var cut := _shader("cut")
	cut.set_shader_parameter("noise", noise)
	cuts = Batch.new(self, _ring_mesh(), cut, 160, 6)
	add_child(wild)
	var fog := _shader("mist", true)
	fog.set_shader_parameter("noise", noise)
	wild.setup(_shader("grass", true), fog, _shader("air"))
	for id in Models.PROPS + Models.GOTHIC:
		var paint := _shader("solid", true)
		see_through.append(paint)
		prop_batches[id] = Batch.new(self, load(Models.DIR + "prop_%s.res" % id), paint, 200)
	get_viewport().size_changed.connect(_sharpness)
	if main:
		looks = main.looks
	_sharpness()

## 3D is drawn at 720, 900 or 1080 lines at most. On dense phone screens the difference is hard to see and the chip stays cool.
func _sharpness() -> void:
	var lines := float(DisplayServer.window_get_size().y)
	get_viewport().scaling_3d_scale = clampf([720.0, 900.0, 1080.0][looks] / maxf(lines, 1.0), 0.5, 1.0)

## Takes over the "Graphics" setting. Only called between runs.
func apply_looks() -> void:
	looks = main.looks
	_sharpness()
	props.clear()
	if sim == null and hero_node:
		show_title(main.hero, main.weapon_of(main.hero))

func _shader(id: String, lit := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % id)
	if lit:
		lamps_for.append(m)
	return m

func _shade() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var l := (Vector2(x - 63.5, y - 63.5) / 64.0).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf((l - 0.55) * 0.8, 0.0, 0.6)))
	return ImageTexture.create_from_image(img)

## A flat ring of radius 1 with the angle in UV.x and inner to outer edge in UV.y.
func _ring_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 65:
		var d := Vector2.from_angle(TAU * i / 64.0)
		for k in 2:
			var r := 0.3 if k == 0 else 1.0
			v.append(Vector3(d.x * r, 0, d.y * r))
			uv.append(Vector2(i / 64.0, k))
		if i < 64:
			for k in [0, 1, 2, 2, 1, 3]:
				idx.append(i * 2 + k)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## A flame from 0 to 1 in height, round below and pointed above.
func _tongue_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var side := [[0.0, 0.12], [0.1, 0.34], [0.28, 0.42], [0.5, 0.33], [0.75, 0.16], [1.0, 0.0]]
	for y in side.size():
		for i in 10:
			var d := Vector2.from_angle(TAU * i / 9.0)
			v.append(Vector3(d.x * side[y][1], side[y][0], d.y * side[y][1]))
			n.append(Vector3(d.x, 0.7 * side[y][0] - 0.35, d.y).normalized())
			uv.append(Vector2(i / 9.0, side[y][0]))
			if y > 0 and i < 9:
				var at := y * 10 + i
				for k in [at - 10, at, at - 9, at - 9, at, at + 1]:
					idx.append(k)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## A six-sided crystal from 0 to 1 in height with flat faces.
func _shard_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var rows := [[0.0, 0.3], [0.55, 0.42], [1.0, 0.0]]
	for y in 2:
		for i in 6:
			var p := []
			for k in [[y, i], [y + 1, i], [y, i + 1], [y, i + 1], [y + 1, i], [y + 1, i + 1]]:
				var turn: float = TAU * k[1] / 6.0
				p.append(Vector3(cos(turn) * rows[k[0]][1], rows[k[0]][0], sin(turn) * rows[k[0]][1]))
			var mid := TAU * (i + 0.5) / 6.0
			var flat: Vector3 = Vector3(cos(mid), -0.2 if y == 0 else 0.8, sin(mid)).normalized()
			for k in (6 if y == 0 else 3):
				v.append(p[k])
				n.append(flat)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Eight flat faces between -1 and 1.
func _crystal_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				v.append_array(PackedVector3Array([Vector3(x, 0, 0), Vector3(0, y, 0), Vector3(0, 0, z)]))
				for i in 3:
					n.append(Vector3(x, y, z).normalized())
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

# --- places ------------------------------------------------------------------

static func at(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x / U, h, p.y / U)

func _calm() -> bool:
	return calm_now or (main != null and main.calm)

## Puts one thing where only the chunks around the camera are looked through when drawing.
func _put(id: String, p: Vector3, yaw: float, size: Vector3) -> void:
	if fine and (dress.get("swap", {}).has(id) or FINE.has(id)):
		var better: Array = dress.get("swap", {}).get(id, FINE.get(id))
		size *= better[1]
		id = better[0]
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not props.has(key):
		props[key] = []
	props[key].append([id, p, Basis(Vector3.UP, yaw).scaled_local(size)])

## Dresses the ground plan of this run: border, what lies beyond it, obstacles, lights.
func _lay_out() -> void:
	props.clear()
	lanterns.clear()
	var land = sim.land
	var style: Dictionary = STYLE[sim.map_id]
	dress = style
	fine = looks > 0
	wild.start(looks, land, style)
	var dice := RandomNumberGenerator.new()
	dice.seed = sim.seed_n
	var cell: float = land.CELL / U
	var size: float = style.get("size", 0.625)
	var out: float = style.get("out", 0.0)
	for n in land.open.size():
		var here := at(land.center(n))
		if land.open[n] == 1:
			for k in 4:
				var d: Vector2i = land.SIDES[k]
				if land.open[n + d.y * land.w + d.x] == 1:
					continue
				var low: bool = d.y > 0
				var pool: Array = style.low if low else style.edge
				var id: String = pool[dice.randi() % pool.size()]
				if id == "":
					continue
				var p := here + Vector3(d.x, 0, d.y) * (cell * 0.5 + out)
				_put(id, p, 0.0 if d.x == 0 else PI / 2, Vector3(size * 1.02, size * (0.45 if low and id == "hall_rubble_large" else 1.0), size))
			if land.rough[n] == 0 and dice.randf() < 0.05 and land.center(n).distance_to(land.goal) > sim.BOSS_ARENA:
				_put(style.small[dice.randi() % style.small.size()], here + Vector3(dice.randf_range(-0.8, 0.8), 0, dice.randf_range(-0.8, 0.8)), dice.randf() * TAU, Vector3.ONE * dice.randf_range(0.55, 0.75))
		elif style.fill > 0.0 and dice.randf() < style.fill:
			var x: int = n % land.w
			var y: int = n / land.w
			var close := false
			var behind := false # floor to the north, which tall things would cover
			for dx in range(-2, 3):
				for dy in range(-3, 3):
					if x + dx >= 0 and x + dx < land.w and y + dy >= 0 and y + dy < land.h and land.open[(y + dy) * land.w + x + dx] == 1:
						close = true
						behind = behind or (dy < 0 and absi(dx) < 2)
			if close:
				var pool: Array = style.near if behind else style.beyond
				if fine and style.has("big") and not behind and dice.randf() < style.big[1] and not _floor_beside(land, x, y):
					_put(style.big[0], here, dice.randf_range(-0.25, 0.25), Vector3.ONE * dice.randf_range(0.7, 0.85))
					continue
				_put(pool[dice.randi() % pool.size()], here + Vector3(dice.randf_range(-0.35, 0.35), -0.6 if style.deep == 1 else 0.0, dice.randf_range(-0.35, 0.35)), dice.randf_range(-0.6, 0.6), Vector3.ONE * dice.randf_range(0.7, 0.95))
	for s in land.solids:
		if s[2] == "lamp":
			var face := 0.0 if land.is_floor(s[0] + Vector2(0, 60)) else PI
			_put(style.lamp[0], at(s[0]), face, Vector3.ONE * style.lamp[1])
			lanterns.append([at(s[0], style.lamp[2]) + Vector3(0, 0, 0.9 if style.lamp[0] == "post_lantern" else 0.0) * (1.0 if face == 0.0 else -1.0), dice.randf() * TAU])
		else:
			_put(s[2], at(s[0]), dice.randf_range(-0.5, 0.5), Vector3.ONE * s[4])
	for p in sim.prizes:
		_put({"chest": "hall_chest_gold", "might": "shrine_candles", "haste": "plaque_candles", "well": "shrine"}[p.kind], at(p.pos), 0.0, Vector3.ONE * 0.95)
	# The ground shader reads the plan from a small picture with one dot per cell.
	var plan := PackedByteArray()
	plan.resize(land.open.size())
	for n in land.open.size():
		plan[n] = land.open[n] * 255
	var paint: ShaderMaterial = ground.material_override
	paint.set_shader_parameter("plan", ImageTexture.create_from_image(Image.create_from_data(land.w, land.h, false, Image.FORMAT_L8, plan)))
	paint.set_shader_parameter("plan_at", land.base / U)
	paint.set_shader_parameter("plan_size", Vector2(land.w, land.h) * cell)
	paint.set_shader_parameter("planned", 1.0)
	_pave(style)
	paint.set_shader_parameter("deep", style.deep)
	paint.set_shader_parameter("tone", style.tone)
	paint.set_shader_parameter("dirt_from", style.dirt)

## The floor of the new look.
func _pave(style: Dictionary) -> void:
	var paint: ShaderMaterial = ground.material_override
	paint.set_shader_parameter("rich", looks)
	paint.set_shader_parameter("tile", style.get("tile", Vector4.ZERO))
	paint.set_shader_parameter("moss", Vector4(style.moss.r, style.moss.g, style.moss.b, style.moss.a))
	paint.set_shader_parameter("pools", style.pools)
	paint.set_shader_parameter("ember", style.get("ember", Vector3.ZERO))

func _floor_beside(land, x: int, y: int) -> bool:
	for dx in [-1, 1]:
		if x + dx >= 0 and x + dx < land.w and land.open[y * land.w + x + dx] == 1:
			return true
	return false

## The corner of the graveyard behind the title.
func _lay_out_title() -> void:
	fine = looks > 0
	dress = STYLE.graveyard
	wild.start(looks, null, dress)
	_pave(dress)
	props.clear()
	lanterns.clear()
	for p in [["gravestone", -1.9, -1.8, 0.3, 0.9], ["gravemarker_A", 2.2, -1.0, -0.4, 1.0], ["shrine_candles", 1.7, 0.5, -0.5, 0.9], ["tree_dead_large", -3.9, -4.6, 0.4, 1.2],
		["crypt", 2.6, -11.5, 0.1, 1.1], ["fence", -5.4, -6.6, 0.0, 1.0], ["fence_broken", -1.6, -6.6, 0.0, 1.0], ["fence", 5.6, -6.6, 0.0, 1.0], ["tree_dead_medium", 5.8, -5.0, 1.2, 1.1],
		["gravemarker_B", -3.3, -3.0, 0.2, 1.0], ["grave_B", 4.0, -2.8, 0.1, 1.0], ["post_lantern", -2.9, 0.1, 0.5, 1.0], ["tree_pine_orange_large", -8.4, -8.8, 0.0, 1.4], ["tree_pine_orange_medium", 8.4, -8.6, 0.0, 1.4], ["skull", -1.5, 0.2, 0.6, 0.5]]:
		_put(p[0], Vector3(p[1], 0, p[2]), p[3], Vector3.ONE * p[4])
	lanterns = [[Vector3(-2.6, 1.7, 0.3), 0.0], [Vector3(1.7, 0.9, 0.6), 1.0], [Vector3(2.6, 1.6, -8.6), 2.0]]

func _hero(id: String, weapon: String) -> void:
	var worn: Dictionary = main.outfit(weapon) if main else {}
	var key := id + weapon + str(worn)
	if key != hero_key:
		if hero_node:
			remove_child(hero_node)
			hero_node.free()
		hero_node = Actor.new()
		add_child(hero_node)
		hero_node.setup(id, weapon, 0.02, worn)
		hero_key = key
	hero_node.visible = true
	# A little larger than life, so the hero is found at once in a crowd.
	hero_node.scale = Vector3.ONE * (1.0 if sim == null else 1.14)
	hero_node.down = 0.0
	hero_node.yaw = 0.3
	hero_node.rotation.y = 0.3

func show_title(id: String, weapon: String) -> void:
	if sim != null or props.is_empty() or hero_key == "":
		_lay_out_title()
		ground.material_override.set_shader_parameter("planned", 0.0)
		ground.material_override.set_shader_parameter("dirt_from", 0.55)
		ground.material_override.set_shader_parameter("tone", Vector3(0.8, 0.86, 1.08))
	sim = null
	_forget()
	_hero(id, weapon)
	hero_node.position = Vector3.ZERO
	for who in boss_nodes:
		boss_nodes[who].visible = false

func show_sim(new_sim) -> void:
	sim = new_sim
	_forget()
	_lay_out()
	_hero(sim.hero_id, sim.weapon_id)
	focus = at(sim.pos)
	var wanted: Array = Data.MAPS[sim.map_id].bosses
	for id in boss_nodes.keys():
		if not id in wanted:
			remove_child(boss_nodes[id])
			boss_nodes[id].free()
			boss_nodes.erase(id)
	for id in wanted:
		if not boss_nodes.has(id):
			var a := Actor.new()
			add_child(a)
			a.setup(BOSS_LOOK[id][0], BOSS_LOOK[id][1], 0.016)
			a.scale = Vector3.ONE * BOSS_LOOK[id][2]
			boss_nodes[id] = a
		boss_nodes[id].visible = false
		boss_nodes[id].down = 0.0
	boss_node = boss_nodes[wanted[0]]
	boss_id = ""
	boss_anim = ""
	boss_gone = 0.0

func _forget() -> void:
	motes.clear()
	bits.clear()
	stains.clear()
	flares.clear()
	forms.clear()
	minion_yaw.clear()
	shake = 0.0
	end_age = 0.0
	zoom = 1.0
	last_age = 9.0
	last_basic = 9.0
	last_casts = 0
	last_dash = 0.0

# --- time --------------------------------------------------------------------

func _process(dt: float) -> void:
	if hero_node == null:
		return
	if sim == null:
		clock += dt
		hero_node.step(dt, false, false, false)
		_step_bits(dt)
		if randf() < dt * 7.0:
			mote(Vector3(randf_range(-5, 5), 0.1, randf_range(-3, 2)), Vector3(0.1, randf_range(0.2, 0.5), 0), 3.0, 0.035, FIRE, LIGHT, 1.0, 0.0)
	elif main == null or main.autoplay:
		advance(dt)
	_draw_all()

func advance(dt: float) -> void:
	var over: bool = sim.state in ["won", "dead"]
	if sim.state == "levelup" or (main and not main.is_processing()):
		return
	clock += dt
	if over:
		end_age += dt
		for f in sim.fx:
			f.t += dt
		sim.fx = sim.fx.filter(func(f): return f.t < f.life)
		if sim.state == "won" and end_age < 1.0 and randf() < dt * 14.0:
			_blast(at(sim.boss.pos + Vector2(randf_range(-45, 45), randf_range(-45, 45)), randf_range(0.5, 3.0)), 1.6, FIRE)
	if fine and not _calm():
		_step_night(dt)
	shake = maxf(shake - dt * 26.0, sim.jolt)
	sim.jolt = 0.0
	for f in sim.fx:
		if not f.has("seen"):
			f.seen = true
			_started(f)
	for b in sim.bolts:
		if b.blast > 0.0 and randf() < dt * 60.0:
			if looks > 0 and b.el == "fire":
				form(PUFF, at(b.pos, 0.9) + _any() * 0.1, _any() * 0.5 + Vector3(0, 0.6, 0), 0.42, Vector3.ONE * 0.17 * b.size, FIRE, 0.25, 0.5)
				continue
			mote(at(b.pos, 0.9) + _any() * 0.15, _any() * 0.5 + Vector3(0, 0.5, 0), 0.4, 0.3 * b.size, _hue(b.el, FIRE), FLAME if b.el == "fire" else SMOKE)
		elif b.look == "orb" and randf() < dt * 30.0:
			mote(at(b.pos, 1.0) + _any() * 0.4, _any() * 0.4, 0.5, 0.35, COLD, SMOKE, 0.6)
	for s in sim.strikes:
		if s.life >= 0.3 and s.el in ["fire", "cold"]:
			mote(fall_spot(s) + _any() * 0.25, Vector3(0, 1.0, 0) + _any() * 0.6, 0.55, s.r / U * 0.24, TINTS[s.el], FLAME if s.el == "fire" else SMOKE)
	for p in sim.trails:
		if randf() < dt * 6.0:
			mote(at(p.pos + Vector2(randf_range(-20, 20), randf_range(-14, 14)), 0.1), Vector3(0, 1.5, 0), 0.55, 0.35, FIRE, FLAME)
	if not over:
		step_dust -= dt
		if sim.still_t < 0.05 and step_dust <= 0.0:
			step_dust = 0.15
			mote(at(sim.pos, 0.08), Vector3(randf_range(-0.3, 0.3), 0.4, 0.2), 0.5, 0.28, Color(0.5, 0.5, 0.58, 0.35), SMOKE, 0.0)
	_step_bits(dt)
	for m in stains:
		m.t += dt
	stains = stains.filter(func(m): return m.t < m.life)
	for f in flares:
		f.t += dt
	flares = flares.filter(func(f): return f.t < f.life)
	_step_hero(dt)
	_step_boss(dt)
	# The camera follows with a slight delay and looks a little ahead. It comes closer when the boss appears and dies.
	var goal := at(sim.pos + sim.facing * 26.0)
	var want := 1.0
	if sim.boss and not _calm():
		if sim.boss.age < 1.5 or sim.state == "won":
			goal = goal.lerp(at(sim.boss.pos), 0.2 if sim.state != "won" else 0.8)
			want = 0.86
	focus = focus.lerp(goal, 1.0 - exp(-9.0 * dt))
	zoom = lerpf(zoom, want, 1.0 - exp(-3.5 * dt))

func _step_bits(dt: float) -> void:
	for m in motes:
		m.t += dt
		m.pos += m.v * dt
		m.v *= 1.0 - minf(1.0, 2.5 * dt)
		m.v.y -= m.fall * dt
	motes = motes.filter(func(m): return m.t < m.life)
	for b in bits:
		b.t += dt
		b.pos += b.v * dt
		b.v.y -= 16.0 * dt
		if b.pos.y < 0.08 and b.v.y < 0.0:
			b.pos.y = 0.08
			b.v = Vector3(b.v.x * 0.4, -b.v.y * 0.3, b.v.z * 0.4)
	bits = bits.filter(func(b): return b.t < b.life)
	for f in forms:
		f.t += dt
		f.pos += f.v * dt
		f.v *= 1.0 - minf(1.0, 3.0 * dt)
	forms = forms.filter(func(f): return f.t < f.life)

## Animations for each weapon and main skill: name, part of the clip, and the least time it takes.
func _swing_now(what: String, seconds: float) -> void:
	var a := hero_node
	var whole: bool = sim.still_t > 0.05
	var time: float = clampf(seconds * 0.95, 0.16, 0.55)
	blows += 1
	match what:
		"sword":
			a.swing(a.clip(["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop"][blows % 3], 0.28, 0.85), time, whole)
		"axe":
			a.swing(a.clip("2H_Melee_Attack_Slice", 0.2, 0.8), time, whole)
		"rend":
			a.swing(a.clip(["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Horizontal"][blows % 2], 0.25, 0.85), time, whole)
		"viper":
			a.swing(a.clip("1H_Melee_Attack_Stab", 0.25, 0.8), time, whole)
		"molten":
			a.swing(a.clip("2H_Melee_Attack_Chop", 0.25, 0.8), time, whole)
		"cleave":
			a.act(a.clip("2H_Melee_Attack_Spinning"), minf(0.45, time))
		"fists", "palm":
			a.swing(a.clip(["Unarmed_Melee_Attack_Punch_A", "Unarmed_Melee_Attack_Kick", "Unarmed_Melee_Attack_Punch_B"][blows % 3], 0.22, 0.7), time, whole)
		"bow", "barrage":
			a.swing(a.clip("2H_Ranged_Shoot", 0.1, 0.8), time, whole)
		"flicker":
			a.act(a.clip(["1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Stab", "1H_Melee_Attack_Slice_Diagonal"][blows % 3], 0.3, 0.75), 0.2)
		"throw":
			a.swing(a.clip("Throw", 0.25, 0.8), time, whole)
		"quake":
			a.act(a.clip("2H_Melee_Attack_Chop", 0.3, 0.8), 0.45)
		"hammer":
			a.swing(a.clip("Throw", 0.25, 0.8), time, whole)
		"flame":
			if sim.flame_t < 0.1 or blows % 3 == 0:
				a.swing(a.clip("Spellcast_Shoot", 0.3, 0.7), 0.5, whole)
		"nova", "star", "rain", "meteor", "skeletons", "totem", "spikes", "mines", "cloud", "blizzard", "pods", "tempest", "corpse":
			a.swing(a.clip("Spellcast_Raise", 0.15, 0.6), time, whole)
		"cyclone", "blades":
			pass
		_:
			a.swing(a.clip("Spellcast_Shoot", 0.15, 0.85), time, whole)

func _step_hero(dt: float) -> void:
	var a := hero_node
	var dead: bool = sim.state == "dead"
	if sim.attack_age < last_age and not dead:
		if sim.flick_n > 0:
			a.act(a.clip(["1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Stab"][blows % 2], 0.3, 0.75), 0.13)
			blows += 1
		else:
			_swing_now(sim.main_id, sim.attack_time())
	elif sim.basic_age < last_basic and sim.attack_age > 0.22 and not dead:
		_swing_now(sim.weapon_id, sim.weapon.rate)
	last_age = sim.attack_age
	last_basic = sim.basic_age
	if sim.dash_t > last_dash:
		a.act(a.clip("Jump_Full_Short", 0.25, 0.9) if sim.dash_kind == "leap" else a.clip("Dodge_Forward"), 0.34 if sim.dash_kind == "leap" else 0.26)
	last_dash = sim.dash_t
	if sim.casts != last_casts and not dead:
		match sim.cast_id if not sim.cast_id in Data.MOVES else "flicker":
			"quake", "molten":
				a.act(a.clip("2H_Melee_Attack_Chop", 0.3, 0.8), 0.45)
			"rage", "ward", "banner", "offering", "c_war", "c_iron", "c_dread", "c_dead", "shell":
				a.act(a.clip("Cheer", 0.0, 0.6), 0.5)
			"cleave":
				a.act(a.clip("2H_Melee_Attack_Spinning"), 0.4)
			"throw":
				a.act(a.clip("Throw", 0.25, 0.8), 0.35)
			"flicker", "cyclone":
				pass
			_:
				a.act(a.clip("Spellcast_Raise", 0.15, 0.6), 0.45)
	last_casts = sim.casts
	var running: bool = sim.still_t < 0.06 and not dead
	var look: Vector2 = sim.facing
	if sim.attack_age < 0.28 and sim.dash_t <= 0.0:
		look = sim.aim_dir
	elif sim.basic_age < 0.28 and sim.dash_t <= 0.0:
		look = sim.basic_dir
	# Legs step sideways or back when the hero runs one way and strikes another.
	if running:
		var off := absf(look.angle_to(sim.facing))
		var side: float = look.angle_to(sim.facing)
		a.legs(a.clip("Running_A", 0, 1, true) if off < 0.8 else (a.clip("Walking_Backwards", 0, 1, true) if off > 2.3 else a.clip("Running_Strafe_Right" if side > 0.0 else "Running_Strafe_Left", 0, 1, true)))
	var hop := 0.0
	if sim.dash_t > 0.0 and sim.dash_kind == "leap":
		hop = sin(sim.dash_t / 0.26 * PI) * 1.7
	a.position = at(sim.pos, hop)
	a.turn(look, dt, 22.0)
	var whirl: bool = sim.cyclone_t > 0.0 and not dead
	a.step(dt, running, whirl, dead, 1.25)
	var tint := Color.WHITE
	if sim.rage_t > 0.0:
		tint = Color(1.5, 0.75, 0.65)
	a.paint(tint, 0.22 if sim.invuln > 0.0 and int(clock * 20.0) % 2 == 0 and not dead else 0.0)

func _step_boss(dt: float) -> void:
	if sim.boss == null:
		if boss_id != "" and boss_node.visible:
			# He falls and fades while the next one is on the way.
			boss_gone += dt
			boss_node.step(dt, false, false, true)
			boss_node.paint(Color(1.2, 0.8, 0.7), 0.0, clampf(2.6 - boss_gone * 1.4, 0.0, 1.0))
			boss_node.visible = boss_gone < 1.85
		return
	var b = sim.boss
	if boss_id != b.id:
		boss_node.visible = false
		boss_id = b.id
		boss_node = boss_nodes[b.id]
		boss_node.visible = true
		boss_node.yaw = 0.0
		boss_anim = ""
		boss_gone = 0.0
	var a := boss_node
	a.position = at(b.pos)
	if sim.state == "won":
		a.step(dt, false, false, true)
		a.paint(Color(1.2, 0.8, 0.7), 0.0, clampf(2.6 - end_age * 1.4, 0.0, 1.0))
		return
	a.turn(b.dir, dt, 9.0)
	var now := "walk"
	if b.age < 1.5:
		now = "rise"
	elif b.mode == "wind":
		now = "wind"
	elif b.mode == "charge":
		now = "charge"
	elif b.mode == "stun":
		now = "stun"
	elif b.mode in ["beams", "drag", "spiral", "trial"]:
		now = "sing"
	elif b.mode == "fans":
		now = "shoot%d" % b.count
	elif b.mode == "ambush":
		now = "slam%d" % b.count
	elif b.last == "slams" and sim.telegraphs.any(func(g): return g.wait <= 0.0 and g.t < 0.5):
		now = "slam"
	elif b.last != "" and b.last != "slams" and b.since < 0.8:
		now = "burst"
	var bones: bool = a.player.has_animation("Skeletons_Awaken_Floor")
	if now != boss_anim:
		boss_anim = now
		match now.rstrip("0123456789"):
			"rise": a.act(a.clip("Skeletons_Awaken_Floor", 0.0, 1.0) if bones else a.clip("Cheer", 0.0, 0.8), 1.5)
			"wind": a.act(a.clip("Taunt") if bones else a.clip("Cheer"), 0.8)
			"slam": a.act(a.clip("2H_Melee_Attack_Chop", 0.2, 0.75), 0.6)
			"shoot": a.act(a.clip("2H_Ranged_Shoot", 0.1, 0.8), 0.5)
			"sing": a.act(a.clip("Spellcast_Long"), {"beams": 4.2, "spiral": 2.4, "trial": 4.0}.get(b.mode, 1.5))
			"burst": a.act(a.clip("Spellcast_Raise", 0.2, 0.7), 0.7)
	elif now == "slam" and fmod(clock, 0.45) < dt:
		a.act(a.clip("2H_Melee_Attack_Chop", 0.3, 0.7), 0.45)
	elif now == "sing" and b.mode == "trial" and fmod(clock, 4.0) < dt:
		a.act(a.clip("Spellcast_Long"), 4.0)
	a.step(dt, not b.mode in ["trial", "stun"], now == "charge", false, 0.8)
	a.paint(BOSS_LOOK[b.id][4 if sim.enraged() else 3] * (Color(0.55, 0.55, 0.6) if b.mode == "trial" else Color.WHITE), 0.35 if b.flash > 0.0 else 0.0)

# --- sparks ------------------------------------------------------------------

func _any() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))

func mote(p: Vector3, v: Vector3, life: float, r: float, c: Color, shape := LIGHT, add := 0.9, fall := 0.0) -> void:
	if motes.size() < (MAX_MOTES / 3 if _calm() else MAX_MOTES):
		motes.append({"pos": p, "v": v, "t": 0.0, "life": life, "r": r, "c": c, "shape": shape, "add": add, "fall": fall, "turn": randf() * TAU, "seed": randf()})

func burst(p: Vector3, n: int, c: Color, speed: float, life: float, r: float, shape := LIGHT, add := 0.9, fall := 0.0) -> void:
	for i in n:
		var v := _any().normalized() * speed * randf_range(0.3, 1.0)
		v.y = absf(v.y)
		mote(p, v, life * randf_range(0.6, 1.0), r * randf_range(0.6, 1.2), c, shape, add, fall)

func chip(p: Vector3, n: int, c: Color, speed: float, size: float, life := 0.9, glow := 0.0) -> void:
	if _calm():
		n /= 2
	for i in n:
		if bits.size() > 260:
			return
		var v := _any().normalized() * speed * randf_range(0.4, 1.0)
		v.y = absf(v.y) * 1.2 + 1.5
		bits.append({"pos": p + _any() * 0.15, "v": v, "t": 0.0, "life": life * randf_range(0.7, 1.1), "size": size * randf_range(0.5, 1.2), "c": c, "axis": _any().normalized(), "glow": glow})

## A solid shape that moves, grows by the factor grow and burns away.
func form(kind: int, p: Vector3, v: Vector3, life: float, size: Vector3, c: Color, heat := 0.2, grow := 1.4, turn := Basis.IDENTITY) -> void:
	if forms.size() < (MAX_FORMS / 3 if _calm() else MAX_FORMS):
		forms.append({"kind": kind, "pos": p, "v": v, "t": 0.0, "life": life, "size": size, "c": c, "heat": heat, "grow": grow, "turn": turn, "seed": randf()})

## An explosion with a body: a core that turns to smoke, flames around it and a few that stay on the ground.
func _boom(p: Vector3, r: float, c: Color, big: bool) -> void:
	# Fire must never hide a red mark on the ground, so it stays small and short beside one.
	if sim and sim.telegraphs.any(func(g): return at(g.pos).distance_to(p) < g.r / U + r + 0.5):
		r *= 0.6
		big = false
	form(PUFF, p + Vector3(0, r * 0.25, 0), Vector3(0, 0.8, 0), 0.5 if big else 0.36, Vector3.ONE * r * 0.36, c, 0.3, 1.45)
	var n := 6 if big else 2
	var from := randf() * TAU
	for i in n:
		var d := Vector3.RIGHT.rotated(Vector3.UP, from + TAU * i / n + randf_range(-0.3, 0.3))
		form(PUFF, p + d * r * 0.35 + Vector3(0, r * 0.2, 0), d * r * 1.1 + Vector3(0, randf_range(0.8, 2.2), 0), randf_range(0.5, 0.85) if big else 0.4, Vector3.ONE * r * randf_range(0.17, 0.27), c, 0.16, 1.45)
	n = 9 if big else 4
	for i in n:
		var d := Vector3.RIGHT.rotated(Vector3.UP, from + TAU * (i + 0.5) / n)
		var size := r * randf_range(0.34, 0.6)
		form(TONGUE, p + d * r * 0.5 - Vector3(0, 0.1, 0), d * r * 0.8, randf_range(0.35, 0.55), Vector3(size * 0.65, size * 1.25, size * 0.65), c, 0.2, 1.25, Basis(Vector3.UP.cross(d), 0.55))
	if big:
		for i in 4:
			var d := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * r * randf_range(0.2, 0.75)
			var size := randf_range(0.35, 0.6)
			form(TONGUE, p + d - Vector3(0, 0.08, 0), Vector3.ZERO, randf_range(0.9, 1.4), Vector3(size * 0.7, size, size * 0.7), c, 0.15, 0.7)

func flare(p: Vector3, reach: float, c: Color, life: float) -> void:
	flares.append({"pos": p, "reach": reach, "c": c, "t": 0.0, "life": life})

func stain(p: Vector3, r: float, c: Color, life: float) -> void:
	if stains.size() > 40:
		stains.pop_front()
	stains.append({"pos": p, "r": r, "c": c, "t": 0.0, "life": life, "seed": randf()})

## The colour of an element. Physical hits keep the colour the effect had by itself.
func _hue(el: String, plain: Color) -> Color:
	return Color(TINTS[el], plain.a) if TINTS.has(el) else plain

func _blast(p: Vector3, r: float, c: Color) -> void:
	burst(p, 6, c, r * 2.0, 0.5, r * 0.4, FLAME)
	flare(p, r * 3.0, c, 0.3)

## Things thrown once, when an effect begins.
func _started(f: Dictionary) -> void:
	var p := at(f.pos, 0.1)
	var r: float = f.r / U
	match f.kind:
		"fire":
			var big: bool = f.r >= 112.0
			if looks > 0:
				_boom(p, r, FIRE, big)
			else:
				burst(p + Vector3(0, 0.4, 0), 14 if big else 5, FIRE, r * 2.2, 0.6, r * 0.42, FLAME)
			burst(p, 8 if big else 3, Color(1.0, 0.75, 0.35), r * 3.4, 0.6, 0.07, SPLINTER, 1.0, 7.0)
			flare(p + Vector3(0, 1.0, 0), r * 3.2, FIRE, 0.45 if big else 0.25)
			if big:
				chip(p, 12, Color(0.3, 0.26, 0.26), 7.0, 0.2)
				burst(p, 5, Color(0.12, 0.1, 0.11, 0.55), r * 0.8, 1.3, r * 0.6, SMOKE, 0.0, -1.0)
				stain(p, r * 1.25, FIRE, 2.6)
		"frost":
			burst(p, 12, COLD, r * 2.0, 0.6, 0.32, SMOKE, 0.5)
			chip(p, 10, Color(0.7, 0.93, 1.0), 5.0, 0.14, 0.7, 0.6)
			flare(p + Vector3(0, 0.8, 0), r * 2.6, COLD, 0.4)
		"shock":
			burst(p, 12, SPARK, r * 3.0, 0.4, 0.13, SPLINTER, 1.0, 5.0)
			flare(p + Vector3(0, 1.2, 0), r * 3.4 + 4.0, Color(0.7, 0.8, 1.0), 0.22)
			stain(p, r * 0.9, SPARK, 1.3)
		"rot":
			burst(p + Vector3(0, 0.5, 0), 9, Color(ROT, 0.6), r * 1.5, 0.8, r * 0.4, SMOKE, 0.4, -0.6)
			burst(p, 8, ROT, r * 2.8, 0.5, 0.1, SPLINTER, 0.8, 8.0)
			flare(p + Vector3(0, 0.8, 0), r * 2.2, ROT, 0.3)
			stain(p, r * 0.8, Color(0.4, 0.75, 0.15), 1.8)
		"zap":
			burst(p + Vector3(0, 0.6, 0), 7, SPARK, 5.0, 0.35, 0.1, SPLINTER, 1.0, 5.0)
			flare(p + Vector3(0, 1.5, 0), 9.0, Color(0.7, 0.8, 1.0), 0.18)
			stain(p, 1.0, SPARK, 0.9)
		"arc":
			burst(p + Vector3(0, 0.8, 0), 4, SPARK, 4.0, 0.3, 0.09, SPLINTER, 1.0, 5.0)
			flare(p + Vector3(0, 1.0, 0), 5.0, Color(0.6, 0.72, 1.0), 0.16)
		"burst", "slam":
			chip(p, 9 if f.r > 90.0 else 5, Color(0.42, 0.41, 0.48), 5.5, 0.16)
			burst(p, 5, Color(0.45, 0.43, 0.48, 0.4), r * 1.6, 0.7, r * 0.35, SMOKE, 0.0)
			stain(p, r * 1.05, DANGER if f.kind == "slam" else Color(0.95, 0.72, 0.4), 1.6)
		"spikes":
			chip(p, 3, BONEDUST, 4.0, 0.11, 0.6)
		"blood":
			burst(p + Vector3(0, 0.8, 0), 22, Color(0.9, 0.1, 0.07), r * 1.8, 0.6, 0.13, SPLINTER, 0.6, 9.0)
			flare(p + Vector3(0, 1.0, 0), r * 1.6, Color(1.0, 0.2, 0.15), 0.35)
			stain(p, r * 0.7, Color(0.7, 0.08, 0.06), 2.0)
		"gore":
			# Splashes only: a red ring on the ground would mean danger.
			burst(p + Vector3(0, 0.9, 0), 18, Color(0.85, 0.08, 0.06), r * 2.6, 0.55, 0.14, SPLINTER, 0.4, 9.0)
			chip(p + Vector3(0, 0.6, 0), 5, BONEDUST, 6.0, 0.13, 0.6)
			stain(p, r * 0.5, Color(0.5, 0.05, 0.05), 1.6)
		"wave":
			burst(p, 8, Color(0.6, 0.55, 0.5, 0.35), r * 2.0, 0.5, 0.5, SMOKE, 0.0)
		"die":
			chip(p + Vector3(0, 0.8, 0), 4, BONEDUST, 4.0, 0.11, 0.7)
			burst(p + Vector3(0, 0.7, 0), 2, Color(0.75, 0.72, 0.7, 0.35), 1.6, 0.5, 0.45, SMOKE, 0.0)
		"hurt":
			burst(p + Vector3(0, 1.1, 0), 8, Color(0.9, 0.12, 0.08), 5.0, 0.4, 0.1, SPLINTER, 0.6, 9.0)
		"block":
			chip(p + Vector3(0, 1.0, 0), 8, BONEDUST, 6.0, 0.13, 0.5)
		"beam":
			var dir := Vector3(cos(f.ang), 0, sin(f.ang))
			for i in 12:
				mote(p + Vector3(0, 0.9, 0) + dir * r * i / 12.0, _any() * 1.4, 0.55, 0.32, _hue(f.el, STEEL), FLAME if f.el == "fire" else SMOKE)
			for i in 4:
				flare(p + Vector3(0, 1.0, 0) + dir * r * (i + 0.5) / 4.0, 4.5, _hue(f.el, STEEL), 0.35)
		"flick":
			if looks > 0:
				# The place left behind falls apart, the new one opens with a flash of cuts.
				var hue := _hue(f.el, GHOST)
				for i in 3:
					form(PUFF, at(f.from, 0.35 + 0.5 * i) + _any() * 0.15, Vector3(0, 0.9, 0) + _any() * 0.4, 0.34, Vector3(0.3, 0.42, 0.3), hue, -0.1, 0.8)
				form(PUFF, p + Vector3(0, 0.9, 0), Vector3.ZERO, 0.2, Vector3.ONE * 0.4, hue, 0.6, 1.9)
				chip(p, 2, Color(0.42, 0.41, 0.48), 4.0, 0.1, 0.5)
			else:
				burst(at(f.from, 1.0), 5, Color(0.55, 0.5, 0.9, 0.55), 1.6, 0.4, 0.5, SMOKE, 0.4)
			burst(p + Vector3(0, 0.9, 0), 6, _hue(f.el, STEEL), 6.0, 0.3, 0.1, SPLINTER, 1.0, 6.0)
			flare(p + Vector3(0, 1.0, 0), 4.0, _hue(f.el, Color(0.6, 0.65, 1.0)), 0.16)
		"slash", "spin":
			var look: String = f.get("look", "phys")
			if looks > 0 and look != "basic" and r > 2.4:
				# A heavy blow tears the ground along its way.
				var wide := 1.2 if f.kind == "slash" else PI
				for i in 5:
					var a: float = f.ang + lerpf(-wide, wide, (i + randf()) / 5.0)
					var d := Vector3(cos(a), 0, sin(a))
					form(PUFF, p + d * r * 0.8, d * 1.6 + Vector3(0, 0.9, 0), 0.5, Vector3.ONE * randf_range(0.2, 0.34), _hue(look, Color(0.6, 0.57, 0.62)), -0.1, 1.6)
					chip(p + d * r * 0.8, 1, Color(0.42, 0.41, 0.48), 4.5, 0.15, 0.6)
				flare(p + Vector3(0, 1.0, 0), r * 1.7, _hue(look, Color(1.0, 0.85, 0.6)), 0.16)
		"guard":
			burst(p + Vector3(0, 0.9, 0), 4, Color(1.0, 0.85, 0.5), 5.0, 0.25, 0.08, SPLINTER, 1.0, 6.0)
		"heal":
			burst(p + Vector3(0, 0.6, 0), 8, Color(0.45, 1.0, 0.5), 2.5, 0.8, 0.16, LIGHT, 1.0, -2.0)
		"call":
			burst(p, 8, Color(0.8, 0.35, 0.7, 0.6), 2.5, 0.8, 0.5, SMOKE, 0.5, -1.0)
			flare(p + Vector3(0, 1.0, 0), 5.0, Color(0.8, 0.35, 0.8), 0.4)
		"dash":
			burst(p, 5, Color(0.55, 0.53, 0.58, 0.4), 2.0, 0.5, 0.45, SMOKE, 0.0)

## Meteors and swords come from high up on a slant.
func fall_spot(s: Dictionary) -> Vector3:
	var k: float = s.t / s.life
	return at(s.pos) + Vector3(5.0, 14.0, -3.0) * k

# --- drawing -----------------------------------------------------------------

func _flat(shape: int, p: Vector3, r: float, c: Color, add := 0.0, value := 0.0, turn := 0.0, seed := 0.0) -> void:
	var x := Vector3(cos(turn), 0, sin(turn)) * r
	var y := Vector3(sin(turn), 0, -cos(turn)) * r
	marks_below.add(Basis(x, y, Vector3.UP), Vector3(p.x, 0.04 + p.y, p.z), c, Color(shape, add, value, seed))

func _bill(shape: int, p: Vector3, r: float, c: Color, add := 1.0, value := 0.0, turn := 0.0, seed := 0.0) -> void:
	glows.add(Basis((right * cos(turn) + up * sin(turn)) * r, (up * cos(turn) - right * sin(turn)) * r, toward), p, c, Color(shape, add, value, seed))

func _line(a: Vector3, b: Vector3, width: float, c: Color, add := 1.0) -> void:
	var along := (b - a) * 0.5
	var side := along.cross(toward).normalized() * width
	glows.add(Basis(along, side, toward), (a + b) * 0.5, c, Color(BEAM, add, 0, 0))

## A jagged bolt with a few branches.
func _bolt(a: Vector3, b: Vector3, fade: float, width := 0.13, branch := true) -> void:
	if looks > 0:
		_fork(a, b, fade, width, branch)
		return
	var n := maxi(3, int(a.distance_to(b) / 0.9))
	var last := a
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if i < n:
			p += _any() * 0.38
		_line(last, p, width * 2.6, Color(0.4, 0.55, 1.0, 0.55 * fade))
		_line(last, p, width, Color(0.9, 0.95, 1.0, fade))
		if branch and randf() < 0.3:
			_line(p, p + _any() * 1.3, width * 0.8, Color(0.6, 0.72, 1.0, 0.7 * fade))
		last = p

## The same bolt with a shape of its own: it holds for a moment, jumps to the next shape, and ends in a star.
func _fork(a: Vector3, b: Vector3, fade: float, width: float, branch: bool) -> void:
	jag.seed = hash([int(b.x * 3.0), int(b.z * 3.0), int(clock * 15.0)])
	var long := a.distance_to(b)
	var n := clampi(int(long / 0.75), 3, 18)
	var points := [a]
	var wander := Vector3.ZERO
	for i in range(1, n):
		wander = wander * 0.55 + Vector3(jag.randf_range(-1, 1), jag.randf_range(-1, 1), jag.randf_range(-1, 1)) * minf(0.5, long * 0.12)
		points.append(a.lerp(b, float(i) / n) + wander)
	points.append(b)
	for i in n:
		var k := width * (1.0 - 0.45 * i / n)
		_line(points[i], points[i + 1], k * 4.2, Color(0.3, 0.38, 1.0, 0.4 * fade))
		_line(points[i], points[i + 1], k * 1.7, Color(0.58, 0.68, 1.0, 0.95 * fade))
		_line(points[i], points[i + 1], k * 0.7, Color(1.0, 1.0, 1.0, fade))
		if branch and jag.randf() < 0.36:
			var p: Vector3 = points[i + 1]
			var way: Vector3 = (points[i + 1] - points[i]).normalized() * 0.55
			for j in 3:
				way = (way + Vector3(jag.randf_range(-1, 1), jag.randf_range(-0.8, 0.3), jag.randf_range(-1, 1)) * 0.5).normalized() * 0.6
				_line(p, p + way, k * (1.6 - 0.4 * j), Color(0.45, 0.56, 1.0, 0.7 * fade))
				_line(p, p + way, k * (0.6 - 0.15 * j), Color(0.92, 0.95, 1.0, fade))
				p += way
	if width > 0.1:
		_bill(LIGHT, b, 1.5, Color(0.5, 0.62, 1.0, 0.9 * fade))
		for i in 4:
			var d := Vector3.RIGHT.rotated(Vector3.UP, jag.randf() * TAU) * jag.randf_range(0.6, 1.3)
			_line(b + Vector3(0, 0.12, 0), b + d + Vector3(0, 0.12, 0), 0.09, Color(0.65, 0.76, 1.0, fade))

## A crystal that points along way, long and thick metres.
func _ice(p: Vector3, way: Vector3, long: float, thick: float, c: Color) -> void:
	crystals.add(Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(thick, long, thick)), p, c, Color(0, 0, 0, 0))

## A flame that burns along way.
func _tongue(p: Vector3, way: Vector3, long: float, thick: float, c: Color, seed: float, heat := 0.25, age := 0.0) -> void:
	tongues.add(Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(thick, long, thick)), p, Color(c, 1.0), Color(age, seed, 0.0, heat))

## Fireflies, where nothing else drifts in the air.
func _step_night(dt: float) -> void:
	if not wild.airy and randf() < dt * 5.0:
		mote(focus + Vector3(randf_range(-15, 15), randf_range(0.3, 1.6), randf_range(-11, 7)), Vector3(randf_range(-0.4, 0.4), randf_range(0.05, 0.3), randf_range(-0.3, 0.3)), randf_range(2.0, 3.5), 0.07, Color(0.75, 0.95, 0.5, 0.8), LIGHT, 1.0)

## A blade trail. ang is where the blade is now, sweep how much of the ring glows, side which way it turned.
func _arc(p: Vector3, r: float, ang: float, sweep: float, thick: float, c: Color, side := 1.0, tilt := Vector3.UP, seed := 0.0) -> void:
	var b := Basis(Quaternion(Vector3.UP, tilt.normalized()))
	b = b * Basis(Vector3(r, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, r * side))
	(cuts if looks > 0 else arcs).add(b, p, c, Color(fposmod(ang * side / TAU, 1.0), sweep / TAU, thick, seed))

func _dome(p: Vector3, r: float, c: Color) -> void:
	domes.add(Basis.from_scale(Vector3(r, r, r)), p, c, Color(0, 0, 0, 0))

func _solid(batch: Batch, p: Vector3, b: Basis, c: Color, glow := 0.0, molten := 0.0) -> void:
	batch.add(b, p, c, Color(glow, molten, 0, 0))

func _monster(kind: int, p: Vector3, yaw: float, size: float, c: Color, clip: Array, phase: float, loop: bool, flash := 0.0, squash := 1.0) -> void:
	var f: float = phase * clip[1] if loop else clampf(phase, 0.0, 1.0) * (clip[1] - 1)
	var a := int(f)
	var b := a + 1
	if loop:
		a = a % clip[1]
		b = b % clip[1]
	else:
		b = mini(b, clip[1] - 1)
	crowd[kind].add(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size * (2.0 - squash), size * squash, size * (2.0 - squash))), p, c, Color(clip[0] + a, clip[0] + b, f - floorf(f), flash))

func _seen(p: Vector2) -> bool:
	var d := at(p) - focus
	return absf(d.x) < 27.0 and d.z > -24.0 and d.z < 15.0

func _draw_all() -> void:
	_aim_camera()
	var tint: Color = dress.get("tint", Color.WHITE) if fine else Color.WHITE
	for x in range(floori((focus.x - 30.0) / CHUNK), floori((focus.x + 30.0) / CHUNK) + 1):
		for y in range(floori((focus.z - 32.0) / CHUNK), floori((focus.z + 16.0) / CHUNK) + 1):
			for p in props.get(Vector2i(x, y), []):
				prop_batches[p[0]].add(p[2], p[1], tint, Color(0, 0, 0, 0))
	if sim:
		_draw_floor()
		_draw_crowd()
		_draw_air()
	else:
		_flat(LIGHT, Vector3.ZERO, 2.6, Color(1.0, 0.66, 0.3, 0.3), 1.0)
	_draw_bits()
	_draw_forms()
	_light()
	wild.step(focus, hero_node.position, 0.3 if _calm() else 1.0, sim == null or clock < 0.1 or wild.pieces.is_empty())
	wild.breathe(focus, right, up, not _calm())
	for b in crowd + [tongues, puffs, crystals, cuts, marks_below, glows, arcs, domes, solids, stones, blades, axes] + prop_batches.values():
		b.flush()

func _aim_camera() -> void:
	if sim == null:
		# The hero stands left of the build panel, whatever the shape of the screen.
		var box := get_viewport().get_visible_rect().size
		var sway := 0.0 if _calm() else sin(clock * 0.35) * 0.05
		var half := tan(deg_to_rad(17.0)) * 8.6
		focus = Vector3(half * box.x / box.y * 0.41, 0, 0)
		cam.position = Vector3(focus.x + sway * 6.0, 2.9, 8.4)
		cam.look_at(Vector3(focus.x, 1.35, 0))
	else:
		var tilt := deg_to_rad(51.0)
		var far := 30.0 * zoom
		var off := Vector3.ZERO
		if shake > 0.0 and not _calm():
			off = Vector3(sin(clock * 91.0), cos(clock * 77.0), 0) * shake / 45.0
		cam.position = focus + Vector3(0, sin(tilt) * far, cos(tilt) * far) + off
		cam.rotation = Vector3(-tilt, 0, 0)
	right = cam.global_basis.x
	up = cam.global_basis.y
	toward = cam.global_basis.z
	ground.position = Vector3(snappedf(focus.x, 1.45), 0, snappedf(focus.z - 8.0, 1.45))

## Picks the eight most useful lamps and hands them to every lit material.
func _light() -> void:
	var list := []
	var flicker := 1.0 if _calm() else 0.92 + 0.08 * sin(clock * 7.0) * sin(clock * 3.1)
	if sim:
		list.append([hero_node.position + Vector3(0, 2.2, 0.6), 11.0, Color(1.0, 0.66, 0.34) * 0.95 * flicker])
	else:
		list.append([Vector3(1.6, 2.6, 3.2), 8.0, Color(1.0, 0.72, 0.42) * 0.42])
	var bright := flares.duplicate()
	bright.sort_custom(func(a, b): return a.reach * (1.0 - a.t / a.life) > b.reach * (1.0 - b.t / b.life))
	for f in bright.slice(0, 4):
		list.append([f.pos, f.reach, f.c * 2.6 * (1.0 - f.t / f.life)])
	if sim:
		for s in sim.strikes:
			if s.life >= 0.3 and s.el == "fire" and list.size() < 6:
				list.append([fall_spot(s), 8.0, FIRE * 1.6])
	var near := lanterns.filter(func(l): return absf(l[0].x - focus.x) < 24.0 and absf(l[0].z - focus.z) < 20.0)
	near.sort_custom(func(a, b): return a[0].distance_squared_to(focus) < b[0].distance_squared_to(focus))
	for l in near:
		if list.size() >= 8:
			break
		var glow := 1.0 if _calm() else 0.85 + 0.15 * sin(clock * 6.0 + l[1]) * sin(clock * 2.3 + l[1])
		list.append([l[0], 6.5, Color(1.0, 0.55, 0.2) * 1.3 * glow])
		_bill(LIGHT, l[0], 1.3, Color(1.0, 0.6, 0.25, 0.4 * glow))
	var places := PackedVector4Array()
	var tints := PackedVector4Array()
	for i in 8:
		if i < list.size():
			var p: Vector3 = list[i][0]
			var c: Color = list[i][2]
			places.append(Vector4(p.x, p.y, p.z, list[i][1]))
			tints.append(Vector4(c.r, c.g, c.b, 1.0))
		else:
			places.append(Vector4.ZERO)
			tints.append(Vector4.ZERO)
	var all := lamps_for + (hero_node.lit if hero_node else []) + (boss_node.lit if boss_node else [])
	for m in all:
		m.set_shader_parameter("lamps", places)
		m.set_shader_parameter("lamp_tints", tints)
		m.set_shader_parameter("eye_at", focus)
	for m in see_through:
		m.set_shader_parameter("keep_clear", Vector4(hero_node.position.x, 1.0, hero_node.position.z, 1.25 if sim else 0.0))

func _draw_forms() -> void:
	for f in forms:
		var k: float = f.t / f.life
		var size: Vector3 = f.size * lerpf(1.0, f.grow, 1.0 - (1.0 - k) * (1.0 - k)) * minf(1.0, 0.35 + f.t * 11.0)
		var batch: Batch = tongues if f.kind == TONGUE else puffs
		batch.add(f.turn * Basis.from_scale(size), f.pos, Color(f.c, 1.0), Color(k, f.seed, f.kind, f.heat))

func _draw_bits() -> void:
	for m in stains:
		_flat(CRACKS, m.pos * Vector3(1, 0, 1), m.r, m.c, 0.0, m.t / m.life, 0.0, m.seed)
	for m in motes:
		var k: float = m.t / m.life
		var c := Color(m.c, m.c.a * (1.0 - k * k))
		match m.shape:
			SPLINTER:
				_line(m.pos - m.v * 0.045, m.pos, m.r, c, m.add)
			SMOKE:
				_bill(SMOKE, m.pos, m.r * (0.7 + k), Color(m.c, m.c.a * (1.0 - k)), m.add, 0.0, m.turn + k, m.seed)
			FLAME:
				_bill(FLAME, m.pos, m.r * (1.0 + 0.3 * k), Color(m.c, 1.0), m.add, k, 0.0, m.seed)
			_:
				_bill(m.shape, m.pos, m.r * (1.0 - 0.5 * k), c, m.add)
	for b in bits:
		var s: float = b.size * clampf((b.life - b.t) * 4.0, 0.0, 1.0)
		_solid(solids, b.pos, Basis(b.axis, b.t * 11.0).scaled(Vector3(s, s * 0.7, s * 0.5)), b.c, b.glow)

func _draw_floor() -> void:
	var here := hero_node.position * Vector3(1, 0, 1)
	for p in sim.trails:
		_flat(LIGHT, at(p.pos), 1.5, Color(1.0, 0.36, 0.08, 0.55 * minf(1.0, p.t)), 1.0)
	if sim.has("chill"):
		_flat(LIGHT, here, 7.4, Color(0.35, 0.65, 1.0, 0.2), 1.0)
	if sim.state != "dead":
		_flat(RING, here, 0.85, Color(1.0, 0.4, 0.25, 0.9) if sim.rage_t > 0.0 else Color(0.95, 0.75, 0.38, 0.7), 0.3, 0.05)
		_draw_auras(here)
	if sim.boss:
		var c := at(sim.boss_center)
		var r: float = sim.BOSS_ARENA / U
		_flat(RING, c, r + 0.2, Color(0.95, 0.25, 0.14, 0.9), 0.4, 0.006)
		_flat(RUNE, c, 6.5, Color(0.8, 0.2, 0.14, 0.28), 0.6, clock * 0.12)
		for i in 32:
			var a := TAU * i / 32.0
			var p := c + Vector3(cos(a), 0, sin(a)) * r
			if absf(p.x - focus.x) < 26.0:
				_bill(FLAME, p + Vector3(0, 0.55, 0), 0.8 + 0.12 * sin(clock * 9.0 + i * 2.0), FIRE, 0.8, 0.12, 0.0, fposmod(i * 0.37 - clock * 0.7, 1.0))
		if sim.state != "won":
			_flat(RING, at(sim.boss.pos), 2.3, Color(1.0, 0.25, 0.15, 0.8) if sim.enraged() else Color(0.65, 0.4, 0.95, 0.65), 0.4, 0.04)
	if sim.boss and sim.boss.mode == "beams" and sim.state != "won":
		var live: bool = sim.boss.t < 3.4
		for i in sim.boss.beams:
			var a: float = sim.boss.beam_a + TAU * i / sim.boss.beams
			var dir := Vector3(cos(a), 0, sin(a))
			var long: float = sim.BOSS_ARENA * 1.6 / U
			var c := Color(1.0, 0.32, 0.16, 0.95 if live else 0.35)
			marks_below.add(Basis(dir * long * 0.5, Vector3(dir.z, 0, -dir.x) * (0.95 if live else 0.4), Vector3.UP), at(sim.boss.pos) + dir * long * 0.5 + Vector3(0, 0.06, 0), c, Color(BEAM, 0.7, 0, 0))
			if live:
				_line(at(sim.boss.pos, 1.3), at(sim.boss.pos, 0.5) + dir * long, 0.55, Color(1.0, 0.55, 0.2, 0.8))
				_line(at(sim.boss.pos, 1.3), at(sim.boss.pos, 0.5) + dir * long, 0.2, Color(1.0, 0.95, 0.8))
	if sim.boss and sim.state != "won" and sim.choir() > 0:
		_dome(at(sim.boss.pos), 2.4, Color(HOLY, 0.7))
	if sim.boss and sim.boss.mode == "drag" and sim.state != "won":
		# Water runs toward the boss and shows which way the hero is pulled.
		_flat(RING, at(sim.boss.pos), 185.0 / U, Color(0.4, 0.75, 1.0, 0.8), 0.5, 0.04)
		for i in 5:
			_flat(RING, at(sim.boss.pos), 14.0 * (1.0 - fposmod(clock * 0.8 + i / 5.0, 1.0)) + 0.5, Color(0.3, 0.6, 0.9, 0.45), 0.6, 0.02)
	_draw_goals()
	_draw_trial()
	for p in sim.pools:
		var r: float = p.r / U
		var there := minf(1.0, minf((p.life - p.t) * 3.0, p.t * 2.0))
		_flat(DISC, at(p.pos), r * there, Color(0.25, 0.42, 0.12, 0.62))
		_flat(RING, at(p.pos), r * there, Color(0.65, 0.95, 0.3, 0.85), 0.4, 0.05)
	for w in sim.waves:
		_draw_wave(w)
	if not sim.banner.is_empty():
		_flat(RING, at(sim.banner.pos), 190.0 / U, Color(1.0, 0.75, 0.35, 0.8), 0.6, 0.02)
		_flat(RUNE, at(sim.banner.pos), 190.0 / U, Color(1.0, 0.7, 0.3, 0.2), 0.8, clock * 0.3)
	if sim.hour_t > 0.0:
		# Dead Hour: a pale clock face under the hero whose hand hardly moves.
		_flat(RUNE, here, 9.0, Color(0.7, 0.8, 1.0, 0.28 * minf(1.0, sim.hour_t * 2.0)), 0.8, clock * 0.1)
		_flat(RING, here, 9.2, Color(0.75, 0.85, 1.0, 0.5 * minf(1.0, sim.hour_t * 2.0)), 0.5, 0.01)
	for g in sim.telegraphs:
		if g.wait <= 0.0 and sim.state != "won":
			var r: float = g.r / U
			_flat(DISC, at(g.pos), r, Color(0.9, 0.15, 0.1, 0.24))
			_flat(DISC, at(g.pos), r * (1.0 - g.t / g.life), Color(1.0, 0.22, 0.12, 0.42))
			_flat(RING, at(g.pos), r * 1.05, Color(1.0, 0.42, 0.28), 0.2, 0.04)
	if sim.boss and sim.boss.mode == "wind":
		var dir: Vector2 = sim.boss.dir
		var mid := at(sim.boss.pos + dir * 275.0)
		var along := Vector3(dir.x, 0, dir.y)
		marks_below.add(Basis(along * 8.6, Vector3(along.z, 0, -along.x) * 1.45, Vector3.UP), mid + Vector3(0, 0.05, 0), Color(1.0, 0.25, 0.15, 0.45), Color(DISC, 0, 0, 0))
	for z in sim.zones:
		var r: float = z.r / U
		if z.kind == "brand":
			# A burning sign over its bearer, and a mark on the ground as wide as its strikes.
			var c: Color = _hue(sim.hue_of("stormbrand"), SPARK)
			var there := minf(1.0, z.t * 3.0)
			var top: Vector3 = at(z.who.pos, 3.4 if z.who == sim.boss else 2.3)
			_flat(RUNE, at(z.who.pos), r, Color(c, 0.5 * there), 0.8, clock * 2.0)
			_flat(LIGHT, at(z.who.pos), r, Color(c, 0.35 * there), 1.0)
			_bill(RUNE, top, 0.42, Color(c, 0.95 * there), 0.8, 0.0, clock * 3.0)
			_bill(LIGHT, top, 0.8, Color(c, 0.6 * there))
			continue
		if z.kind == "mine":
			_solid(stones, at(z.pos, 0.16), Basis.from_scale(Vector3(0.34, 0.2, 0.34)), Color(0.32, 0.3, 0.34))
			_solid(solids, at(z.pos, 0.34), Basis(Vector3.UP, clock).scaled(Vector3(0.12, 0.2, 0.12)), Color(1.4, 0.6, 0.25), 1.0)
			_flat(LIGHT, at(z.pos), 1.1 + 0.2 * sin(clock * 5.0 + z.pos.x), Color(1.0, 0.45, 0.15, 0.5), 1.0)
			continue
		if z.kind == "blizzard":
			# Snow driven round in a circle over frozen ground.
			var there := minf(1.0, minf((z.life - z.t) * 4.0 + 0.3, z.t * 2.0))
			var c: Color = _hue(z.el, BONEDUST)
			_flat(DISC, at(z.pos), r, Color(c, 0.2 * there), 0.5)
			_flat(RING, at(z.pos), r, Color(c, 0.6 * there), 0.6, 0.03)
			for i in 3:
				_arc(at(z.pos, 0.4 + 0.6 * i), r * (0.95 - 0.22 * i), clock * (5.0 + i) + i * 2.0, 3.6, 0.3, Color(c, 0.4 * there), 1.0, Vector3.UP, i * 0.3)
			for i in 14:
				var k := fposmod(clock * 1.3 + i * 0.37, 1.0)
				var a: float = i * 2.4 + clock * 2.2
				var spot := at(z.pos, 3.2 * (1.0 - k)) + Vector3(cos(a), 0, sin(a)) * r * (0.2 + 0.75 * fposmod(i * 0.618, 1.0))
				_solid(solids, spot, Basis(Vector3(1, 0.4, 0.2).normalized(), clock * 6.0 + i).scaled(Vector3(0.07, 0.2, 0.07)), Color(c.lightened(0.3), 1.0), 0.6)
			continue
		if z.kind == "cloud":
			var there := minf(1.0, minf((z.life - z.t) * 4.0 + 0.3, z.t * 2.0))
			if z.el != "poison":
				var c: Color = _hue(z.el, BONEDUST)
				_flat(DISC, at(z.pos), r, Color(c, 0.18 * there), 0.4)
				_flat(RING, at(z.pos), r, Color(c, 0.5 * there), 0.6, 0.02)
				for i in 5:
					var a: float = TAU * i / 5.0 + clock * 0.4 + z.pos.x
					_bill(SMOKE, at(z.pos, 0.7) + Vector3(cos(a), 0.15 * sin(clock * 2.0 + i), sin(a)) * r * 0.5, r * 0.62, Color(c, 0.36 * there), 0.25, 0.0, a, i * 0.2)
				continue
			_flat(DISC, at(z.pos), r, Color(0.35, 0.6, 0.15, 0.2 * there), 0.4)
			_flat(RING, at(z.pos), r, Color(0.6, 0.95, 0.3, 0.5 * there), 0.6, 0.02)
			for i in 5:
				var a: float = TAU * i / 5.0 + clock * 0.4 + z.pos.x
				_bill(SMOKE, at(z.pos, 0.7) + Vector3(cos(a), 0.15 * sin(clock * 2.0 + i), sin(a)) * r * 0.5, r * 0.62, Color(0.45, 0.75, 0.2, 0.42 * there), 0.25, 0.0, a, i * 0.2)
			continue
		_flat(DISC, at(z.pos), r, Color(0.2, 0.75, 0.4, 0.13), 0.6)
		_flat(RUNE, at(z.pos), r, Color(0.45, 1.0, 0.6, 0.55), 0.8, -clock * 1.6)
		for i in 3:
			_arc(at(z.pos, 0.15), r * (1.0 - fmod(z.t * 0.9 + i / 3.0, 1.0) * 0.7), -clock * 9.0 + i * 2.1, 2.6, 0.5, Color(0.45, 1.0, 0.6, 0.6), -1.0)
	for s in sim.strikes:
		if s.life > 0.15:
			var c: Color = TINTS.get(s.el, BONEDUST)
			var r: float = s.r / U
			_flat(RUNE if s.r > 90.0 and s.el != "phys" else RING, at(s.pos), r, Color(c, 0.6), 0.8, clock if s.r > 90.0 else 0.03)
			_flat(LIGHT, at(s.pos), r * (1.0 - s.t / s.life), Color(c, 0.55), 1.0)
	# An item on the ground stands in a beam of its rarity. Better ones have a taller and wider beam.
	for s in sim.spoils:
		if _seen(s.pos):
			var g: int = s.item.kind
			var c: Color = Look.GRADES[g]
			var p := at(s.pos)
			var high := (1.6 + 1.1 * g) * minf(1.0, s.t * 3.0)
			_flat(RING, p, 0.5 + 0.08 * g, Color(c, 0.85), 0.4, 0.07)
			_flat(LIGHT, p, 1.1 + 0.3 * g, Color(c, 0.5), 1.0)
			if not s.pull:
				_line(p, p + Vector3(0, high, 0), 0.5 + 0.12 * g, Color(c, 0.75))
				_line(p, p + Vector3(0, high * 0.8, 0), 0.16, Color(c.lightened(0.25), 0.8))
			_solid(solids, p + Vector3(0, 0.45, 0), Basis(Vector3.UP, clock * 1.6 + s.pos.x) * Basis(Vector3.RIGHT, 0.6) * Basis.from_scale(Vector3(0.2, 0.2, 0.2)), c, 0.35)
	for o in sim.orbs:
		if _seen(o.pos):
			var size := 0.15 + minf(o.xp, 8) * 0.018
			var p := at(o.pos, 0.42 + sin(clock * 3.0 + o.pos.x) * 0.08)
			_solid(solids, p, Basis(Vector3.UP, clock * 2.0 + o.pos.y).scaled(Vector3(size * 0.75, size * 1.3, size * 0.75)), Color(0.35, 0.78, 1.0), 0.45)
			_flat(LIGHT, at(o.pos), size * 3.2, Color(0.2, 0.6, 0.9, 0.35), 1.0)

## Everything of a trial that lies on the floor. Red burns, the light of a candle is safe.
## Auras burn as small candles that circle the hero's feet, each on a thin ring of its colour.
## A hex is a wide pale ring: enemies inside are weakened.
const VIGILS := {"v_haste": Color(1.0, 0.85, 0.5), "v_eye": Color(0.95, 0.95, 0.85), "v_mind": Color(0.6, 0.75, 1.0), "v_stone": Color(0.7, 0.72, 0.78), "v_mend": Color(1.0, 0.72, 0.6), "v_pale": Color(0.75, 0.88, 1.0),
	"v_mist": Color(0.72, 0.8, 0.84), "v_rot": Color(0.62, 0.78, 0.32), "v_pyre": Color(1.0, 0.5, 0.16), "w_ash": Color(1.0, 0.56, 0.26), "w_ice": Color(0.55, 0.85, 1.0), "w_storm": Color(0.72, 0.78, 1.0)}
func _draw_auras(here: Vector3) -> void:
	var n := 0
	for id in sim.lit:
		if sim.hexes.has(id):
			var r: float = sim.hexes[id] / U
			_flat(RING, here, r, Color(0.86, 0.8, 0.68, 0.42), 0.3, 0.01)
			_flat(RUNE, here, r, Color(0.8, 0.74, 0.62, 0.1), 0.5, clock * -0.12)
			continue
		var c: Color = TEAL if id == "v_bone" else VIGILS.get(id, _hue(id.trim_prefix("v_"), STEEL))
		var a := clock * 1.1 + TAU * n / 4.0
		var r := 1.05 + 0.16 * n
		_flat(RING, here, r, Color(c, 0.5), 0.4, 0.035)
		var p := here + Vector3(cos(a), 0, sin(a)) * r
		_flat(LIGHT, p, 0.6, Color(c, 0.45), 1.0)
		_bill(FLAME, p + Vector3(0, 0.24, 0), 0.32, c, 0.85, 0.1, 0.0, fposmod(n * 0.37 - clock * 0.7, 1.0))
		n += 1
	if sim.lit.has("v_pyre"):
		# Low flames on the edge of the pyre. Its ring is dim, bright red rings belong to danger.
		var far: float = sim.PYRE / U
		var c: Color = _hue(sim.hue_of("v_pyre"), VIGILS.v_pyre)
		_flat(LIGHT, here, far, Color(c, 0.3), 1.0)
		for i in 14:
			var a := TAU * i / 14.0 + clock * 0.25
			_bill(FLAME, here + Vector3(cos(a), 0, sin(a)) * far * (0.93 + 0.05 * sin(clock * 3.0 + i * 1.7)) + Vector3(0, 0.3, 0), 0.42, Color(c, 0.8), 0.85, 0.12, 0.0, fposmod(i * 0.37 - clock * 0.8, 1.0))
	if sim.shell > 0.0:
		# Bones that turn around the hero while the shell holds.
		for i in 7:
			var a := TAU * i / 7.0 - clock * 1.3
			var out := Vector3(cos(a), 0, sin(a))
			_solid(stones, here + out * 0.95 + Vector3(0, 0.95 + 0.12 * sin(clock * 2.0 + i), 0), Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.25) * Basis.from_scale(Vector3(0.07, 0.52, 0.15)), Color(0.86, 0.8, 0.68), 0.15)
	if sim.war_t > 0.0 or sim.iron_t > 0.0 or sim.dread_n > 0:
		_flat(LIGHT, here, 2.6, Color(1.0, 0.75, 0.38, 0.4), 1.0)

func _draw_trial() -> void:
	if sim.boss == null or sim.state == "won":
		return
	var c := at(sim.boss_center)
	if sim.boss.mode == "stun":
		_flat(RUNE, at(sim.boss.pos), 3.0, Color(HOLY, 0.85), 0.8, -clock * 0.8)
		_flat(LIGHT, at(sim.boss.pos), 4.0, Color(HOLY, 0.4), 1.0)
		return
	var t: Dictionary = sim.trial
	if t.is_empty() or t.t == 0.0:
		return
	var r: float = sim.BOSS_ARENA / U
	_dome(at(sim.boss.pos), sim.boss.r / U + 1.3, Color(0.7, 0.75, 0.95, 0.75))
	var near: float = 1.0 - clampf(t.wait / t.warn, 0.0, 1.0)
	var burn := Color(1.0, 0.17, 0.08, 0.34 + 0.24 * near)
	if t.flash > 0.0:
		burn = Color(1.0, 0.45, 0.14, 0.4 + 1.0 * t.flash)
	var pale := Color(HOLY, 0.5)
	match t.kind:
		"sanctuary":
			_flat(DISC, c, r, burn)
			for s in t.spots:
				_flat(DISC, at(s), t.r / U, Color(0.1, 0.09, 0.1, 0.75))
				_flat(RUNE, at(s), t.r / U, Color(HOLY, 0.9), 0.7, clock * 0.5)
				_flat(LIGHT, at(s), t.r / U * 1.3, pale, 1.0)
				_line(at(s), at(s, 7.0), 0.7, Color(HOLY, 0.45))
		"bands":
			for i in 3:
				var far: float = Trials.BANDS[i + 1] / U
				var tint := pale if i == t.pick else burn
				_flat(BAND, c, far, tint, 0.15, Trials.BANDS[i] / Trials.BANDS[i + 1])
				_flat(RING, c, far, Color(HOLY, 0.6), 0.5, 0.008)
		"lanes":
			var n := Vector3(cos(t.angle), 0, sin(t.angle))
			var along := Vector3(n.z, 0, -n.x)
			for i in 8:
				var off: float = ((i + 0.5) * Trials.LANE - sim.BOSS_ARENA) / U
				var long := sqrt(maxf(1.0, r * r - off * off))
				var mid := c + n * off + Vector3(0, 0.04, 0)
				var safe_here: bool = i == t.pick
				marks_below.add(Basis(along * long, n * (Trials.LANE / U * 0.48), Vector3.UP), mid, pale if safe_here else burn, Color(SLAB, 0.15, 0, 0))
				if t.flash > 0.0 and not safe_here:
					# The arrows, from one edge of the arena to the other.
					var k: float = 1.0 - 2.0 * t.flash / 0.45
					for a in 3:
						var p := mid + along * long * k + n * (a - 1) * 1.1 + Vector3(0, 0.9, 0)
						_line(p - along * 2.6, p, 0.16, Color(1.0, 0.8, 0.6))
		"memory":
			var lit := -1
			if t.show > 0.0:
				var e: float = 0.8 * t.rounds + 0.2 - t.show
				if e > 0.0 and fposmod(e, 0.8) < 0.6:
					lit = int(e / 0.8)
			for i in 4:
				var a := (i + 0.5) * PI * 0.5
				var d := Vector3(cos(a), 0, sin(a))
				var edge := Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5))
				_line(c + edge * 1.5 + Vector3(0, 0.1, 0), c + edge * r + Vector3(0, 0.1, 0), 0.16, Color(HOLY, 0.75))
				var tint := Color(0.5, 0.45, 0.42, 0.1)
				if lit >= 0 and lit < t.order.size() and t.order[lit] == i:
					tint = Color(HOLY, 0.75)
				elif t.flash > 0.0:
					tint = pale if i == t.pick else burn
				marks_below.add(Basis(d * r, Vector3(-d.z, 0, d.x) * r, Vector3.UP), c + Vector3(0, 0.04, 0), tint, Color(WEDGE, 0.3, PI * 0.245, 0))
			if t.show <= 0.0:
				# Closes on the boss as the blast comes nearer, and never tells where to go.
				_flat(RING, c, 2.6 + 6.0 * (1.0 - near), Color(1.0, 0.4, 0.25, 0.9), 0.4, 0.03)
		"flood":
			_flat(DISC, c, r, Color(0.42, 0.72, 0.12, 0.56 * minf(1.0, t.t * 0.5)))
			_flat(DISC, at(t.at), t.r / U, Color(0.16, 0.16, 0.2, 0.62))
			_flat(RING, at(t.at), t.r / U, Color(HOLY, 0.95), 0.6, 0.03)
			_flat(LIGHT, at(t.at), t.r / U * 1.2, pale, 1.0)
			_line(at(t.at), at(t.at, 6.0), 0.5, Color(HOLY, 0.35))
			for i in 9:
				var a := i * 2.4 + clock * 0.12
				var p := c + Vector3(cos(a), 0.05, sin(a)) * r * (0.3 + 0.075 * i)
				if p.distance_to(at(t.at)) > t.r / U + 2.0:
					_bill(SMOKE, p + Vector3(0, 0.8, 0), 2.6, Color(0.45, 0.72, 0.2, 0.32), 0.2, 0.0, a, i * 0.11)
		"tether":
			_flat(RING, at(t.at), Trials.CHAIN / U + 0.5, Color(0.8, 0.82, 0.95, 0.8), 0.4, 0.03)
			var from := at(t.at, 1.5)
			var to := hero_node.position + Vector3(0, 0.9, 0)
			for i in 12:
				var k := (i + 0.5) / 12.0
				_solid(solids, from.lerp(to, k) - Vector3(0, sin(PI * k) * 0.6, 0), Basis(Vector3.UP, i * 1.57).scaled(Vector3(0.16, 0.1, 0.22)), Color(0.6, 0.62, 0.7), 0.15)
		"stars":
			for s in t.spots:
				var tint := Color(HOLY, 0.25) if s[1] else Color(1.0, 0.45, 0.25, 0.9)
				_flat(RING, at(s[0]), Trials.STAR / U, tint, 0.5, 0.06)
				if not s[1]:
					_flat(DISC, at(s[0]), Trials.STAR / U * near, Color(1.0, 0.35, 0.18, 0.4))
					var high := at(s[0], 1.2 + 9.0 * (1.0 - near))
					_bill(LIGHT, high, 1.5, Color(HOLY, 0.95))
					_solid(solids, high, Basis(Vector3.ONE.normalized(), clock * 5.0).scaled(Vector3.ONE * 0.4), Color(1.3, 1.1, 0.7), 1.0)
					_line(at(s[0]), high, 0.14, Color(HOLY, 0.5))
		"still":
			if t.watch:
				_flat(RUNE, c, r * 0.98, Color(1.0, 0.3, 0.2, 0.5), 0.6, 0.0)
				_flat(DISC, c, r, Color(1.0, 0.2, 0.12, 0.13))
				_line(at(sim.boss.pos, 2.4), hero_node.position + Vector3(0, 1.0, 0), 0.12, Color(1.0, 0.35, 0.25, 0.9))
			else:
				_flat(RING, c, r * (0.2 + 0.78 * near), Color(1.0, 0.4, 0.25, 0.7), 0.4, 0.01)

## The sealed ring around the boss's arena, and light over chests and shrines that are still full.
func _draw_goals() -> void:
	if sim.boss == null and sim.fallen == 0 and sim.state != "won":
		var c := at(sim.boss_center)
		var r: float = (sim.BOSS_ARENA + 24.0) / U
		if c.distance_to(focus) < r + 26.0:
			var shut: bool = sim.seals > 0
			var tint := Color(1.0, 0.25, 0.14) if shut else Color(1.0, 0.72, 0.3)
			_flat(RING, c, r, Color(tint, 0.9 if shut else 0.5), 0.5, 0.012)
			_flat(RUNE, c, 7.0, Color(tint, 0.4), 0.7, clock * 0.15)
			if shut:
				for i in 60:
					var a := TAU * i / 60.0
					var p := c + Vector3(cos(a), 0, sin(a)) * r
					if absf(p.x - focus.x) < 24.0 and absf(p.z - focus.z) < 18.0:
						_bill(LIGHT, p + Vector3(0, 0.8, 0), 1.6, Color(1.0, 0.25, 0.12, 0.3), 0.9)
						_bill(FLAME, p + Vector3(0, 0.6, 0), 0.85, Color(1.0, 0.32, 0.12), 0.9, 0.12, 0.0, fposmod(i * 0.37 - clock * 0.7, 1.0))
	for p in sim.prizes:
		if p.used or not _seen(p.pos):
			continue
		var tint: Color = {"chest": Color(1.0, 0.78, 0.35), "might": Color(1.0, 0.36, 0.2), "haste": COLD, "well": TEAL}[p.kind]
		_flat(RING, at(p.pos), 1.5, Color(tint, 0.85), 0.6, 0.05)
		_flat(LIGHT, at(p.pos), 2.4, Color(tint, 0.4), 1.0)
		_bill(LIGHT, at(p.pos, 1.7 + 0.15 * sin(clock * 2.0)), 0.7, Color(tint, 0.75))

## The toll of a bell: a wall of light with one opening. Before it leaves, the opening is already marked.
func _draw_wave(w: Dictionary) -> void:
	var c := at(w.pos)
	if w.wait > 0.0:
		var d := Vector3(cos(w.gap), 0, sin(w.gap))
		marks_below.add(Basis(d * 4.0, Vector3(d.z, 0, -d.x) * 1.1, Vector3.UP), c + d * 5.0 + Vector3(0, 0.05, 0), Color(0.5, 0.95, 1.0, 0.35), Color(DISC, 0.3, 0, 0))
		return
	var r: float = w.r / U
	var gap: float = w.half
	var n := clampi(int(r * 5.0), 16, 56)
	var fade := clampf((18.0 - r) * 0.5, 0.0, 1.0)
	var last := Vector3.ZERO
	for i in n + 1:
		var a: float = w.gap + gap + (TAU - 2.0 * gap) * i / n
		var p := c + Vector3(cos(a) * r, 0.35, sin(a) * r)
		if i > 0 and absf(p.x - focus.x) < 26.0:
			_line(last, p, 0.42, Color(0.35, 0.7, 1.0, 0.55 * fade))
			_line(last, p, 0.13, Color(0.85, 0.96, 1.0, fade))
		last = p
	for side in [-1.0, 1.0]:
		var a: float = w.gap + gap * side
		_bill(LIGHT, c + Vector3(cos(a) * r, 0.5, sin(a) * r), 0.8, Color(0.6, 0.9, 1.0, 0.9 * fade))

func _draw_crowd() -> void:
	for e in sim.enemies:
		if not _seen(e.pos):
			continue
		if e.prop != "":
			_draw_prop(e)
			continue
		var to: Vector2 = sim.pos - e.pos
		if e.mourns:
			to = sim.boss.pos - e.pos if sim.boss else to
			_flat(RING, at(e.pos), 0.8, Color(HOLY, 0.9), 0.8, 0.07)
		if e.kind == sim.WARDEN:
			to = Vector2.from_angle(e.look) * to.length()
		e.yaw = lerp_angle(e.yaw, atan2(to.x, to.y), 0.2) if e.age > 0.05 else atan2(to.x, to.y)
		var sheet: int = SHEET[e.kind]
		var c: Color = KIND_TINT.get(e.kind, TINT[sheet])
		var flash := 0.0
		if e.frozen > 0.0:
			c = Color(0.45, 0.85, 1.5)
		elif e.lit:
			c = Color(1.7, 0.5, 0.3)
			flash = 0.5 if int(e.shoot * 16.0) % 2 == 0 else 0.0
		elif e.kind == sim.BOMBER:
			c = Color(1.45, 0.5, 0.32)
		elif e.burn_t > 0.0:
			c = Color(1.4, 0.75, 0.5)
		elif e.venom > 0.0:
			c = Color(0.65, 1.25, 0.45)
		elif e.chill_t > 0.0:
			c = Color(0.7, 0.98, 1.3)
		if e.flash > 0.0:
			flash = 0.42
		if e.hexed_t > 0.0:
			_flat(RUNE, at(e.pos), 0.85, Color(0.86, 0.8, 0.68, 0.45 * minf(1.0, e.hexed_t)), 0.6, clock * -0.8)
		var clip: Array = Models.WALK
		var loop := true
		var seed: float = (e.get_instance_id() % 97) / 97.0
		var phase: float = clock * PACE[sheet] + seed
		if e.frozen > 0.0:
			phase = seed
		elif e.kind == sim.SPITTER and e.shoot > 2.3:
			clip = Models.ATTACK
			phase = (2.8 - e.shoot) / 0.5
			loop = false
		elif e.kind == sim.ACOLYTE and e.shoot > 2.5:
			clip = Models.ATTACK
			phase = (3.0 - e.shoot) / 0.5
			loop = false
		elif e.kind == sim.CALLER and e.shoot > 5.3:
			clip = Models.ATTACK
			phase = (6.0 - e.shoot) / 0.7
			loop = false
		elif e.wind > 0.0:
			clip = Models.ATTACK
			phase = 0.3 * (1.0 - e.wind / 0.6)
			loop = false
		elif to.length() < 62.0 and e.kind != sim.BOMBER:
			clip = Models.ATTACK
			phase = fposmod(clock * 1.5 + seed, 1.0)
			loop = false
		var size: float = SIZE[sheet] * minf(1.0, 0.2 + e.age * 2.5)
		var p := at(e.pos)
		if not e.chief.is_empty():
			# Minibosses: twice the size, a red ring, and a crown of embers for the second one.
			size *= 2.15 if e.big else 1.85
			_flat(RING, p, 1.7, Color(1.0, 0.35, 0.2, 0.9), 0.5, 0.06)
			_flat(LIGHT, p, 3.0, Color(1.0, 0.3, 0.12, 0.4), 1.0)
			if e.big:
				for i in 3:
					var a := clock * 1.6 + TAU * i / 3.0
					_bill(FLAME, p + Vector3(cos(a) * 1.1, 3.3, sin(a) * 1.1), 0.42, FIRE, 0.8, 0.15, 0.0, i * 0.3)
			if e.elite != "":
				_flat(RUNE, p, 2.1, Color(ELITE, 0.8), 0.9, clock * 0.9)
		elif e.elite != "":
			size *= 1.4
			_flat(RUNE, p, 1.5, Color(ELITE, 0.9), 0.9, clock * 0.9)
			_flat(LIGHT, p, 2.4, Color(ELITE, 0.5), 1.0)
			if e.bears("warding") or e.bears("driving"):
				# How far it shields or drives the others.
				_flat(RING, p, sim.LEAD_R / U, Color(ELITE, 0.45), 0.6, 0.02)
			# How much life an elite has left.
			var k: float = clampf(e.hp / e.max_hp, 0.0, 1.0)
			_line(p + Vector3(-0.8, 2.9, 0), p + Vector3(0.8, 2.9, 0), 0.13, Color(0.05, 0.04, 0.07, 0.9), 0.0)
			_line(p + Vector3(-0.75, 2.9, 0), p + Vector3(-0.75 + 1.5 * k, 2.9, 0), 0.08, Color(0.85, 0.55, 1.0), 0.0)
		if e.voice > 0.0:
			c = Color(1.5, 1.2, 0.7)
			_flat(RING, p, 0.8, Color(HOLY, 0.9), 0.8, 0.07)
			_line(p + Vector3(0, 1.0, 0), at(sim.boss.pos, 1.8), 0.08, Color(HOLY, 0.4))
		if e.kind == sim.ACOLYTE:
			_flat(RING, p, sim.HEAL_R / U, Color(0.4, 0.9, 0.45, 0.22), 0.6, 0.02)
		if e.kind == sim.WARDEN and e.frozen <= 0.0:
			_arc(p + Vector3(0, 0.5, 0), 1.05, e.look + 1.0, 2.0, 0.22, Color(0.75, 0.82, 1.0, 0.65))
		if e.wind > 0.0:
			var way := Vector3(e.aim.x, 0, e.aim.y)
			if e.kind == sim.STALKER and e.chief.is_empty():
				# He only shoots, so his line is thin and long.
				_line(p + Vector3(0, 0.9, 0), p + Vector3(0, 0.9, 0) + way * 13.0, 0.07, Color(1.0, 0.3, 0.2, 0.85))
			else:
				marks_below.add(Basis(way * 4.4, Vector3(way.z, 0, -way.x) * 0.5, Vector3.UP), p + way * 4.4 + Vector3(0, 0.05, 0), Color(1.0, 0.25, 0.15, 0.4), Color(DISC, 0, 0, 0))
		_monster(sheet, p, e.yaw, size, c, clip, phase, loop, flash, 0.86 if e.flash > 0.0 else 1.0)
		if e.lit:
			_flat(DISC, p, sim.BOMB_R / U, Color(0.95, 0.2, 0.12, 0.25))
			_flat(RING, p, sim.BOMB_R / U * 1.05, Color(1.0, 0.42, 0.28), 0.2, 0.05)
		if e.bleed_t > 0.0 and randf() < 0.05:
			mote(p + _any() * 0.3 + Vector3(0, 0.9, 0), Vector3(0, 0.4, 0) + _any(), 0.45, 0.11, Color(0.9, 0.1, 0.07), SPLINTER, 0.5, 9.0)
		if e.shock_t > 0.0 and randf() < 0.3:
			_line(p + _any() * 0.5 + Vector3(0, 1.2, 0), p + _any() * 0.5 + Vector3(0, 0.6, 0), 0.07, Color(0.75, 0.87, 1.0, 0.9))
		if e.frozen > 0.0:
			for i in 3:
				var a := seed * TAU + i * 2.1
				_solid(solids, p + Vector3(cos(a), 0.15, sin(a)) * 0.42, Basis(Vector3(sin(a), 0, -cos(a)), -0.35).scaled(Vector3(0.17, 0.55, 0.17)), Color(0.65, 0.92, 1.0), 0.55)
	for f in sim.fx:
		if f.kind == "die" and _seen(f.pos):
			# Slain monsters are thrown back before they fall apart.
			var k: float = f.t / f.life
			var sheet: int = SHEET[f.who]
			var slide: Vector2 = f.push * 0.3 * (1.0 - (1.0 - k) * (1.0 - k))
			_monster(sheet, at(f.pos + slide, sin(minf(1.0, k * 1.9) * PI) * minf(1.1, f.push.length() / 130.0)), PI / 2 - f.ang, SIZE[sheet], Color(KIND_TINT.get(f.who, TINT[sheet]), clampf(3.0 - 3.0 * k, 0.0, 0.98)), Models.DEATH, k * 1.5, false, 0.6 if k < 0.1 else 0.0)
	var keep := {}
	for g in sim.minions:
		var id: int = g.get_instance_id()
		var want := atan2(g.dir.x, g.dir.y)
		keep[id] = lerp_angle(minion_yaw.get(id, want), want, 0.22)
		_draw_minion(g, keep[id])
	minion_yaw = keep
	# A shade stays where a skill was used and uses it again.
	for s in sim.shades:
		var p := at(s.pos)
		var fade := clampf(s.t * 2.0, 0.0, 1.0)
		var strikes: bool = s.since < 0.4
		_flat(RUNE, p, 1.1, Color(0.66, 0.76, 0.95, 0.5 * fade), 0.7, clock * 0.6)
		_flat(LIGHT, p, 2.0, Color(0.5, 0.62, 0.95, 0.4 * fade), 1.0)
		# Solid and pale. A half clear body would come out as a grid of dots.
		_monster(5, p, atan2(s.dir.x, s.dir.y), 1.0, Color(0.75, 0.95, 1.5, fade), Models.ATTACK if strikes else Models.IDLE, s.since / 0.4 if strikes else clock, not strikes)

## A thing that has to be broken in a trial, with its life above it.
func _draw_prop(e) -> void:
	var p := at(e.pos)
	var size := 1.7 * minf(1.0, 0.2 + e.age * 2.0) * (0.94 if e.flash > 0.0 else 1.0)
	prop_batches[e.prop].add(Basis.from_scale(Vector3.ONE * size), p, Color(1.5, 0.75, 0.6) if e.flash <= 0.0 else Color(2.2, 1.6, 1.3), Color(0.25, 0, 0, 0))
	_flat(RING, p, 1.6, Color(1.0, 0.4, 0.25, 0.95), 0.4, 0.06)
	_flat(LIGHT, p, 2.6, Color(1.0, 0.35, 0.15, 0.5), 1.0)
	if sim.boss:
		_line(p + Vector3(0, 1.4, 0), at(sim.boss.pos, 1.6), 0.1, Color(1.0, 0.4, 0.25, 0.5))
	var k: float = clampf(e.hp / e.max_hp, 0.0, 1.0)
	_line(p + Vector3(-1.05, 3.6, 0), p + Vector3(1.05, 3.6, 0), 0.2, Color(0.05, 0.04, 0.07, 0.95), 0.0)
	_line(p + Vector3(-1.0, 3.6, 0), p + Vector3(-1.0 + 2.0 * k, 3.6, 0), 0.13, Color(1.0, 0.45, 0.3), 0.0)

func _draw_minion(g, yaw: float) -> void:
	var p := at(g.pos)
	var fade := clampf(g.t * 1.5, 0.0, 1.0)
	if g.kind == "totem":
		var size := minf(1.0, g.age * 3.0)
		prop_batches.post_skull.add(Basis(Vector3.UP, 0.3).scaled(Vector3(1.2, 1.2, 1.2) * size), p, Color(1.4, 0.8, 0.6), Color(0, 0, 0, 0))
		var hot := 1.0 if g.since > 0.2 else 1.6
		_bill(FLAME, p + Vector3(0, 1.9 * size, 0), 0.75 * hot, FIRE, 0.8, 0.1, 0.0, fposmod(-clock * 0.8, 1.0))
		_flat(RUNE, p, 1.7, Color(1.0, 0.5, 0.2, 0.5 * fade), 0.8, clock * 0.7)
		_flat(LIGHT, p, 3.2, Color(1.0, 0.45, 0.12, 0.4 * fade), 1.0)
		return
	if g.kind == "decoy":
		# A pale copy that waves at the crowd.
		_flat(RING, p, 1.0, Color(0.8, 0.85, 1.0, 0.8 * fade), 0.7, 0.07)
		_flat(LIGHT, p, 2.6, Color(0.6, 0.7, 1.0, 0.45 * fade), 1.0)
		_monster(5, p, yaw, 0.95, Color(1.3, 1.4, 1.8, 0.75 * fade), Models.ATTACK, fposmod(clock * 0.8, 1.0), false)
		return
	var big: bool = g.kind == "golem"
	var clip: Array = Models.WALK if g.moving else Models.IDLE
	var phase: float = clock * (0.9 if big else 1.5) + (g.get_instance_id() % 97) / 97.0
	var loop := true
	if g.age < 0.6:
		clip = Models.RISE
		phase = g.age / 0.6
		loop = false
	elif g.since < 0.45:
		clip = Models.ATTACK
		phase = g.since / 0.45
		loop = false
	_flat(RING, p, 1.35 if big else 0.75, Color(TEAL, 0.65 * fade), 0.6, 0.07)
	if g.age < 0.6:
		_flat(LIGHT, p, 1.8, Color(TEAL, 0.8 * (1.0 - g.age / 0.6)), 1.0)
	_monster(3 if big else 0, p, yaw, 1.75 if big else 0.78, Color(0.95, 1.7, 1.4, fade) if big else Color(0.42, 1.25, 1.0, fade), clip, phase, loop)

func _draw_air() -> void:
	var here := hero_node.position
	var chest := here + Vector3(0, 1.0, 0)
	for b in sim.bolts:
		_draw_bolt(b)
	if sim.ward_t > 0.0:
		var r: float = 125.0 * sim.area(null) / U
		_dome(here, r, Color(0.45, 0.75, 1.0, 0.8))
		for i in 5:
			_arc(here + Vector3(0, 0.3 + 0.55 * i, 0), r * (1.0 - 0.09 * i), clock * (3.4 + i * 0.5) + i * 1.3, 2.2, 0.28, Color(0.6, 0.85, 1.0, 0.75), 1.0, Vector3.UP, i * 0.2)
	if sim.blades_t > 0.0:
		for p in sim.blade_spots():
			var d: Vector2 = p - sim.pos
			var a := d.angle()
			_arc(here + Vector3(0, 0.85, 0), d.length() / U + 0.5, a, 1.1, 0.3, _hue(sim.hue_of("blades"), Color(0.55, 0.7, 1.0, 0.7)))
			_solid(blades, at(p, 0.85) - Vector3(cos(a), 0, sin(a)) * 0.4, Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, PI / 2) * Basis.from_scale(Vector3(1.2, 1.2, 1.2)), Color(1.0, 1.04, 1.12), 0.25)
	if sim.cyclone_t > 0.0:
		var r: float = 135.0 * sim.area(sim.owner("cyclone")) / U
		for i in 6:
			_arc(here + Vector3(0, 0.15 + 0.42 * i, 0), r * (1.0 - 0.1 * i), clock * (17.0 - i) + i * 1.9, 3.4, 0.36, _hue(sim.hue_of("cyclone"), Color(1.0, 0.86, 0.62, 0.85 - 0.09 * i)), 1.0, Vector3(sin(clock * 5.0 + i) * 0.12, 1, cos(clock * 5.0 + i) * 0.12), i * 0.17)
		if randf() < 0.5:
			mote(here + Vector3(randf_range(-r, r), 0.1, randf_range(-r, r)) * 0.7, Vector3(0, 2.5, 0), 0.5, 0.4, Color(0.6, 0.56, 0.52, 0.3), SMOKE, 0.0)
	if sim.flame_t > 0.0 and sim.state != "dead":
		# The breath: tongues of fire that run outward in a cone.
		var far: float = sim.flame_reach() / U
		var hot: Color = FIRE
		if sim.hue_of("flame") != "":
			hot = _hue(sim.hue_of("flame"), STEEL)
		for i in 16:
			var k := fposmod(clock * 2.6 + i * 0.137, 1.0)
			var a: float = sim.flame_dir.angle() + (fposmod(i * 0.618, 1.0) - 0.5) * 0.95
			_bill(FLAME, chest + Vector3(cos(a), 0, sin(a)) * far * k, 0.35 + 1.1 * k, hot, 0.85, k * 0.8, 0.0, fposmod(i * 0.31, 1.0))
		var ahead := Vector3(sim.flame_dir.x, 0, sim.flame_dir.y)
		_line(chest, chest + ahead * far * 0.7, 0.35, Color(hot.lightened(0.4), 0.7))
		_flat(LIGHT, here * Vector3(1, 0, 1) + ahead * far * 0.55, far * 0.6, Color(hot, 0.5), 1.0)
	if sim.has("orbit") and sim.state != "dead":
		for spot in sim.orbit_spots():
			var d: Vector2 = spot - sim.pos
			prop_batches.skull.add(Basis(Vector3.UP, -d.angle()).scaled(Vector3.ONE * 0.55), at(spot, 0.8), Color(0.6, 1.3, 1.1), Color(0.3, 0, 0, 0))
			_bill(LIGHT, at(spot, 1.0), 0.8, Color(TEAL, 0.7))
	if not sim.banner.is_empty():
		var b := at(sim.banner.pos)
		prop_batches.post_skull.add(Basis.from_scale(Vector3.ONE * 1.3), b, Color(1.1, 0.8, 0.6), Color(0, 0, 0, 0))
		_line(b + Vector3(0.1, 2.9, 0), b + Vector3(1.5, 2.75 + 0.12 * sin(clock * 5.0), 0), 0.5, Color(0.75, 0.14, 0.1, 1.0), 0.0)
	if sim.ghost_t > 0.0:
		_dome(here + Vector3(0, 0.7, 0), 1.3, Color(0.6, 0.7, 1.0, 0.5))
		if randf() < 0.5:
			mote(chest + _any() * 0.4, Vector3(0, 0.6, 0), 0.5, 0.5, Color(0.6, 0.7, 1.0, 0.4), SMOKE, 0.6)
	if sim.has("wisp") and sim.state != "dead":
		var w: Vector2 = sim.wisp_spot() - sim.pos
		var p := here + Vector3(w.x / U, 2.2 + sin(clock * 2.3) * 0.2, 0.3)
		_bill(LIGHT, p, 0.9, Color(0.4, 0.95, 0.9, 0.9))
		_bill(DISC, p, 0.13, Color.WHITE)
	if sim.has("stone") and sim.stone_next <= 0.0 and sim.state != "dead":
		_dome(here + Vector3(0, 0.6, 0), 1.25, Color(0.85, 0.78, 0.6, 0.4))
	if sim.empowered:
		_bill(LIGHT, chest + Vector3(sim.facing.x, 0, sim.facing.y) * 0.6, 0.9, Color(1.0, 0.8, 0.4, 0.8))
	for s in sim.strikes:
		if s.life < 0.3:
			continue
		var p := fall_spot(s)
		if s.look == "sword":
			_solid(blades, at(s.pos, s.t / s.life * 13.0 + 0.2) + Vector3(0, 1.3, 0), Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, s.pos.x) * Basis.from_scale(Vector3.ONE * 1.8), Color(1.0, 1.04, 1.12), 0.25)
			_line(at(s.pos, s.t / s.life * 13.0 + 1.5), at(s.pos, s.t / s.life * 13.0 + 5.5), 0.22, Color(0.6, 0.75, 1.0, 0.5))
		elif s.look == "pod":
			# Falls first, then swells on the ground until it bursts.
			var k: float = 1.0 - s.t / s.life
			var c: Color = _hue(s.el, BONEDUST)
			var size := 0.3 + 0.45 * maxf(0.0, k - 0.3) + (0.05 * sin(clock * 24.0) if k > 0.7 else 0.0)
			var spot := at(s.pos, 0.3 + 9.0 * maxf(0.0, 0.3 - k) / 0.3)
			_solid(stones, spot, Basis(Vector3.UP, s.pos.x).scaled(Vector3(size, size * 1.15, size)), Color(c.darkened(0.35), 1.0), 0.35)
			_bill(LIGHT, spot, size * 2.4, Color(c, 0.35 + 0.5 * k))
		elif s.el == "fire" or (s.el in ["cold", "poison"] and s.life >= 0.5):
			var size: float = clampf(s.r / U * 0.19, 0.4, 1.3)
			var hot: bool = s.el == "fire"
			_solid(stones if hot else solids, p, Basis(Vector3(1, 0.4, 0.2).normalized(), clock * 7.0).scaled(Vector3(size, size * 0.85, size * 1.1)), Color.WHITE if hot else Color(TINTS[s.el], 1.0), 0.0 if hot else 0.6, 1.0 if hot else 0.0)
			_bill(LIGHT, p, size * 3.4, Color(1.0, 0.45, 0.12, 0.9) if hot else Color(TINTS[s.el], 0.9))
			_line(p, p + Vector3(5.0, 14.0, -3.0).normalized() * size * 7.0, size * 0.9, Color(1.0, 0.5, 0.15, 0.8) if hot else Color(TINTS[s.el], 0.7))
		elif s.el == "light":
			_bill(LIGHT, p, 1.5, Color(SPARK, 0.9))
			_line(p, p + Vector3(5.0, 14.0, -3.0).normalized() * 4.5, 0.3, Color(SPARK, 0.8))
			_solid(solids, p, Basis(Vector3.ONE.normalized(), clock * 9.0).scaled(Vector3.ONE * 0.45), Color(0.85, 0.92, 1.3), 1.0)
	for f in sim.fx:
		_draw_effect(f, here, chest)
	for s in sim.shots:
		var p := at(s.pos, 0.8)
		if s.seek:
			# Orbs that follow are blue and trail light, so they are never taken for a straight shot.
			var way := Vector3(s.v.x, 0, s.v.y).normalized()
			_line(p - way * 1.5, p, 0.3, Color(0.35, 0.6, 1.0, 0.7))
			_bill(LIGHT, p, 1.0, Color(0.3, 0.55, 1.0, 0.95))
			_bill(DISC, p, 0.3, Color(0.6, 0.85, 1.0), 0.0)
			_flat(LIGHT, at(s.pos), 0.9, Color(0.2, 0.45, 1.0, 0.4), 1.0)
			continue
		_bill(LIGHT, p, 0.85, Color(1.0, 0.25, 0.12, 0.9))
		_bill(DISC, p, 0.27, Color(1.0, 0.5, 0.32), 0.0)
		_bill(DISC, p, 0.14, Color(1.0, 0.94, 0.85), 0.0)
		_flat(LIGHT, at(s.pos), 0.8, Color(1.0, 0.25, 0.1, 0.4), 1.0)

func _draw_bolt(b: Dictionary) -> void:
	var p := at(b.pos, 0.95)
	var dir := Vector3(b.v.x, 0, b.v.y).normalized()
	if b.blast > 0.0 and b.el != "fire":
		var size: float = 0.24 * b.size
		var c: Color = _hue(b.el, BONEDUST)
		_solid(solids, p, Basis(Vector3(0.3, 1, 0.2).normalized(), clock * 9.0).scaled(Vector3(size, size * 1.35, size)), Color(c, 1.0), 0.7)
		_bill(LIGHT, p, size * 4.2, Color(c, 0.85))
		_line(p - Vector3(b.v.x, 0, b.v.y) * 0.07 / U * 2.0, p, size * 1.2, Color(c, 0.75))
		_flat(LIGHT, at(b.pos), size * 6.0, Color(c, 0.35), 1.0)
	elif b.blast > 0.0 and looks > 0:
		var size: float = 0.34 * b.size
		puffs.add(Basis(dir.cross(Vector3.UP), clock * 7.0).scaled(Vector3.ONE * size), p, FIRE, Color(0.0, fposmod(clock * 0.3 + b.pos.x * 0.01, 1.0), 1.0, 0.42))
		var side := dir.cross(Vector3.UP)
		for i in 5:
			var out := side * cos(TAU * i / 5.0 + clock * 6.0) + Vector3.UP * sin(TAU * i / 5.0 + clock * 6.0)
			_tongue(p + out * size * 0.45, -dir + out * 0.22, size * (3.6 if i % 2 == 0 else 2.7), size * 1.15, FIRE, i * 0.21, 0.2)
		_bill(LIGHT, p, size * 4.0, Color(1.0, 0.42, 0.1, 0.75))
		_flat(LIGHT, at(b.pos), size * 5.0, Color(1.0, 0.4, 0.1, 0.4), 1.0)
	elif b.blast > 0.0:
		var size: float = 0.24 * b.size
		_solid(stones, p, Basis(Vector3(0.3, 1, 0.2).normalized(), clock * 9.0).scaled(Vector3.ONE * size), Color(1.0, 0.92, 0.72), 1.0)
		_bill(LIGHT, p, size * 4.4, Color(1.0, 0.42, 0.1, 0.9))
		_line(p - Vector3(b.v.x, 0, b.v.y) * 0.07 / U * 2.0, p, size * 1.4, Color(1.0, 0.5, 0.15, 0.85))
		_flat(LIGHT, at(b.pos), size * 6.0, Color(1.0, 0.4, 0.1, 0.35), 1.0)
	elif b.look == "hammer":
		var turn := clock * 15.0
		_solid(stones, p, Basis(Vector3.UP, -turn).scaled(Vector3(0.5, 0.3, 0.3) * b.size), Color(0.75, 0.72, 0.85), 0.15)
		_line(p, p + Vector3(cos(turn), 0, sin(turn)).rotated(Vector3.UP, PI / 2) * 0.9 * b.size, 0.09, Color(0.5, 0.36, 0.24), 0.0)
		_arc(p, 0.95 * b.size, turn, 2.6, 0.35, _hue(b.el, Color(1.0, 0.86, 0.6, 0.8)))
	elif b.look == "spark":
		# Runs along the ground with a short crooked tail.
		var c: Color = _hue(b.el, STEEL)
		var low := at(b.pos, 0.35)
		_bolt(low - dir * 1.5, low, 1.0, 0.09, false)
		_bill(LIGHT, low, 0.85 * b.size, Color(c, 0.9))
		_bill(DISC, low, 0.15 * b.size, Color(c.lightened(0.6), 1.0))
		_flat(LIGHT, at(b.pos), 1.3 * b.size, Color(c, 0.4), 1.0)
	elif b.look == "spear":
		var c: Color = _hue(b.el, STEEL)
		_solid(solids, p, Basis(dir * 1.15 * b.size, Vector3(0, 0.13, 0), Vector3(-dir.z, 0, dir.x) * 0.13), Color(c.lightened(0.25), 1.0), 0.8)
		_line(p - dir * 3.0, p, 0.24 * b.size, Color(c, 0.6))
		_bill(LIGHT, p, 0.9 * b.size, Color(c, 0.6))
	elif b.look == "ball":
		var size: float = 0.5 * b.size
		_bill(LIGHT, p, size * 4.2, _hue(b.el, Color(0.45, 0.6, 1.0, 0.9)))
		_bill(DISC, p, size * 0.8, Color(0.85, 0.93, 1.0))
		for i in 3:
			_bolt(p, p + _any().normalized() * size * 2.6, 0.9, 0.07, false)
		_flat(LIGHT, at(b.pos), size * 6.0, Color(0.4, 0.55, 1.0, 0.5), 1.0)
	elif b.look == "soul":
		var c := Color(0.38, 0.98, 0.88) if b.el == "cold" else _hue(b.el, STEEL)
		_line(p - dir * 1.3, p, 0.26 * b.size, Color(c, 0.6))
		_bill(LIGHT, p, 0.75 * b.size, Color(c, 0.9))
		_bill(DISC, p, 0.17 * b.size, Color(0.92, 1.0, 0.98))
	elif b.look == "axe":
		var turn := clock * 19.0
		_solid(axes, p, Basis(Vector3.UP, -turn) * Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI / 2) * Basis.from_scale(Vector3.ONE * 1.25 * b.size), Color(1.2, 1.15, 1.1), 0.25)
		_arc(p, 0.95 * b.size, turn, 3.6, 0.4, _hue(b.el, Color(1.0, 0.78, 0.45, 0.9)))
	elif b.look == "orb" and looks > 0:
		var size: float = 0.5 * b.size
		var c: Color = _hue(b.el, COLD)
		var turn := Basis(Vector3(0.2, 1, 0.1).normalized(), clock * 4.0)
		for i in 14:
			# Crystals on every side of a ball, long and short in turn.
			var h := 1.0 - 2.0 * (i + 0.5) / 14.0
			var a := i * 2.4
			var way := turn * Vector3(cos(a) * sqrt(1.0 - h * h), h, sin(a) * sqrt(1.0 - h * h))
			_ice(p + way * size * 0.1, way, size * (1.7 if i % 3 == 0 else 1.15), size * 0.75, c)
		for i in 5:
			var a := clock * -3.2 + TAU * i / 5.0
			var spot := p + Vector3(cos(a), 0.25 * sin(clock * 3.0 + i * 2.0), sin(a)) * size * 2.5
			_ice(spot, Vector3(-sin(a), 0.3, cos(a)), size * 0.7, size * 0.3, c.lightened(0.2))
		_bill(LIGHT, p, size * 3.6, Color(c, 0.6))
		_flat(LIGHT, at(b.pos), size * 5.5, Color(c, 0.45), 1.0)
		_flat(RING, at(b.pos), size * (2.4 + 0.2 * sin(clock * 5.0)), Color(c, 0.4), 0.8, 0.05)
	elif b.look == "orb":
		var size: float = 0.42 * b.size
		_solid(solids, p, Basis(Vector3(0.2, 1, 0.1).normalized(), clock * 5.0).scaled(Vector3.ONE * size), Color(0.6, 0.9, 1.15), 0.7)
		_solid(solids, p, Basis(Vector3(1, 0.3, 0).normalized(), -clock * 6.0).scaled(Vector3.ONE * size * 0.95), Color(0.75, 0.95, 1.2), 0.7)
		_bill(LIGHT, p, size * 4.0, _hue(b.el, Color(0.4, 0.75, 1.0, 0.85)))
		_flat(LIGHT, at(b.pos), size * 6.0, Color(0.3, 0.65, 1.0, 0.45), 1.0)
	elif b.look == "ice" and looks > 0:
		var c: Color = _hue(b.el, COLD)
		_ice(p - dir * 0.35, dir, 0.95, 0.3, c.lightened(0.15))
		_line(p - dir * 1.3, p, 0.13, Color(c, 0.7))
	elif b.look == "ice":
		_solid(solids, p, Basis(dir * 0.42, Vector3(0, 0.09, 0), Vector3(-dir.z, 0, dir.x) * 0.09), Color(0.7, 0.95, 1.2), 0.8)
		_line(p - dir * 1.1, p, 0.12, Color(0.45, 0.8, 1.0, 0.7))
	elif b.main != null and "spirit" in b.main.supports:
		# Spirit Blade: a flying cut.
		_arc(p - dir * 1.0, 1.35 * b.size, atan2(dir.z, dir.x) + 0.95, 1.9, 0.5, _hue(b.el, Color(0.6, 0.82, 1.0, 1.0)))
		_arc(p - dir * 1.0, 1.35 * b.size, atan2(dir.z, dir.x) - 0.95, 1.9, 0.5, _hue(b.el, Color(0.6, 0.82, 1.0, 1.0)), -1.0)
	else:
		# The tail grows with speed, so fast and slow projectiles look different.
		_line(p - Vector3(b.v.x, 0, b.v.y) / U * 0.075, p, 0.13 * b.size, _hue(b.el, Color(0.85, 0.9, 0.8, 0.9)))
		_solid(solids, p, Basis(dir * 0.5 * b.size, Vector3(0, 0.07, 0), Vector3(-dir.z, 0, dir.x) * 0.07), Color(_hue(b.el, Color(0.95, 1.0, 0.9)).lightened(0.35), 1.0), 0.8)

func _draw_effect(f: Dictionary, here: Vector3, chest: Vector3) -> void:
	var k: float = f.t / f.life
	var fade := 1.0 - k
	var out := 1.0 - fade * fade
	var r: float = f.r / U
	var grow := r * (0.45 + 0.55 * out)
	var p := at(f.pos)
	match f.kind:
		"slash":
			# Swings alternate sides and planes, so a chain of attacks reads as a rhythm.
			var side := -1.0 if blows % 2 == 0 else 1.0
			var head: float = f.ang + side * lerpf(-1.3, 1.35, minf(1.0, k * 1.8))
			var lean := Vector3(cos(f.ang), 0, sin(f.ang)) * 0.28 * side
			var look: String = f.get("look", "phys")
			if look == "basic":
				_arc(chest, r, head, 2.0, 0.3, Color(0.85, 0.85, 0.9, fade * 0.7), side, Vector3.UP + lean, fposmod(f.pos.x, 1.0))
				return
			if look == "light":
				_arc(chest, r, head, 2.7, 0.55, Color(0.62, 0.74, 1.0, fade * 1.3), side, Vector3.UP + lean, fposmod(f.pos.x, 1.0))
				var ahead := Vector3(cos(f.ang), 0, sin(f.ang))
				for i in 3:
					_bolt(chest, chest + ahead.rotated(Vector3.UP, (i - 1) * 0.55) * r, fade, 0.12, false)
				return
			_arc(chest, r, head, 2.7, 0.55, _hue(look, Color(1.0, 0.9, 0.7, fade * 1.2)), side, Vector3.UP + lean, fposmod(f.pos.x, 1.0))
			_arc(chest, r * 0.8, head - side * 0.12, 1.8, 0.25, Color(0.6, 0.75, 1.0, fade * 0.7), side, Vector3.UP + lean, 0.4)
		"spin":
			var head: float = f.ang + TAU * k * 1.1
			if f.get("look", "") == "basic":
				_arc(p + Vector3(0, 0.9, 0), r, head, 3.0, 0.25, Color(0.85, 0.85, 0.9, fade * 0.7), 1.0, Vector3(0.1, 1, 0.08), 0.1)
				return
			var look: String = f.get("look", "phys")
			_arc(p + Vector3(0, 0.9, 0), r, head, 4.6, 0.4, _hue(look, Color(1.0, 0.72, 0.45, fade * 1.25)), 1.0, Vector3(0.1, 1, 0.08), 0.1)
			_arc(p + Vector3(0, 0.7, 0), r * 0.75, head - 0.5, 3.4, 0.3, _hue(look, Color(1.0, 0.5, 0.3, fade * 0.8)), 1.0, Vector3(-0.08, 1, 0.1), 0.6)
		"flick":
			_line(at(f.from, 1.0), at(f.pos, 1.0), 0.34 * fade, _hue(f.el, Color(0.65, 0.6, 1.0, fade)))
			if looks > 0:
				var side := (at(f.pos) - at(f.from)).cross(Vector3.UP).normalized() * 0.3
				for i in [-1.0, 1.0]:
					_line(at(f.from, 0.7 + 0.3 * i).lerp(p, 0.15) + side * i, at(f.pos, 1.0 + 0.3 * i) + side * i, 0.1 * fade, _hue(f.el, Color(0.85, 0.8, 1.0, fade)))
				_arc(chest, r * 1.05, f.ang + PI + lerpf(-1.6, 1.6, minf(1.0, k * 2.0)), 2.4, 0.42, _hue(f.el, Color(0.62, 0.5, 1.0, fade * 1.2)), -1.0, Vector3(sin(f.ang * 5.0) * 0.8, 1, cos(f.ang * 3.0) * 0.8), 0.7)
			var head: float = f.ang + lerpf(-1.6, 1.6, minf(1.0, k * 2.0))
			_arc(chest, r * 0.95, head, 2.8, 0.5, _hue(f.el, Color(0.75, 0.72, 1.0, fade * 1.3)), 1.0, Vector3(cos(f.ang * 3.0) * 0.5, 1, sin(f.ang * 2.0) * 0.4), 0.3)
		"beam":
			var dir := Vector3(cos(f.ang), 0, sin(f.ang))
			var w: float = f.w / U
			_line(p + Vector3(0, 0.95, 0), p + Vector3(0, 0.95, 0) + dir * r, w * 1.5 * fade, _hue(f.el, Color(0.8, 0.85, 0.95, fade)))
			_line(p + Vector3(0, 0.95, 0), p + Vector3(0, 0.95, 0) + dir * r, w * 0.6 * fade, Color(1.0, 0.95, 0.75, fade))
			marks_below.add(Basis(dir * r * 0.5, Vector3(dir.z, 0, -dir.x) * w * 1.6, Vector3.UP), p + dir * r * 0.5 + Vector3(0, 0.06, 0), _hue(f.el, Color(0.7, 0.75, 0.85, 0.9 * fade)), Color(BEAM, 1, 0, 0))
			_bill(LIGHT, p + Vector3(0, 0.95, 0) + dir * 0.6, w * 2.6, _hue(f.el, Color(0.8, 0.85, 0.95, fade)))
		"wave":
			_flat(RING, p, grow, Color(1.0, 0.75, 0.4, fade), 0.8, 0.07)
			_dome(p, grow, Color(1.0, 0.65, 0.3, 0.9 * fade))
			_arc(p + Vector3(0, 0.25, 0), grow, clock * 4.0, 6.0, 0.3, Color(1.0, 0.75, 0.4, fade))
		"fire":
			_flat(LIGHT, p, grow * 1.5, Color(1.0, 0.36, 0.08, fade), 1.0)
			_bill(LIGHT, p + Vector3(0, 0.6, 0), grow * 1.3, Color(1.0, 0.75, 0.35, fade * fade))
			_flat(RING, p, grow, Color(1.0, 0.6, 0.25, fade), 0.9, 0.05)
			if f.r >= 112.0 and looks == 0:
				_dome(p, grow, Color(1.0, 0.5, 0.18, 1.2 * fade))
				for i in 6:
					var a: float = TAU * i / 6.0 + f.pos.x
					_bill(FLAME, p + Vector3(cos(a), 0.3 + out * 0.5, sin(a)) * grow * 0.55, r * 0.42, FIRE, 0.75, k, 0.0, fposmod(i * 0.31 + f.pos.y, 1.0))
		"rot":
			_flat(LIGHT, p, grow * 1.3, Color(ROT, 0.7 * fade), 1.0)
			_flat(RING, p, grow, Color(0.75, 1.0, 0.45, fade), 0.8, 0.06)
			for i in 5:
				var a: float = TAU * i / 5.0 + f.pos.x
				_bill(SMOKE, p + Vector3(cos(a), 0.35 + out * 0.6, sin(a)) * grow * 0.5, r * 0.5, Color(0.5, 0.85, 0.2, 0.55 * fade), 0.3, k, a, i * 0.2)
		"frost":
			_flat(LIGHT, p, grow * 1.35, Color(0.35, 0.72, 1.0, 0.9 * fade), 1.0)
			_flat(RING, p, grow, Color(0.7, 0.93, 1.0, fade), 0.8, 0.06)
			# Ice breaks out of the ground in a crown and sinks back.
			var rise := sin(minf(1.0, k * 1.25) * PI)
			# Small bursts come in numbers, so they get one ring only.
			for ring in (2 if f.r >= 100.0 else 1):
				var n := 9 + ring * 5
				for i in n:
					var a: float = TAU * (i + 0.5 * ring) / n + f.pos.x
					var d := Vector3(cos(a), 0, sin(a))
					var h := (0.75 + 0.35 * sin(i * 7.3)) * rise * minf(1.4, r * 0.35)
					if looks > 0:
						_ice(p + d * r * (0.45 + 0.38 * ring) - Vector3(0, 0.1, 0), Vector3.UP + d * (0.45 + 0.2 * ring), h * 2.1, 0.62, COLD)
						continue
					_solid(solids, p + d * r * (0.5 + 0.38 * ring), Basis(d.cross(Vector3.UP), 0.45) * Basis.from_scale(Vector3(0.24, h * 1.5, 0.24)), Color(0.62, 0.9, 1.1), 0.5)
		"shock":
			_flat(LIGHT, p, grow * 1.4, Color(0.4, 0.55, 1.0, fade), 1.0)
			_flat(RING, p, grow, Color(0.7, 0.82, 1.0, fade), 1.0, 0.05)
			_bolt(p + Vector3(2.0, 13.0, -2.0), p, fade, 0.2)
			for i in 4:
				var a: float = TAU * i / 4.0 + f.pos.x
				_bolt(p + Vector3(0, 0.2, 0), p + Vector3(cos(a), 0.05, sin(a)) * grow, fade, 0.09, false)
		"burst", "slam":
			_flat(RING, p, grow, Color(1.0, 0.45, 0.3, fade) if f.kind == "slam" else Color(0.95, 0.88, 0.75, fade), 0.6, 0.08)
			_flat(LIGHT, p, grow * 1.2, Color(1.0, 0.35, 0.15, 0.7 * fade) if f.kind == "slam" else Color(0.9, 0.75, 0.5, 0.5 * fade), 1.0)
			if f.r > 120.0:
				# Slabs of stone jump out of the ground.
				var rise := sin(minf(1.0, k * 1.4) * PI)
				for i in 10:
					var a: float = TAU * i / 10.0 + f.pos.y
					var d := Vector3(cos(a), 0, sin(a))
					_solid(solids, p + d * r * (0.35 + 0.05 * (i % 5) * 2.0), Basis(d.cross(Vector3.UP), 0.5) * Basis.from_scale(Vector3(0.42, 1.1 * rise, 0.3)), Color(0.5, 0.48, 0.55))
		"spikes":
			# Bone spears shoot out of the ground and sink again.
			var rise := sin(minf(1.0, k * 1.5 + 0.12) * PI)
			for i in 5:
				var a: float = TAU * i / 5.0 + f.pos.x
				var d := Vector3(cos(a), 0, sin(a))
				_solid(solids, p + d * r * 0.4, Basis(d.cross(Vector3.UP), 0.3) * Basis.from_scale(Vector3(0.15, 1.35 * rise, 0.15)), Color(0.92, 0.88, 0.76), 0.1)
			_flat(RING, p, grow, Color(0.95, 0.9, 0.75, 0.7 * fade), 0.4, 0.06)
		"blood":
			_flat(DISC, p, grow, Color(0.75, 0.05, 0.05, 0.4 * fade))
			_flat(RING, p, grow, Color(1.0, 0.2, 0.14, fade), 0.6, 0.05)
			_arc(p + Vector3(0, 0.4, 0), grow, -clock * 7.0, 5.0, 0.4, Color(1.0, 0.25, 0.18, fade), -1.0)
		"chain":
			_line(chest, at(f.pos, 1.0), 0.1, Color(0.75, 0.78, 0.85, 1.0), 0.1)
			_bill(LIGHT, at(f.pos, 1.0), 0.8, Color(1.0, 0.85, 0.6, 0.8 * fade))
		"zap":
			_bolt(p + Vector3(1.5, 13.0, -1.5), p, fade, 0.17)
			_flat(LIGHT, p, 1.9, Color(0.5, 0.65, 1.0, fade), 1.0)
		"arc":
			_bolt(at(f.from, 1.0), at(f.pos, 1.0), fade, 0.2)
			_bill(LIGHT, at(f.pos, 1.0), 1.0, Color(0.55, 0.7, 1.0, 0.8 * fade))
		"cast":
			# A trigger fired: a candle-coloured rune snaps shut under the hero.
			_flat(RUNE, here * Vector3(1, 0, 1), r * (2.0 - k), Color(1.0, 0.72, 0.3, fade), 0.8, clock * 5.0)
			_arc(chest, r * (1.5 - k), clock * 12.0, 5.0, 0.2, Color(1.0, 0.75, 0.35, fade))
		"dash":
			_flat(RING, p, 0.7 + 1.4 * k, Color(1.0, 0.82, 0.55, 0.7 * fade), 0.5, 0.06)
			if sim.dash_t > 0.0:
				_line(at(f.pos, 0.9), chest, 0.45, Color(1.0, 0.75, 0.4, 0.55))
		"heal":
			_flat(RING, p, grow, Color(0.45, 1.0, 0.5, fade), 0.8, 0.05)
			_flat(LIGHT, p, grow, Color(0.3, 0.9, 0.4, 0.4 * fade), 1.0)
		"call":
			_flat(RUNE, p, r, Color(0.9, 0.4, 0.85, fade), 0.8, clock * 2.0)
		"block":
			_dome(here + Vector3(0, 0.6, 0), r * (1.0 + 0.7 * k) + 0.4, Color(0.95, 0.88, 0.7, 1.4 * fade))
		"hurt":
			_flat(RING, here * Vector3(1, 0, 1), r * (0.6 + k), Color(1, 0.2, 0.14, fade), 0.3, 0.08)

## The powers of an elite above its head, so the player knows what is coming and what can be taken.
func _name_elite(on: Control, area: Vector2, e) -> void:
	var spot := cam.unproject_position(at(e.pos, 3.3))
	if not Rect2(Vector2.ZERO, area).has_point(spot):
		return
	var font: Font = main.hud.Look.strong
	var from := spot - Vector2(110, 0)
	on.draw_string_outline(font, from, powers_of(e), HORIZONTAL_ALIGNMENT_CENTER, 220, 19, 6, Color(0.05, 0.04, 0.05, 0.9))
	on.draw_string(font, from, powers_of(e), HORIZONTAL_ALIGNMENT_CENTER, 220, 19, Color(0.9, 0.78, 1.0))

static func powers_of(e) -> String:
	return Data.ELITES[e.elite].name + (", " + Data.ELITES[e.also].name if e.also != "" else "")

## Drawn on the hud, below everything else there: night at the edges, names of elites and damage numbers.
func draw_dark(on: Control, area: Vector2) -> void:
	on.draw_texture_rect(shade, Rect2(-area * 0.12, area * 1.24), false, Color(0.02, 0.02, 0.05))
	if sim.danger() and sim.state == "run":
		on.draw_texture_rect(shade, Rect2(-area * 0.12, area * 1.24), false, Color(0.65, 0.04, 0.03, 0.9))
	if main.hud.panel == null:
		for e in sim.enemies:
			if e.elite != "" and e.chief.is_empty() and e.hp > 0.0 and e.age > 0.4:
				_name_elite(on, area, e)
	if _calm():
		return
	for f in sim.fx:
		if f.kind != "num":
			continue
		var k: float = f.t / f.life
		var spot := cam.unproject_position(at(f.pos + Vector2(0, 40), 2.0 + 1.0 * (1.0 - (1.0 - k) * (1.0 - k))))
		var px := 30 if f.big else 21
		if f.big and k < 0.2:
			px += int((0.2 - k) * 70.0)
		var fade := clampf(2.5 - 2.5 * k, 0.0, 1.0)
		var from := spot - Vector2(60, 0)
		on.draw_string_outline(main.hud.Look.strong, from, f.text, HORIZONTAL_ALIGNMENT_CENTER, 120, px, 6, Color(0.05, 0.04, 0.05, fade))
		on.draw_string(main.hud.Look.strong, from, f.text, HORIZONTAL_ALIGNMENT_CENTER, 120, px, Color(1.0, 0.75, 0.3, fade) if f.big else Color(TINTS.get(f.get("el", ""), Color(0.95, 0.92, 0.85)).lerp(Color.WHITE, 0.35), fade))

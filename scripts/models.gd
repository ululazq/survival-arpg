extends RefCounted
## Which 3D models and animations the game uses. Read by tools/bake_models.gd and by view.gd.

const DIR := "res://assets/models/"
## Bones with their animations. The dead have a few more, like rising from the ground.
const RIG := "Knight"
const DEAD_RIG := "Skeleton_Warrior"
## Built by tools/make_figures.py. Every hero has one of the same name, and any hero can hold any weapon, since builds are free.
const HEROES := ["reaver", "dancer", "monk", "sniper", "sage", "oath", "binder", "witch", "crow", "alchemist", "anchorite", "crier"]
const DEAD := ["husk", "stalker", "caller", "guard", "keeper", "abbot", "king"]
const FIGURES := HEROES + ["plague", "penitent", "cantor", "flagellant", "brute"] + DEAD
## weapon: its shape in tools/make_figures.py
const WEAPONS := {"sword": "sword", "axe": "axe", "fists": "", "bow": "crossbow", "fire": "staff", "knife": "knife", "hatchet": "hatchet"}
## Crossbows of tools/make_gear.py. They lie along the arm.
const LAID := ["goodbye", "quill"]
## Horde monsters: figure, weapon, walk, attack.
const MONSTERS := [
	["husk", "", "Walking_D_Skeletons", "Unarmed_Melee_Attack_Punch_A"],
	["stalker", "knife", "Running_C", "1H_Melee_Attack_Stab"],
	["caller", "fire", "Walking_A", "Spellcast_Shoot"],
	["guard", "hatchet", "Walking_A", "1H_Melee_Attack_Chop"],
	["penitent", "sword", "Walking_A", "1H_Melee_Attack_Chop"],
	["cantor", "", "Walking_A", "Spellcast_Raise"],
	["flagellant", "fire", "Walking_C", "Spellcast_Raise"],
	["brute", "hatchet", "Running_A", "1H_Melee_Attack_Chop"],
]
## Model of each kind in sim.gd. Bombers share the husk's.
const SHEET := [0, 1, 2, 3, 0, 4, 5, 6, 7]
## Frames kept of each monster animation, one after another in the baked texture: [first, count].
const WALK := [0, 24]
const ATTACK := [24, 18]
const DEATH := [42, 16]
const RISE := [58, 20]
const IDLE := [78, 16]
const FRAMES := 94
## Triangles left after simplifying a monster and its shadow. 220 of them walk at once.
const MONSTER_TRIS := 1900
const SHADOW_TRIS := 500

## Built by tools/make_props.py for medium and high graphics. The others below are KayKit models.
const GOTHIC := ["goth_stone_a", "goth_stone_b", "goth_cross", "goth_mourner", "goth_obelisk", "goth_tomb", "goth_fence", "goth_fence_plain", "goth_fence_broken", "goth_ruin", "goth_chapel", "goth_tree_a", "goth_tree_b",
	"goth_wall", "goth_wall_blind", "goth_wall_window", "goth_wall_broken", "goth_wall_cracked", "goth_wall_gate", "goth_wall_king", "goth_rail", "goth_rail_post",
	"goth_pillar", "goth_pillar_rich", "goth_pier", "goth_stump", "goth_rubble", "goth_barrel", "goth_barrels", "goth_keg", "goth_crates", "goth_bed", "goth_table", "goth_pew",
	"goth_coffin", "goth_candles", "goth_candle", "goth_lamp", "goth_lantern", "goth_brazier", "goth_skull", "goth_skull_candle", "goth_skulls", "goth_skull_post", "goth_ribs", "goth_ribs_big",
	"goth_pumpkin", "goth_pumpkin_face", "goth_weep_a", "goth_weep_b", "goth_gallows", "goth_house", "goth_cage", "goth_anvil", "goth_sphere", "goth_shrine", "goth_altar", "goth_chest"]
const PROPS := ["gravestone", "gravemarker_A", "gravemarker_B", "grave_A", "grave_A_destroyed", "grave_B", "post_skull", "coffin", "bone_A", "skull",
	"ribcage", "shrine_candles", "post_lantern", "lantern_standing", "candle_triple", "fence", "fence_broken", "fence_pillar",
	"tree_dead_small", "tree_dead_medium", "tree_dead_large", "tree_pine_orange_medium", "tree_pine_orange_large", "crypt", "pillar", "plaque_candles",
	"hall_pillar", "hall_pillar_decorated", "hall_wall", "hall_wall_broken", "hall_wall_archedwindow_open", "hall_rubble_large", "hall_rubble_half",
	"hall_table_long_broken", "hall_banner_red", "bench", "shrine", "hall_barrier", "hall_barrier_column", "hall_barrel_large", "hall_barrel_small_stack",
	"hall_box_stacked", "hall_crates_stacked", "hall_keg", "hall_chest_gold", "hall_bed_frame", "hall_table_medium_broken", "hall_wall_cracked", "hall_wall_gated",
	"hall_wall_pillar", "hall_wall_window_closed", "hall_column", "fence_pillar_broken", "pumpkin_orange", "pumpkin_orange_jackolantern",
	"tree_dead_large_decorated", "tree_pine_yellow_large", "tree_pine_yellow_medium", "coffin_decorated", "bone_B", "bone_C", "skull_candle", "path_A", "path_B", "path_C"]

static func rig(figure: String) -> String:
	return DEAD_RIG if figure in DEAD else RIG

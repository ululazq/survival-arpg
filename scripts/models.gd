extends RefCounted
## Which 3D models and animations the game uses. Read by tools/bake_models.gd and by view.gd.

const DIR := "res://assets/models/"
const HERO_FILES := ["Barbarian", "Rogue", "Rogue_Hooded", "Mage", "Knight", "Skeleton_Warrior", "Skeleton_Mage"]
## hero: [model, parts to hide]. Any hero can hold any weapon, since builds are free.
const HEROES := {
	"reaver": ["Barbarian", []],
	"dancer": ["Rogue", ["Rogue_Cape"]],
	"monk": ["Barbarian", ["Barbarian_Hat", "Barbarian_Cape"]],
	"sniper": ["Rogue_Hooded", []],
	"sage": ["Mage", []],
	"oath": ["Knight", []],
	"binder": ["Mage", ["Mage_Hat"]],
}
## weapon: [model that holds it, mesh name]
const WEAPONS := {
	"sword": ["Knight", "1H_Sword"],
	"axe": ["Barbarian", "2H_Axe"],
	"fists": ["", ""],
	"bow": ["Rogue_Hooded", "2H_Crossbow"],
	"fire": ["Mage", "2H_Staff"],
	"knife": ["Rogue_Hooded", "Knife"],
	"hatchet": ["Barbarian", "1H_Axe"],
}
const GEAR := ["1H_Axe", "2H_Axe", "1H_Axe_Offhand", "Barbarian_Round_Shield", "Mug", "1H_Sword", "2H_Sword",
	"1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield", "Spellbook",
	"Spellbook_open", "1H_Wand", "2H_Staff", "Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable"]
## Horde monsters: model, weapon, walk, attack, gear to keep, parts to hide.
const MONSTERS := [
	["Skeleton_Minion", "", "Walking_D_Skeletons", "Unarmed_Melee_Attack_Punch_A"],
	["Skeleton_Rogue", "knife", "Running_C", "1H_Melee_Attack_Stab"],
	["Skeleton_Mage", "fire", "Walking_A", "Spellcast_Shoot"],
	["Skeleton_Warrior", "hatchet", "Walking_A", "1H_Melee_Attack_Chop"],
	["Knight", "sword", "Walking_A", "1H_Melee_Attack_Chop", ["Rectangle_Shield"], ["Knight_Cape"]],
	["Rogue_Hooded", "", "Walking_A", "Spellcast_Raise"],
	["Mage", "fire", "Walking_C", "Spellcast_Raise", [], ["Mage_Hat"]],
	["Barbarian", "hatchet", "Running_A", "1H_Melee_Attack_Chop", [], ["Barbarian_Cape"]],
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

## Built by tools/make_props.py for the graveyard. The others above are the KayKit models.
const GOTHIC := ["goth_stone_a", "goth_stone_b", "goth_cross", "goth_mourner", "goth_obelisk", "goth_tomb", "goth_fence", "goth_fence_plain", "goth_fence_broken", "goth_ruin", "goth_chapel", "goth_tree_a", "goth_tree_b"]
const PROPS := ["gravestone", "gravemarker_A", "gravemarker_B", "grave_A", "grave_A_destroyed", "grave_B", "post_skull", "coffin", "bone_A", "skull",
	"ribcage", "shrine_candles", "post_lantern", "lantern_standing", "candle_triple", "fence", "fence_broken", "fence_pillar",
	"tree_dead_small", "tree_dead_medium", "tree_dead_large", "tree_pine_orange_medium", "tree_pine_orange_large", "crypt", "pillar", "plaque_candles",
	"hall_pillar", "hall_pillar_decorated", "hall_wall", "hall_wall_broken", "hall_wall_archedwindow_open", "hall_rubble_large", "hall_rubble_half",
	"hall_table_long_broken", "hall_banner_red", "bench", "shrine", "hall_barrier", "hall_barrier_column", "hall_barrel_large", "hall_barrel_small_stack",
	"hall_box_stacked", "hall_crates_stacked", "hall_keg", "hall_chest_gold", "hall_bed_frame", "hall_table_medium_broken", "hall_wall_cracked", "hall_wall_gated",
	"hall_wall_pillar", "hall_wall_window_closed", "hall_column", "fence_pillar_broken", "pumpkin_orange", "pumpkin_orange_jackolantern",
	"tree_dead_large_decorated", "tree_pine_yellow_large", "tree_pine_yellow_medium", "coffin_decorated", "bone_B", "bone_C", "skull_candle", "path_A", "path_B", "path_C"]

extends RefCounted
## Game rules only: no nodes, no drawing. Tests run this headless.

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Land = preload("res://scripts/land.gd")
const Trials = preload("res://scripts/trials.gd")
const Elements = preload("res://scripts/elements.gd")
const Loot = preload("res://scripts/loot.gd")
const Forms = preload("res://scripts/forms.gd")

const BOSS_ARENA := 520.0
const SIZE := 15.0          # how wide the hero is for walls and obstacles
const PRIZES := ["chest", "might", "haste", "well"]
const MAX_ENEMIES := 220
const CELL := 48.0
const BOMB_R := 100.0
const MAX_SKELETONS := 14
## Damage factors of supports.
const MORE := {"swift": 0.9, "heavy": 1.4, "multi": 0.75, "faster": 1.2, "slower": 1.35, "focused": 1.4, "tax": 1.5, "knock": 1.15, "seek": 0.9,
	"rite_fire": 1.15, "rite_cold": 1.15, "rite_light": 1.15, "rite_poison": 1.15, "rite_phys": 1.15,
	"purist": 1.35, "steady": 1.45, "clean": 1.4, "ring": 0.7, "restless": 1.2, "breach": 1.1, "grim": 1.35}
const CYCLE := ["fire", "cold", "light"] # order of Restless Element

enum { HUSK, RUNNER, SPITTER, BRUTE, BOMBER, WARDEN, ACOLYTE, CALLER, ZEALOT, DROWNED, SIREN, STALKER, SPLITTER }
const KINDS := [
	{"hp": 20.0, "speed": 78.0, "r": 17.0, "dmg": 9.0, "xp": 1},
	{"hp": 12.0, "speed": 138.0, "r": 13.0, "dmg": 6.0, "xp": 1},
	{"hp": 18.0, "speed": 70.0, "r": 16.0, "dmg": 8.0, "xp": 2},
	{"hp": 95.0, "speed": 58.0, "r": 24.0, "dmg": 17.0, "xp": 6},
	{"hp": 16.0, "speed": 118.0, "r": 16.0, "dmg": 20.0, "xp": 2},
	{"hp": 36.0, "speed": 60.0, "r": 20.0, "dmg": 12.0, "xp": 4},
	{"hp": 24.0, "speed": 78.0, "r": 16.0, "dmg": 6.0, "xp": 4},
	{"hp": 32.0, "speed": 62.0, "r": 17.0, "dmg": 8.0, "xp": 6},
	{"hp": 24.0, "speed": 78.0, "r": 17.0, "dmg": 10.0, "xp": 3},
	{"hp": 30.0, "speed": 66.0, "r": 18.0, "dmg": 9.0, "xp": 2},
	{"hp": 26.0, "speed": 64.0, "r": 16.0, "dmg": 9.0, "xp": 4},
	{"hp": 22.0, "speed": 84.0, "r": 15.0, "dmg": 10.0, "xp": 3},
	{"hp": 60.0, "speed": 64.0, "r": 22.0, "dmg": 13.0, "xp": 4},
]
## Who walks on each map: [kind, seconds before the first one, highest roll that picks it]. The rest are husks.
const HORDE := {
	"graveyard": [[SPITTER, 60.0, 0.14], [RUNNER, 25.0, 0.38], [BOMBER, 70.0, 0.46], [BRUTE, 90.0, 0.52]],
	"abbey": [[ACOLYTE, 40.0, 0.06], [CALLER, 75.0, 0.095], [ZEALOT, 30.0, 0.24], [WARDEN, 40.0, 0.33], [SPITTER, 70.0, 0.39], [BRUTE, 100.0, 0.43]],
	"crypt": [[SIREN, 45.0, 0.07], [DROWNED, 10.0, 0.36], [ACOLYTE, 80.0, 0.40], [BOMBER, 90.0, 0.46], [BRUTE, 100.0, 0.50]],
	"wood": [[STALKER, 35.0, 0.11], [RUNNER, 15.0, 0.36], [SPLITTER, 50.0, 0.45], [CALLER, 90.0, 0.475], [ZEALOT, 70.0, 0.55]],
	"village": [[RUNNER, 10.0, 0.18], [BOMBER, 30.0, 0.32], [DROWNED, 45.0, 0.40], [ACOLYTE, 60.0, 0.45], [BRUTE, 90.0, 0.49]],
	"gaol": [[WARDEN, 15.0, 0.16], [ZEALOT, 40.0, 0.27], [STALKER, 60.0, 0.33], [BRUTE, 80.0, 0.40], [CALLER, 100.0, 0.43]],
	"orchard": [[SIREN, 30.0, 0.09], [SPLITTER, 40.0, 0.20], [RUNNER, 20.0, 0.40], [ACOLYTE, 70.0, 0.45]],
	"causeway": [[RUNNER, 10.0, 0.30], [STALKER, 40.0, 0.41], [ZEALOT, 55.0, 0.52], [SPITTER, 70.0, 0.58]],
	"ossuary": [[SPLITTER, 25.0, 0.14], [BRUTE, 60.0, 0.24], [CALLER, 70.0, 0.29], [SPITTER, 40.0, 0.39], [BOMBER, 90.0, 0.44]],
	"forge": [[BOMBER, 15.0, 0.16], [ZEALOT, 30.0, 0.31], [WARDEN, 60.0, 0.40], [BRUTE, 75.0, 0.48]],
	"observatory": [[SPITTER, 15.0, 0.16], [SIREN, 45.0, 0.26], [CALLER, 65.0, 0.31], [ACOLYTE, 50.0, 0.37], [STALKER, 80.0, 0.45]],
	"bastion": [[WARDEN, 15.0, 0.18], [ZEALOT, 35.0, 0.30], [BRUTE, 60.0, 0.40], [STALKER, 70.0, 0.46], [BOMBER, 85.0, 0.52]],
	"belfry": [[DROWNED, 10.0, 0.28], [SIREN, 35.0, 0.38], [CALLER, 65.0, 0.43], [WARDEN, 50.0, 0.50], [BOMBER, 80.0, 0.55]],
	"moor": [[DROWNED, 10.0, 0.26], [SPLITTER, 35.0, 0.37], [SPITTER, 45.0, 0.46], [BOMBER, 65.0, 0.53], [RUNNER, 20.0, 0.62]],
	"spire": [[SPITTER, 15.0, 0.20], [SIREN, 35.0, 0.30], [ZEALOT, 50.0, 0.40], [CALLER, 65.0, 0.45], [STALKER, 75.0, 0.52]],
	"catacombs": [[SPLITTER, 20.0, 0.16], [DROWNED, 15.0, 0.28], [CALLER, 60.0, 0.33], [BRUTE, 55.0, 0.43], [STALKER, 70.0, 0.49]],
	"fen": [[DROWNED, 10.0, 0.26], [SPLITTER, 35.0, 0.37], [SPITTER, 45.0, 0.46], [BOMBER, 65.0, 0.53], [RUNNER, 20.0, 0.62]],
	"barrow": [[RUNNER, 10.0, 0.18], [BOMBER, 30.0, 0.32], [DROWNED, 45.0, 0.40], [ACOLYTE, 60.0, 0.45], [BRUTE, 90.0, 0.49]],
	"thicket": [[STALKER, 35.0, 0.11], [RUNNER, 15.0, 0.36], [SPLITTER, 50.0, 0.45], [CALLER, 90.0, 0.475], [ZEALOT, 70.0, 0.55]],
	"cinder": [[WARDEN, 15.0, 0.18], [ZEALOT, 35.0, 0.30], [BRUTE, 60.0, 0.40], [STALKER, 70.0, 0.46], [BOMBER, 85.0, 0.52]],
	"maw": [[SPLITTER, 25.0, 0.14], [BRUTE, 60.0, 0.24], [CALLER, 70.0, 0.29], [SPITTER, 40.0, 0.39], [BOMBER, 90.0, 0.44]],
	"eclipse": [[SPITTER, 15.0, 0.20], [SIREN, 35.0, 0.30], [ZEALOT, 50.0, 0.40], [CALLER, 65.0, 0.45], [STALKER, 75.0, 0.52]],
	"chapel": [[RUNNER, 10.0, 0.18], [BOMBER, 30.0, 0.32], [DROWNED, 45.0, 0.40], [ACOLYTE, 60.0, 0.45], [BRUTE, 90.0, 0.49]],
	"crown": [[STALKER, 35.0, 0.11], [RUNNER, 15.0, 0.36], [SPLITTER, 50.0, 0.45], [CALLER, 90.0, 0.475], [ZEALOT, 70.0, 0.55]],
	"deep": [[WARDEN, 15.0, 0.18], [ZEALOT, 35.0, 0.30], [BRUTE, 60.0, 0.40], [STALKER, 70.0, 0.46], [BOMBER, 85.0, 0.52]],
	"marrow": [[SPLITTER, 25.0, 0.14], [BRUTE, 60.0, 0.24], [CALLER, 70.0, 0.29], [SPITTER, 40.0, 0.39], [BOMBER, 90.0, 0.44]],
	"terrace": [[SPITTER, 15.0, 0.20], [SIREN, 35.0, 0.30], [ZEALOT, 50.0, 0.40], [CALLER, 65.0, 0.45], [STALKER, 75.0, 0.52]],
	"pit": [], "night": [], "throne": [], "sanctum": [], "gauntlet": [],
}
const HEAL_R := 170.0
const PYRE := 190.0         # reach of the Living Pyre
const LEAD_R := 200.0 # how far elites shield or drive others
const LENT := 20.0 # seconds the Belt of Borrowed Names keeps a power

## An active skill in a piece of equipment, with the supports beside it that do something.
class Link:
	var id := ""
	var place := ""
	var supports: Array = []
	var turned := ""   # element a rite gives the skill
	var lead := false  # the main skill, which works by itself
	var trigger := ""  # support that casts it. Then it has no button
	var carries: Array = [] # hexes its hits put on enemies
	var stored := 0.0  # strikes kept back by Hoarded Strikes
	var shade_next := 0.0
	var level := 1     # with everything that raises it
	var wide := false  # hits an area
	var grow := 1.0    # damage from levels and from items that strengthen its piece
	var spare := 0.0   # seconds until Held in Reserve gives its second use again
	var count := 0     # uses, for Third Blow

## The skills in one piece of equipment that the same trigger casts, one after the other.
class Chain:
	var trigger := ""
	var links: Array = []
	var wait := 0.0    # seconds until the trigger works again
	var due := false
	var step := -1     # the skill that comes next while the chain runs
	var gap := 0.0
	var done := false  # whether any of them found something to do

class Enemy:
	var no := 0 # counts up, so the same seed gives the same run
	var kind := 0
	var pos := Vector2.ZERO
	var push := Vector2.ZERO
	var hp := 1.0
	var max_hp := 1.0
	var shoot := 2.0 # spitter: time to next shot, bomber: fuse once lit
	var lit := false
	var look := 0.0       # warden: where the shield points
	var aim := Vector2.ZERO # zealot: direction of the rush
	var wind := 0.0       # zealot: seconds until the rush
	var rush := 0.0       # zealot: seconds of rush left
	var elite := ""       # its power, a key of Data.ELITES
	var also := ""        # the second one on later levels
	var third := ""       # the third one with the Crowned map modifier
	var act := 1.5        # elite: seconds until its power works again
	var r := 17.0
	var chief := []       # miniboss: his row in Data.CHIEFS
	var big := false      # the second miniboss of a run, an elite boss
	var next := 2.5       # miniboss: seconds to the next move
	var step := 0
	var ends := 0.0       # helpers of a boss: seconds left to live
	var path := Vector2.ZERO # way around walls to the hero
	var slow_t := 0.0
	var prop := ""        # a thing to break in a trial: it never moves, and this is its model
	var mourns := false   # walks to the boss to heal him
	var voice := 0.0      # singer of the Abbot's choir: seconds left to live
	var frozen := 0.0
	var bleed := 0.0 # damage per second
	var bleed_t := 0.0
	var venom := 0.0 # poison that is still to work
	var chill_t := 0.0
	var wither := 0       # marks of Withering Touch
	var wither_t := 0.0
	var hexed: Array = [] # hexes carried to it by hits
	var hexed_t := 0.0
	var marks := 0   # elements that hit lately, one bit each, for Five Omens
	var marks_t := 0.0
	var burn := 0.0 # damage per second
	var burn_t := 0.0
	var shock_t := 0.0
	var flash := 0.0
	var yaw := 0.0 # the three below are for drawing only
	var age := 0.0
	var hit_t := 0.0

	func bears(id: String) -> bool:
		return elite == id or also == id or third == id

class Minion:
	var kind := "skeleton" # skeleton, golem, totem
	var mine: Link = null # the skill that raised it, so its supports apply
	var pos := Vector2.ZERO
	var dir := Vector2.DOWN
	var t := 10.0
	var age := 0.0
	var next := 0.4       # seconds to the next attack
	var since := 9.0      # seconds since the last attack, for animation
	var moving := false

class Boss:
	var id := "keeper"
	var info: Dictionary
	var last := ""     # the move he uses now, for animation
	var since := 9.0   # seconds since it began
	var count := 0     # blows left of a move that strikes several times
	var pos := Vector2.ZERO
	var hp := 1.0
	var max_hp := 1.0
	var r := 46.0
	var mode := "idle"
	var t := 1.5
	var dir := Vector2.RIGHT
	var beams := 0     # Abbot: rotating beams of light
	var beam_a := 0.0
	var turn := 1.0
	var pattern := 0
	var tried := 0     # trials that were begun
	var age := 0.0
	var bleed := 0.0 # damage per second
	var bleed_t := 0.0
	var venom := 0.0 # poison that is still to work
	var chill_t := 0.0
	var wither := 0
	var wither_t := 0.0
	var hexed: Array = []
	var hexed_t := 0.0
	var marks := 0   # elements that hit lately, one bit each, for Five Omens
	var marks_t := 0.0
	var burn := 0.0
	var burn_t := 0.0
	var shock_t := 0.0
	var flash := 0.0

var rng := RandomNumberGenerator.new()
var level_map := 1
var map_id := "graveyard"
var state := "run" # run, levelup, won, dead
var time := 0.0
var kills := 0

var pos := Vector2.ZERO
var facing := Vector2.RIGHT
var hero_id := "reaver"
var hero: Dictionary
var weapon_id := "axe"
var weapon: Dictionary # numbers of the basic attack
var main_id := "cleave"
var atk: Dictionary    # numbers of the main skill
var links: Array = []  # every skill of the build
var chains: Array = [] # those that a trigger casts, by piece of equipment
var shades: Array = [] # copies that use a skill where the hero used it: {pos, dir, t, next, since, link}
var rise := 0.0        # seconds the main skill has been working without a rest, for Mounting Wrath
var lead: Link         # the main skill
var cur: Link = null   # the skill that deals damage right now. Its supports and on-hit effects apply. Null for everything else
var skills: Array = [] # skills with buttons, movement first
var perks: Array = [] # equipped uniques and keystones
var mods := {}        # summed bonuses from the passive tree
var hp := 120.0
var max_hp := 120.0
var shield := 0.0      # soul shield: takes damage before HP and refills after a while without a hit
var max_shield := 0.0
var auras: Array = []  # see Data.candles
var lit := {}          # strength of each aura that burns now
var hexes := {}        # radius of each hex that burns
var hp_lock := 0.0     # part of max HP that auras lock
var soul_lock := 0.0   # points of soul shield that auras lock
var war_t := 0.0       # the shouts: seconds left and strength
var war_k := 0.0
var iron_t := 0.0
var iron_k := 0.0
var dread_n := 0
var dread_k := 0.0
var level := 1
var xp := 0
var ups := {}
var choices: Array = []
var invuln := 0.0
var attack_t := 0.0
var combo := 0
var aim_dir := Vector2.RIGHT
var attack_age := 9.0 # time since the last use of the main skill, for animation
var basic_t := 0.0
var basic_age := 9.0
var basic_dir := Vector2.RIGHT
var dash_t := 0.0
var dash_dir := Vector2.RIGHT
var cyclone_t := 0.0
var cyclone_tick := 0.0
var storm_t := 0.0
var storm_tick := 0.0
var rage_t := 0.0
var still_t := 0.0
var move_t := 0.0
var ward_t := 0.0
var ward_tick := 0.0
var blades_t := 0.0
var blades_tick := 0.0
var empowered := false
var palm := 0
var uses := 0
var echo_t := 0.0
var echo_k := 1.0
var echo_full := false # Ring of Two Deaths repeats at full power
var main_on := true    # the button of the main skill
var form := {}         # numbers of the forms the main skill has, see forms.gd
var hands_now := false # a basic attack is being resolved
var trial := {}        # trial of the boss that runs now, see trials.gd
var by_main: bool:     # whether a skill of the build deals the damage
	get: return cur != null
var el := "phys"       # element of the hit being resolved, set by power()
var realm := {}        # what the monsters of this map or the boss are weak to
var tempest_t := 0.0
var tempest_tick := 0.0
var tempest_k := 1.0
var cast_k := 1.0      # power of the cast being resolved
var triggered := false
var casts := 0         # skills cast from a button or a trigger, and the last of them, for animation
var cast_id := ""
var trigger_kills := 0
var cyclone_k := 1.0
var blades_k := 1.0
var storm_k := 1.0
var ward_k := 1.0
var dash_k := 1.0
var flick_n := 0       # blows left of Flicker Strike when it is not the main skill
var flick_t := 0.0
var flick_k := 1.0
var again: Array = []  # casts that repeat: {t, link, k}
var bolt_look := ""    # "axe" and "orb" fly in their own way
var leech := 6.0
var heal_acc := 0.0
var dash_kind := ""
var burn_tick := 0.0
var chaining := false
var passives: Array = []
var minions: Array = []
var trails: Array = [] # burning ground
var trail_drop := 0.0
var trail_tick := 0.0
var wisp_next := 0.0
var crown_next := 1.0
var stone_next := 0.0
var thirst := 5.0
var streak := 0
var streak_t := 0.0
var crit := false
var veins := false     # this blow always makes enemies bleed
var sounds: Array = [] # names for audio.gd to play and clear
var jolt := 0.0        # camera shake request, view.gd takes and clears it
var breath_used := false
var cooldown := {}

var enemies: Array = []
var born := 0
var boss: Boss = null
var boss_center := Vector2.ZERO
var shots: Array = []      # enemy projectiles
var orbs: Array = []
var telegraphs: Array = [] # delayed boss hits
var strikes: Array = []    # delayed hero hits
var bolts: Array = []      # hero projectiles
var zones: Array = []      # snares on the ground
var fx: Array = []         # visual only
var spawn_acc := 0.0
var tier := 0
var map_mods: Array = []   # modifiers carried by the map item, keys of Data.MAP_MODS
var atlas_mods := {}       # totals from the Atlas map tree, see atlas.gd
var volatile_n := 0        # kill counter for the Unstable map modifier
var blighted_n := 0        # kill counter for the Blighted Dead map modifier
var duel := false          # a map without a horde
var queue: Array = []      # bosses still to come
var wait := 0.0            # seconds until the next boss of a duel map
var fallen := 0            # bosses beaten in this run
var gifts := 0             # upgrades to choose before a duel
var land: Land             # the ground plan of this run
var seed_n := 0             # makes the same map again
var seals := 2             # each is held by a miniboss on the way, the boss waits behind them
var guards: Array = []     # [place, second one, already awake]
var prizes: Array = []     # chests and shrines at the end of side ways: {pos, kind, used}
var might_t := 0.0
var haste_t := 0.0
var burning_n := 0         # burning enemies near, for the Candelabra
var scars := 0             # hits taken, for the Spine
var lunge := false         # the Rapier's next basic attack
var ember_next := 6.0
var comet_next := 10.0
var orrery_next := 12.0
var orrery_n := 0
var glass_next := 0.0      # rest of the Last Hour
var beat := 0
var trophies: Array = []   # "mini", "elite" and "boss", each may give an item after the run
var lent := {}             # powers of slain elites -> seconds left, for the Belt of Borrowed Names
var lent_mods := {}        # what they add together
var warders: Array = []    # elites that shield or drive those near them, found again each step
var drivers: Array = []
var bone_next := 0.0       # Gravebinder: seconds until a skeleton can take a hit again
var champions := 0         # elites, minibosses and bosses slain
var news := ""             # shown in the middle of the screen for a moment
var news_t := 0.0
var later: Array = []      # monsters that appear at the end of a step: [kind, place]
var waves: Array = []      # rings of a bell that must be crossed through their gap
var pools: Array = []      # foul water
var walls: Array = []      # shots of a sweeping line that are still to come: [seconds, place, speed]
var ghost_t := 0.0
var fear_t := 0.0
var hour_t := 0.0
var banner := {}
var flame_t := 0.0
var flame_tick := 0.0
var flame_k := 1.0
var flame_dir := Vector2.RIGHT
var orbit_tick := 0.0
var pulse_next := 2.0
var bell_next := 4.0
var robe_tick := 0.0
var rime_next := 0.0
var safe_t := 0.0
var levels := {}           # level of each skill and support, 1 if missing
var worn_n := 0            # places on the body that wear something
var colours := 0           # different rarities among them
var spoils: Array = []     # items on the ground: {pos, item, t, pull}
var haul: Array = []       # items picked up in this run
var luck := RandomNumberGenerator.new() # rolls items only, so what drops never changes a fight
var graves: Array = []     # where enemies just died: [place, time]
var shell := 0.0           # what the Bone Shell can still take
var shell_t := 0.0
var guard_t := 0.0         # Bulwark
var surge_t := 0.0
var puppet_t := 0.0
var soak := 8.0
var spark_next := 0.0
var stride_n := 0
var pyre_tick := 0.0
var rotten := 0
var weak_near := false     # an enemy stands in the Hex of Weakness
var pace_n := 0
var basics := 0
var grid := {}

func _init(map_level := 1, rng_seed := 0, hero_name := "reaver", build := {}, equipped: Array = [], map := "graveyard", ranks := {}, loot: Array = [], skill_levels := {}, map_mods_ := [], atlas_mods_ := {}) -> void:
	map_id = map
	map_mods = map_mods_.duplicate()
	atlas_mods = atlas_mods_.duplicate()
	hero_id = hero_name
	hero = Data.HEROES[hero_id]
	var b: Dictionary = hero.build.duplicate(true)
	b.merge(build, true)
	if build.has("main"):
		b.links = Data.linked(build, hero.build.links)
		b.lead = "weapon"
	var first := Data.leading(b)
	for place in Data.LINKS:
		var chain := Chain.new()
		for part in Data.read(b.links[place], first):
			var l := Link.new()
			l.id = part.id
			l.place = place
			l.lead = part.lead
			l.supports = part.supports
			l.trigger = part.trigger
			l.turned = Elements.turned(Data.element(l.id), l.supports)
			if "hexhand" in l.supports:
				l.carries = b.links[place].filter(func(id): return Data.AURAS.has(id) and Data.AURAS[id].has("r"))
			links.append(l)
			if l.lead:
				lead = l
			elif not Data.AURAS.has(l.id):
				cooldown[l.id] = 0.0
			if l.trigger != "":
				chain.trigger = l.trigger
				chain.links.append(l)
		if not chain.links.is_empty():
			chains.append(chain)
	main_id = lead.id
	atk = Data.main_info(main_id)
	weapon_id = b.weapon
	for id in equipped:
		weapon_id = Data.UNIQUES[id].get("type", weapon_id)
	var kinds := {}
	for item in loot:
		if item.has("base"):
			weapon_id = Loot.BASES[item.base].get("type", weapon_id)
			kinds[item.kind] = true
			worn_n += 1
	worn_n += equipped.size()
	colours = kinds.size() + int(not equipped.is_empty())
	levels = skill_levels
	weapon = Data.WEAPONS[weapon_id]
	var pressed: Array = links.filter(func(l): return not l.lead and l.trigger == "" and not Data.AURAS.has(l.id)).map(func(l): return l.id)
	skills = pressed.filter(func(id): return id in Data.MOVES) + pressed.filter(func(id): return not id in Data.MOVES)
	skills = skills.slice(0, Data.BUTTONS)
	passives = b.passives.duplicate()
	var sum := totals(b, equipped, ranks, loot, hero_id)
	mods = sum.mods
	perks = sum.perks
	for l in links:
		l.level = Data.skill_level(l.id, l.place, l.supports, levels, mods)
		l.grow = Data.growth(l.id, l.place, l.supports, levels, mods)
		if "restless" in l.supports:
			l.turned = "cold" if Data.element(l.id) == "fire" else "fire"
		l.wide = "area" in Data.kinds(l.id, l.supports)
	form = Forms.numbers(main_id, lead.level, Forms.picks(b.get("forms", {}).get(main_id)))
	if lead.turned == "" and form.has("turn") and form.turn != Data.element(main_id):
		lead.turned = form.turn
	mods.dmg = m("dmg") + m("with_" + weapon_id) + (2.0 * maxf(0.0, m("speed")) if has("windrunner") else 0.0)
	var life := Data.body(hero.hp, mods, perks)
	max_hp = life.hp
	max_shield = life.shield
	auras = Data.candles(links.map(func(l): return [l.id, l.supports, l.grow, Data.support_level("lamplight", levels, mods)]), life, mods, perks)
	for a in auras.filter(func(x): return x.lit):
		if a.from == "soul":
			soul_lock += a.lock * life.shield
		elif a.from == "hp":
			hp_lock += a.lock
		if a.hex and a.from != "hit":
			hexes[a.id] = Data.AURAS[a.id].r * area(owner(a.id))
		if a.id == "v_pale":
			max_shield += Data.PALE * a.k
	hp = cap()
	shield = shield_cap()
	_kindle()
	level_map = map_level
	tier = Data.tier(level_map)
	duel = Data.MAPS[map_id].has("duel")
	queue = Data.MAPS[map_id].bosses.duplicate()
	realm = Data.BOSSES[queue[0]]
	seed_n = rng_seed if rng_seed != 0 else randi_range(1, 999999)
	rng.seed = seed_n
	luck.seed = seed_n + 7
	land = Land.new(Data.MAPS[map_id].plan, rng)
	boss_center = land.goal
	seals = 0 if duel else 2
	if not duel:
		guards = [[land.on_route(0.4), false, false], [land.on_route(0.74), true, false]]
	for i in land.ends.size():
		prizes.append({"pos": land.push(land.ends[i], 40.0), "kind": PRIZES[(i + rng.randi() % 2) % PRIZES.size()], "used": false})
	if duel:
		# There is no horde to grow on, so most upgrades are given and the last five are chosen.
		wait = 2.5
		level = 21
		gifts = 5
		for i in 15:
			var pool := _pool()
			if not pool.is_empty():
				_take(pool[rng.randi() % pool.size()])
		hp = cap()
		shield = shield_cap()

## Bonuses and special rules of a tree, its passives and the items worn.
static func totals(b: Dictionary, equipped: Array, ranks: Dictionary, loot: Array = [], who := "") -> Dictionary:
	var sum := Passives.total(b.get("tree", []))
	for id in equipped:
		var bonus: Dictionary = Data.UNIQUES[id].get("mods", {}).duplicate()
		var more: int = ranks.get(id, 1) - 1
		bonus.dmg = bonus.get("dmg", 0.0) + 0.03 * more
		bonus.hp = bonus.get("hp", 0.0) + 0.02 * more
		for k in bonus:
			sum[k] = sum.get(k, 0.0) + bonus[k]
	var own: Dictionary = Data.HEROES[who].get("mods", {}) if who != "" else {}
	for k in own:
		sum[k] = sum.get(k, 0.0) + own[k]
	var powers := []
	for item in loot:
		var bonus: Dictionary = Loot.mods(item)
		for k in bonus:
			sum[k] = sum.get(k, 0.0) + bonus[k]
		if item.has("power"):
			powers.append(item.power)
	return {"mods": sum, "perks": equipped + powers + Passives.keystones(b.get("tree", [])) + b.passives}

## The most HP the hero can have while his auras burn.
func cap() -> float:
	return maxf(1.0, roundf(max_hp * (1.0 - hp_lock)))

func shield_cap() -> float:
	return maxf(0.0, roundf(max_shield - soul_lock))

## What shares of life are counted from. Hollow Vessel lives in its soul shield.
func full() -> float:
	return max_shield if has("hollow") else max_hp

func low() -> bool:
	return hp <= max_hp * 0.5

## Whether nothing is missing of the life that auras leave free.
func whole() -> bool:
	return shield >= shield_cap() if has("hollow") else hp >= cap() - 0.5

## Close to death, whatever the auras lock.
func danger() -> bool:
	return shield < shield_cap() * 0.3 and (has("hollow") or hp < cap() * 0.3)

func heal(x: float) -> void:
	x *= (1.0 + m("mend")) * (0.5 if has_map_mod("parched") else 1.0)
	if has("palethirst"):
		shield = minf(shield_cap(), shield + x)
		return
	if has("pall"):
		shield = minf(shield_cap(), shield + x * 0.5)
	hp = minf(cap(), hp + x)

## Skills that cost life never kill.
func _can_pay(cost: float) -> bool:
	return (shield if has("hollow") else hp) > cost

func _pay(cost: float) -> void:
	if has("hollow"):
		shield -= cost
	else:
		hp -= cost

## How strongly each aura burns now.
func _kindle() -> void:
	lit.clear()
	for a in auras:
		if a.lit:
			lit[a.id] = a.k * (1.5 if "lastlight" in a.supports and low() else 1.0)

## How strongly a hex works on an enemy: near the hero, or where a hit carried it.
func _hex(id: String, t) -> float:
	var k: float = lit.get(id, 0.0)
	if k == 0.0 or (t.pos.distance_to(pos) < hexes[id] if hexes.has(id) else t.hexed_t > 0.0 and id in t.hexed):
		return k
	return 0.0

func up(id: String) -> int:
	return ups.get(id, 0)

func has(id: String) -> bool:
	return id in perks

func has_map_mod(id: String) -> bool:
	return id in map_mods

func am(key: String) -> float:
	return atlas_mods.get(key, 0.0)

func m(key: String) -> float:
	return mods.get(key, 0.0) + lent_mods.get(key, 0.0)

## A number from the forms of the main skill, 0 while something else deals the damage.
func f(key: String) -> float:
	return form.get(key, 0.0) if cur != null and cur == lead else 0.0

## Whether the skill that deals damage right now has this support.
func sup(id: String) -> bool:
	return cur != null and id in cur.supports

## Whether any skill of the build has it.
func any_sup(id: String) -> bool:
	return links.any(func(l): return id in l.supports)

## The link that holds a skill, null if the build does not have it.
func owner(id: String) -> Link:
	for l in links:
		if l.id == id:
			return l
	return null

## The element a rite gives a skill of the build, "" without one.
func hue_of(id: String) -> String:
	var l := owner(id)
	return l.turned if l else ""

## Damage of one hit. Tags pick which tree bonuses apply: attack, skill, phys, fire, cold, light, poison, proj.
## Also sets the element of the hit. A rite changes it, and then the bonuses of both elements apply.
func power(mult: float, tags: Array) -> float:
	var own := Elements.of(tags)
	el = cur.turned if cur != null and cur.turned != "" else (own if own != "" else "phys")
	var inc: float = 0.2 * up("blade") + m("dmg")
	for t in tags:
		inc += m(t)
	if el != own:
		inc += m(el)
	if hands_now:
		inc += m("basic")
	if cur != null:
		if cur == lead:
			inc += m("main")
		elif cur.trigger == "" and not cur.id in Data.MOVES:
			inc += m("press")
		if cur.wide:
			inc += m("wide")
	if has("y_share"):
		for other in Elements.NAMES:
			if other != el and other != own:
				inc += 0.5 * m(other)
	if has("overcharge") and el != "light" and own != "light":
		inc += m("light")
	var d := Data.BASE_DAMAGE * mult * (1.0 + inc)
	if "minion" in tags and hero_id == "binder":
		d *= 1.25
	d *= cast_k
	if cur != null:
		d *= cur.grow
		for id in cur.supports:
			d *= MORE.get(id, 1.0)
		if cur == lead:
			d *= 1.0 + form.get("dmg", 0.0)
		elif has("handcraft") and cur.trigger == "" and not cur.id in Data.MOVES:
			d *= 1.6
		if "whole" in cur.supports and whole():
			d *= 1.3
		if "dice" in cur.supports:
			d *= rng.randf_range(0.5, 1.9)
		if cur == lead and "mounting" in cur.supports:
			d *= 1.0 + 0.06 * rise
	if not lit.is_empty():
		d *= 1.0 + 0.22 * lit.get("v_" + el, 0.0)
		if "minion" in tags:
			d *= 1.0 + 0.35 * lit.get("v_bone", 0.0) + 0.15 * auras.filter(func(a): return a.lit and "shared" in a.supports).size()
		if has("procession"):
			d *= 1.0 + 0.08 * lit.size()
	if war_t > 0.0:
		d *= 1.0 + war_k
	if has("frenzied"):
		d *= 1.45 if low() else 0.9
	if has("redhands"):
		d *= 2.5 if hands_now else (0.75 if cur == lead else 1.0)
	if has("handcraft") and cur != null and cur == lead:
		d *= 0.75
	if has("bonelord"):
		d *= 1.7 if "minion" in tags else 0.6
	if has("plaguebearer"):
		d *= 0.75
	if has("pyreheart"):
		d *= 0.85
	if has("stormheart"):
		d *= rng.randf_range(0.3, 2.3) if el == "light" else 0.85
	if has("bonecrown") and "attack" in tags:
		d *= 0.6
	if not banner.is_empty() and banner.pos.distance_to(pos) < 190.0:
		d *= 1.35
	if might_t > 0.0:
		d *= 1.4
	if has("candelabra"):
		d *= 1.0 + 0.08 * mini(5, burning_n)
	if has("sash"):
		d *= 1.0 + 0.125 * move_t
	if has("spine"):
		d *= 1.0 + 0.03 * mini(10, scars)
	if has("epitaph"):
		d *= 1.0 + 0.05 * floorf(time / 60.0)
	if has("signet"):
		d *= 1.0 + 0.05 * champions
	if has("kin"):
		d *= 1.0 + 0.02 * mini(10, minions.size())
	if has("hunter"):
		d *= 1.0 + 0.01 * mini(40, streak)
	if has("glass"):
		d *= 1.6
	if has("y_rot"):
		d *= 0.9
	if has("y_bare"):
		d *= 1.0 + 0.1 * (Data.GEAR.size() - worn_n)
	if has("patchwork"):
		d *= 1.0 + 0.07 * colours
	if has("tempo"):
		d *= 0.8
	if has("still"):
		d *= 1.8 if still_t > 0.25 else 0.85
	if has("momentum"):
		d *= 0.85 + 0.75 * minf(1.0, move_t / 2.0)
	if has("spellbound"):
		d *= 0.5 if "attack" in tags else 1.5
	if has("unbroken"):
		d *= 1.0 + max_hp / 400.0
	if hero_id == "reaver":
		d *= 1.0 + 0.6 * (1.0 - hp / max_hp)
	return d

func reach(base: float = atk.range) -> float:
	return base * (0.7 if has("blindfold") else 1.0) * (1.0 + 0.15 * up("reach") + m("range"))

func area(from: Link = cur) -> float:
	var a := 1.0 + m("area") + (0.01 * mini(40, streak) if has("y_tide") else 0.0)
	if from != null:
		a *= (1.35 if "wider" in from.supports else 1.0) * (0.75 if "focused" in from.supports else 1.0) * (1.0 + form.get("area", 0.0) if from == lead else 1.0)
	return a

## How long skills last. Triggered casts last half as long.
func lasting(sec: float) -> float:
	return sec * (1.0 + m("dur")) * (1.5 if sup("drawnout") else 1.0) * (0.5 if triggered else 1.0)

func attack_time() -> float:
	return atk.rate / _haste() * _slowness(lead) / (1.0 + 0.03 * pace_n)

## What supports do to the time between two uses of a skill.
func _slowness(l: Link) -> float:
	return (1.2 if "heavy" in l.supports else 1.0) / ((1.3 if "swift" in l.supports else 1.0) * (1.4 if "quickcry" in l.supports else 1.0) * (1.0 + form.get("speed", 0.0) if l.lead else 1.0 + 0.015 * (l.level - 1)))

## How much faster than normal the main skill and the basic attack are.
func _haste() -> float:
	var speed: float = 1.0 + 0.12 * up("hands") + m("aspd") + 0.18 * lit.get("v_haste", 0.0) + (0.2 if surge_t > 0.0 else 0.0) + (0.04 * lit.size() if has("rosary") else 0.0)
	if hero_id == "reaver":
		speed += 0.3 * (1.0 - hp / max_hp)
	return speed * (1.7 if rage_t > 0.0 else 1.0) * (1.4 if has("tempo") else 1.0)

func sfx(id: String) -> void:
	if sounds.size() < 24:
		sounds.append(id)

func crit_chance() -> float:
	return 0.0 if has("ironwill") else 0.05 + m("crit") + 0.12 * lit.get("v_eye", 0.0) + (0.2 if has("lastblood") and low() else 0.0) + (0.3 if has("blindfold") else 0.0) + (0.2 if by_main and sup("crits") else 0.0) + f("crit")

func wave_hits() -> int:
	return maxi(2, (3 if has("echoblade") else 5) - up("echo"))

func xp_need() -> int:
	return 5 + level * 4

func max_cooldown(id: String) -> float:
	var move := id in Data.MOVES
	var cd: float = Data.SKILLS[id].cd / (1.0 + 0.12 * up("focus") + m("cdr") + 0.25 * lit.get("v_mind", 0.0))
	var l := owner(id)
	if l:
		cd *= _slowness(l)
	if id in Data.CRIES:
		cd /= (1.5 if has("horn") else 1.0) * (1.25 if hero_id == "crier" else 1.0)
	if has("debt"):
		cd *= 0.5 if move else 1.25
	if has("pact"):
		cd *= 0.6
	if has("choir") and not move:
		cd *= 1.6
	if move:
		cd /= 1.0 + m("movecd")
	return cd

## Growth per map level: steep for the first ten levels, gentler after them.
func _grow(first: float, after: float) -> float:
	return pow(first, mini(level_map - 1, 9)) * pow(after, maxi(0, level_map - 10))

func hp_scale() -> float:
	return 1.1 * (1.0 + minf(time, 420.0) / 95.0) * _grow(1.35, 1.2) * _seasoned()

## Heroes on later maps have trained skills and random items, so enemies have more life there.
func _seasoned() -> float:
	return 1.0 + 0.06 * maxf(0.0, level_map - 3)

func dmg_scale() -> float:
	# Long duels must end: after 100 seconds the boss hits 4% harder every second.
	var rush := maxf(0.0, boss.age - 100.0) * 0.04 if boss else 0.0
	return _grow(1.22, 1.08) * (1.0 + rush)

func step(dt: float, move: Vector2) -> void:
	if state != "run":
		return
	time += dt
	news_t = maxf(0.0, news_t - dt)
	if gifts > 0:
		gifts -= 1
		_offer()
		return
	_player(dt, move)
	beat += 1
	land.follow(pos)
	might_t = maxf(0.0, might_t - dt)
	haste_t = maxf(0.0, haste_t - dt)
	bone_next = maxf(0.0, bone_next - dt)
	if not lent.is_empty():
		_borrow(dt)
	if boss == null:
		if fallen > 0:
			wait -= dt
			if wait <= 0.0:
				_start_boss()
		elif seals == 0 and pos.distance_to(land.goal) < BOSS_ARENA - 60.0:
			_start_boss()
		elif not duel:
			_spawn(dt)
			_packs()
			_chiefs()
			_prizes()
	_build_grid()
	_basic(dt)
	_attack(dt)
	rise = minf(8.0, rise + dt) if attack_age < attack_time() + 1.0 else 0.0
	_triggers(dt)
	_shades(dt)
	_skills(dt)
	_passives(dt)
	_minions(dt)
	# Dead Hour slows everything hostile.
	hour_t = maxf(0.0, hour_t - dt)
	var slow := dt * (0.4 if hour_t > 0.0 else 1.0)
	_enemies(slow)
	_boss(slow)
	_bolts(dt)
	_shots(slow)
	_telegraphs(slow)
	_waves(slow)
	_pools(dt)
	_orbs(dt)
	_spoils(dt)
	for f in fx:
		f.t += dt
	fx = fx.filter(func(f): return f.t < f.life)
	if hp <= 0.0:
		state = "dead"
	elif state == "run" and xp >= xp_need():
		_level_up()

## Powers of slain elites run out one by one.
func _borrow(dt: float) -> void:
	var n := lent.size()
	for id in lent.keys():
		lent[id] -= dt
		if lent[id] <= 0.0:
			lent.erase(id)
	if lent.size() != n:
		_lend()

func _lend() -> void:
	lent_mods.clear()
	for id in lent:
		var gain: Dictionary = Data.ELITES[id].gain
		for k in gain:
			lent_mods[k] = lent_mods.get(k, 0.0) + gain[k]

func _take_powers(e: Enemy) -> void:
	var names := []
	for id in [e.elite, e.also]:
		if id == "":
			continue
		lent[id] = LENT
		names.append(Data.ELITES[id].name)
		if id == "calling":
			var with := cur
			cur = null
			for i in 3:
				_raise("skeleton", pos + Vector2.from_angle(TAU * i / 3.0) * 50.0, LENT)
			cur = with
	_lend()
	tell("You take " + " and ".join(names))
	_fx("wave", pos, 120.0, 0.5)
	sfx("rage")

func tell(what: String) -> void:
	news = what
	news_t = 2.6

func _player(dt: float, move: Vector2) -> void:
	invuln = maxf(0.0, invuln - dt)
	for k in cooldown:
		cooldown[k] = maxf(0.0, cooldown[k] - dt * (2.0 if has("wick") and hp < max_hp * 0.35 else 1.0))
	rage_t = maxf(0.0, rage_t - dt)
	ghost_t = maxf(0.0, ghost_t - dt)
	fear_t = maxf(0.0, fear_t - dt)
	guard_t = maxf(0.0, guard_t - dt)
	surge_t = maxf(0.0, surge_t - dt)
	puppet_t = maxf(0.0, puppet_t - dt)
	spark_next = maxf(0.0, spark_next - dt)
	soak = minf(8.0, soak + 8.0 * dt)
	shell_t = maxf(0.0, shell_t - dt)
	if shell_t <= 0.0:
		shell = 0.0
	safe_t += dt
	hp = minf(hp, cap())
	_kindle()
	war_t = maxf(0.0, war_t - dt)
	iron_t = maxf(0.0, iron_t - dt)
	if safe_t > (2.0 if has("reliquary") else 4.0) - (2.0 if hero_id == "anchorite" else 0.0) + (0.6 if has("reliquary") and hero_id == "anchorite" else 0.0):
		shield = minf(shield_cap(), shield + shield_cap() * 0.3 * dt)
	for a in auras:
		if a.lit:
			var gives: float = (2.0 * lit.v_mend if a.id == "v_mend" else 0.0) + (0.4 if has("chalice") else 0.0)
			if "warm" in a.supports:
				gives += 2.0
			if gives > 0.0:
				heal(gives * dt)
	if has("vigor") and safe_t > 4.0:
		heal(full() * 0.02 * dt)
	if has("locket") and low():
		heal(full() * 0.02 * dt)
	still_t += dt
	move_t = maxf(0.0, move_t - dt * 2.0)
	heal(m("regen") * dt)
	if move.length() > 0.1:
		facing = move.normalized()
		still_t = 0.0
		move_t = minf(2.0, move_t + dt * 3.0)
		if has("moon"):
			heal(dt)
	if dash_t > 0.0:
		cur = owner(dash_kind)
		cast_k = dash_k
		dash_t -= dt
		pos += dash_dir * 950.0 * dt
		if dash_kind == "charge":
			_area(pos, 62.0 * area(), power(0.8, ["skill", "phys"]), 260.0)
		if dash_t <= 0.0 and dash_kind == "dash" and up("ghost") > 0:
			strikes.append(_strike(pos, 0.01, 130.0, 2.0, 160.0, "fire"))
		if dash_t <= 0.0 and dash_kind == "leap":
			_drop(pos, 0.01, 145.0, 5.0 if up("crush") > 0 else 2.5, 200.0)
		if dash_t <= 0.0 and dash_kind == "hook":
			_drop(pos, 0.01, 115.0, 1.6, 20.0, "phys", 1.0)
		cur = null
		cast_k = 1.0
	else:
		pos += move.limit_length(1.0) * hero.speed * (1.0 + 0.08 * up("boots") + m("speed") + 0.08 * lit.get("v_haste", 0.0)) * (0.9 if has("procession") else 1.0) * (1.2 if has("barefoot") and max_shield > 0.0 and shield >= shield_cap() else 1.0) * (0.85 if has("unbroken") else 1.0) * (1.5 if ghost_t > 0.0 or fear_t > 0.0 else 1.0) * (1.35 if haste_t > 0.0 else 1.0) * dt
		if boss and boss.mode == "drag" and invuln <= 0.0:
			pos += (boss.pos - pos).limit_length(1.0) * 125.0 * dt * (0.4 if hour_t > 0.0 else 1.0)
	if boss:
		_in_arena()
	else:
		_stay()

func _in_arena() -> void:
	pos = boss_center + (pos - boss_center).limit_length(BOSS_ARENA - 18.0)
	if trial.get("kind", "") == "tether" and trial.t > 0.0:
		pos = trial.at + (pos - trial.at).limit_length(Trials.CHAIN)

## The boss while he can be hurt. During a trial nothing aims at him.
func foe() -> Boss:
	return boss if trial.is_empty() else null

## Turns the main skill on or off. What it left running stops at once.
func set_main(on: bool) -> void:
	if main_on and not on:
		echo_t = 0.0
		again = again.filter(func(a): return a.link != lead)
		shades = shades.filter(func(s): return s.link != lead)
		if main_id == "cyclone":
			cyclone_t = 0.0
		elif main_id == "blades":
			blades_t = 0.0
		elif main_id == "flame":
			flame_t = 0.0
	main_on = on

## Keeps the hero on the floor, out of obstacles, and out of the boss's arena while a seal holds.
func _stay() -> void:
	pos = land.push(pos, SIZE, dash_t > 0.0 and dash_kind == "leap")
	var from := pos - land.goal
	if seals > 0 and from.length() < BOSS_ARENA + 40.0:
		pos = land.goal + (from.normalized() if from.length() > 1.0 else Vector2.LEFT) * (BOSS_ARENA + 40.0)

func use(id: String) -> bool:
	var l := owner(id)
	var move := id in Data.MOVES
	if state != "run" or cooldown.get(id, 1.0) > 0.0 or not id in skills or (has("reaction") and not move):
		return false
	var cost := (full() * 0.07 if has("pact") else 0.0) + (full() * 0.03 if has("y_blood") else 0.0) + (8.0 if "tax" in l.supports else 0.0)
	var from := pos
	var k := _blow(l) * (1.4 if has("y_blood") else 1.0)
	if not _can_pay(cost) or not _cast_from(l, k):
		return false
	_pay(cost)
	empowered = hero_id == "dancer"
	cooldown[id] = max_cooldown(id)
	if "reserve" in l.supports and l.spare <= 0.0:
		l.spare = cooldown[id] * 1.5
		cooldown[id] = 0.2
	if has("puppet"):
		puppet_t = 4.0
	if move:
		_trigger("onmove")
		if has("y_stride"):
			var mine := _by_hand()
			if not mine.is_empty():
				stride_n += 1
				_set_off(mine[stride_n % mine.size()])
		if has("winter"):
			_drop(from, 0.01, 150.0, 1.5, 20.0, "cold", 1.6)
		lunge = has("rapier")
		if has("spurs"):
			fear_t = 2.0
		if has("satchel"):
			strikes.append(_strike(from, 0.5, 150.0, 3.2, 180.0, "fire"))
		if has("twice") and rng.randf() < 0.4:
			cooldown[id] = 0.15
	else:
		if has("choir"):
			again.append({"t": 0.4, "link": l, "k": 1.0})
		if "echo" in l.supports:
			again.append({"t": 0.25, "link": l, "k": 0.45})
	_after_use(l, k, from)
	return true

## Third Blow: how strong the next use is.
func _blow(l: Link) -> float:
	return 2.2 if "third" in l.supports and l.count % 3 == 2 else 1.0

## Skills with a button that are not for moving.
func _by_hand() -> Array:
	return links.filter(func(l): return not l.lead and l.trigger == "" and not l.id in Data.MOVES and not Data.AURAS.has(l.id))

## Strikes that were kept back follow, and a shade repeats the skill from where it was used.
func _after_use(l: Link, k: float, from: Vector2) -> void:
	l.count += 1
	if "restless" in l.supports:
		l.turned = CYCLE[(CYCLE.find(l.turned) + 1) % CYCLE.size()]
	if "surge" in l.supports:
		surge_t = 4.0
	for i in int(l.stored):
		again.append({"t": 0.12 * (i + 1), "link": l, "k": k * 0.45})
	if l.stored >= 1.0:
		l.stored = 0.0
	if "shade" in l.supports and l.shade_next <= 0.0:
		l.shade_next = 6.0
		shades.append({"pos": from, "dir": facing, "t": 4.0 if l.lead else 1.3, "next": attack_time() * 0.5 if l.lead else 0.8, "since": 9.0, "link": l, "k": k * 0.6})

## The hero's place is lent to the shade while it strikes, so every skill works from there.
func _shades(dt: float) -> void:
	for l in links:
		l.shade_next = maxf(0.0, l.shade_next - dt)
		l.spare = maxf(0.0, l.spare - dt)
		if "hoard" in l.supports:
			var idle: bool = attack_age > attack_time() + 0.3 if l.lead else (l.id in skills and cooldown[l.id] <= 0.0)
			for c in chains:
				idle = idle or (l in c.links and c.wait <= 0.0 and c.step < 0)
			if idle:
				l.stored = minf(4.0, l.stored + dt / 1.2)
	var here := pos
	for s in shades:
		s.t -= dt
		s.next -= dt
		s.since += dt
		if s.next > 0.0:
			continue
		s.next = attack_time() if s.link.lead else 99.0
		pos = s.pos
		var target = _nearest(reach() if s.link.lead else 420.0)
		if target == null and s.link.lead:
			# The hero moved on and took the crowd along. A shade with a short reach glides after it.
			target = _nearest(320.0)
			if target != null:
				s.pos = target - (target - s.pos).normalized() * 45.0
				pos = s.pos
		if target != null:
			s.dir = (target - s.pos).normalized()
			s.since = 0.0
			if s.link.lead:
				_use_main(target, s.k)
			else:
				triggered = s.link.trigger != ""
				_cast_from(s.link, s.k)
				triggered = false
		pos = here
	shades = shades.filter(func(s): return s.t > 0.0)

## Casts the skill of a link with its supports. k is the power of the cast.
func _cast_from(l: Link, k: float) -> bool:
	cur = l
	cast_k = k
	var done := _cast(l.id)
	if done:
		casts += 1
		cast_id = l.id
		if "spirit" in l.supports and l.id != "flicker":
			_volley(_aim(), 1, 0.2, 1.6, 1.6, false, Data.MAINS[l.id].tags + ["proj"])
		if "farhand" in l.supports:
			_far_hand(210.0 * area(), 1.6, Data.MAINS[l.id].tags)
	cur = null
	cast_k = 1.0
	return done

## Something happened that casts skills. They follow at the end of the step, never inside a hit.
func _trigger(kind: String) -> void:
	for c in chains:
		if c.trigger == kind and c.wait <= 0.0 and c.step < 0:
			c.due = true

## All skills of a chain rest together: as long as the slowest needs, and a third of what the others need.
func chain_time(c: Chain) -> float:
	var longest := 0.0
	var sum := 0.0
	for l in c.links:
		longest = maxf(longest, trigger_time(l))
		sum += trigger_time(l)
	return (longest + 0.35 * (sum - longest)) * (1.5 if c.trigger == "auto" else 1.0)

## Rest that a skill alone needs between two triggered casts.
func trigger_time(l: Link) -> float:
	return maxf(0.6, Data.SKILLS[l.id].cd * 0.3 * _slowness(l)) / ((2.0 if has("reaction") else 1.0) * (1.4 if has("tear") else 1.0) * (1.0 + m("rest")) * (1.25 if hero_id == "crier" and l.id in Data.CRIES else 1.0) * (1.0 + 0.25 * lit.get("v_mind", 0.0)) * (1.5 if has("horn") and l.id in Data.CRIES else 1.0))

func _triggers(dt: float) -> void:
	if still_t > 0.4:
		_trigger("onstill")
	if rise > 1.0:
		_trigger("onflow")
	if beat % 12 == 0 and _closest(420.0) != null:
		_trigger("auto")
	if has("orrery"):
		orrery_next -= dt
		var mine := _by_hand()
		if orrery_next <= 0.0 and not mine.is_empty() and _closest(420.0) != null:
			orrery_next = 12.0
			orrery_n += 1
			_set_off(mine[orrery_n % mine.size()])
	for c in chains:
		c.wait = maxf(0.0, c.wait - dt)
		# A crowded screen makes the next cast wait, which also keeps the game smooth on phones.
		if c.step < 0 and (not c.due or strikes.size() > 120):
			continue
		if c.step < 0:
			c.due = false
			c.step = 0
			c.gap = 0.0
			c.done = false
		c.gap -= dt
		if c.gap > 0.0:
			continue
		var worked := _set_off(c.links[c.step])
		c.done = c.done or worked
		c.gap = 0.12 if worked else 0.0
		c.step += 1
		if c.step >= c.links.size():
			c.step = -1
			c.wait = chain_time(c) if c.done and not (has("quill") and rng.randf() < 0.25) else 0.0

## A cast without a button.
func _set_off(l: Link) -> bool:
	var k := (0.85 if hero_id == "crow" else 0.6) * (1.0 + m("trigger")) * _blow(l) * (1.5 if has("bloodspark") else 1.0)
	triggered = true
	var worked := _cast_from(l, k)
	triggered = false
	if worked:
		_fx("cast", pos, 44.0, 0.3)
		if has("bloodspark") and _can_pay(4.0):
			_pay(2.0)
		if has("whisper"):
			for id in skills:
				if id in Data.MOVES:
					cooldown[id] = maxf(0.0, cooldown[id] - 0.5)
		if "tax" in l.supports and _can_pay(8.0):
			_pay(2.0)
		if "echo" in l.supports:
			again.append({"t": 0.25, "link": l, "k": k * 0.45})
		_after_use(l, k, pos)
	return worked

## What a skill does when it is cast from a button or a trigger. The main skill has its own way in _use_main.
func _cast(id: String) -> bool:
	match id:
		"dash", "roll", "leap", "charge":
			dash_kind = id
			dash_dir = facing
			dash_t = {"leap": 0.26, "charge": 0.32}.get(id, 0.18)
			dash_k = cast_k
			invuln = maxf(invuln, dash_t + 0.14)
			_fx("dash", pos, 24.0, 0.3)
		"ghost":
			ghost_t = 1.6
			invuln = maxf(invuln, 1.6)
			_fx("burst", pos, 60.0, 0.3)
		"hook":
			var goal = _closest(480.0)
			dash_kind = id
			dash_dir = (goal - pos).normalized() if goal != null else facing
			var far: float = pos.distance_to(goal) - 34.0 if goal != null else 260.0
			dash_t = clampf(far / 950.0, 0.05, 0.5)
			dash_k = cast_k
			invuln = maxf(invuln, dash_t + 0.3)
			if goal != null:
				fx.append({"kind": "chain", "pos": goal, "from": pos, "r": 0.0, "t": 0.0, "life": dash_t + 0.1, "ang": 0.0})
		"vault":
			dash_kind = id
			dash_dir = -facing
			dash_t = 0.2
			invuln = maxf(invuln, 0.36)
			_volley(_aim(), 7, 0.13, 1.2, 0.9, false, ["skill", "phys", "proj"])
		"spikes":
			var aim := _aim()
			for side in [-0.4, 0.0, 0.4]:
				_spikes(aim.rotated(side), 7, 2.4)
		"flame":
			flame_t = lasting(3.0)
			flame_tick = 0.0
			flame_k = cast_k
		"mines":
			for i in (4 if triggered else 7) + 2 * up("cluster"):
				_mine(pos + Vector2.from_angle(TAU * i / 7.0 + time) * (70.0 + 55.0 * (i % 2)), 3.6)
		"ball":
			_shoot_as("ball", _aim(), 1, 1.7, 1.6, ["skill", "light", "proj"])
		"souls":
			_shoot_as("soul", _aim(), 5 if triggered else 10, 1.5, 1.0, ["skill", "cold", "proj"])
		"hammer":
			_hammers(4, 2.2, ["skill", "phys", "proj"])
		"spear":
			bolt_look = "spear"
			_volley(_aim(), 3, 0.2, 3.0, 1.4, false, ["skill", "cold", "proj"])
			bolt_look = ""
		"spark":
			_shoot_as("spark", _aim(), 4 if triggered else 8, 1.3, 1.1, ["skill", "light", "proj"])
		"tempest":
			# A weaker repeat makes a storm that still rages last longer instead of replacing it.
			if tempest_t > 0.0 and tempest_k > cast_k:
				tempest_t += lasting(5.0) * cast_k / tempest_k
			else:
				tempest_t = lasting(5.0)
				tempest_tick = 0.0
				tempest_k = cast_k
		"caustic":
			bolt_look = "caustic"
			_volley(_aim(), 3, 0.35, 2.2, 1.4, true, ["skill", "poison", "proj"])
			bolt_look = ""
		"viper":
			for i in 4:
				_drop(pos + _aim() * 78.0, 0.04 + 0.11 * i, 92.0, 1.6, 25.0, "poison")
		"rend":
			for i in 2:
				_drop(pos + _aim() * 85.0, 0.04 + 0.2 * i, 125.0, 2.4, 60.0)
				strikes[-1].look = "rend"
		"banner":
			banner = {"pos": pos, "t": lasting(8.0)}
		"hour":
			hour_t = lasting(4.0)
			_fx("wave", pos, 420.0, 0.5)
		"decoy":
			minions = minions.filter(func(g): return g.kind != "decoy")
			_raise("decoy", pos + facing * 60.0, 5.0)
		"offering":
			# A share of what is left, so it gets cheaper close to death.
			var price := (shield if has("hollow") else hp) * 0.15
			if not _can_pay(maxf(price, 1.0)):
				return false
			_pay(price)
			var r := 270.0 * area()
			_area(pos, r, power(7.0, ["skill", "phys"]), 160.0)
			_fx("blood", pos, r, 0.45)
			jolt = maxf(jolt, 6.0)
		"c_war", "c_iron", "c_dread", "c_dead":
			_shout(id)
		"molten":
			_swing(_aim(), {"range": 150.0, "arc": 1.5, "mult": 2.6, "tags": ["attack", "fire"]})
			_embers(pos + _aim() * 90.0, 6, 1.5)
		"corpse":
			if not _open_graves(8, 2.4, 420.0):
				return false
		"stormbrand":
			if not _brand(3, 0.75, lasting(6.0), 400.0):
				return false
		"shell":
			shell = 25.0 + 0.25 * full()
			shell_t = lasting(6.0)
			_fx("block", pos, 46.0, 0.4)
		"swap":
			var spots := _fresh_graves(480.0)
			_drop(pos, 0.01, 120.0, 2.0, 120.0)
			if not spots.is_empty():
				pos = spots[-1]
				graves = graves.filter(func(g): return g[0] != spots[-1])
			else:
				for i in 8:
					if land.is_floor(pos + facing * (160.0 - 20.0 * i)):
						pos += facing * (160.0 - 20.0 * i)
						break
			_drop(pos, 0.05, 140.0, 2.8, 160.0)
			invuln = maxf(invuln, 0.35)
			_fx("burst", pos, 60.0, 0.3)
		"blink":
			_fx("burst", pos, 40.0, 0.3)
			for i in 10:
				# As far as there is floor. Thin walls do not stop it.
				var there := pos + facing * (200.0 - 20.0 * i)
				if land.is_floor(there):
					pos = there
					break
			invuln = maxf(invuln, 0.35)
			_fx("burst", pos, 60.0, 0.3)
		"cyclone":
			cyclone_t = lasting(3.0)
			cyclone_tick = 0.0
			cyclone_k = cast_k
		"storm":
			if storm_t > 0.0 and storm_k > cast_k:
				storm_t += lasting(2.5) * cast_k / storm_k
			else:
				storm_t = lasting(2.5)
				storm_tick = 0.0
				storm_k = cast_k
		"skeletons":
			var n := 4 + _more_skeletons() + (2 if sup("swarm") else 0)
			for i in (ceili(n / 2.0) if triggered else n):
				_raise("skeleton", pos + Vector2.from_angle(TAU * i / 5.0 + 0.4) * (55.0 + 12.0 * (i / 5)), 14.0)
		"golem":
			minions = minions.filter(func(g): return g.kind != "golem")
			_raise("golem", pos + facing * 70.0, 20.0)
		"totem":
			minions = minions.filter(func(g): return g.kind != "totem")
			for i in 1 + up("pair") + (1 if sup("swarm") else 0):
				_raise("totem", pos + facing.rotated(1.2 * i) * 60.0, 9.0)
		"cleave":
			var r := 210.0 * area()
			_area(pos, r, power(3.2, ["attack", "phys"]), 200.0)
			_fx("spin", pos, r, 0.25, facing.angle())
			_fx("wave", pos, r, 0.35)
			jolt = maxf(jolt, 5.0)
		"palm":
			var aim := _aim()
			for i in 3:
				_drop(pos + aim * (75.0 + 95.0 * i), 0.05 + 0.14 * i, 85.0, 2.6, 120.0, "light")
		"barrage":
			_volley(_aim(), 9, 0.14, 1.3, 1.1, false, ["attack", "phys", "proj"])
		"fireball":
			_volley(_aim(), 1, 0.2, 5.0, 2.2, true, ["skill", "fire", "proj"])
		"flicker":
			if _closest(420.0) == null:
				return false
			var jumps := 4 if triggered else 8
			if flick_n > 0 and flick_k > cast_k:
				flick_n += roundi(jumps * cast_k / flick_k)
			else:
				flick_n = jumps
				flick_t = 0.0
				flick_k = cast_k
		"lance":
			_lance(_aim(), 430.0, 40.0, 6.0)
		"orb":
			_shoot_as("orb", _aim(), 1, 1.6, 1.6, ["skill", "cold", "proj"])
		"throw":
			_shoot_as("axe", _aim(), 3, 1.8, 1.5, ["attack", "phys", "proj"])
		"rain":
			_blade_rain(7 if triggered else 14, 2.6, 300.0, 0.09)
		"blades":
			blades_t = lasting(6.0)
			blades_tick = 0.0
			blades_k = cast_k
		"ward":
			ward_t = lasting(4.0)
			ward_tick = 0.0
			ward_k = cast_k
		"chain":
			if not _chain_lightning(6, 3.2):
				return false
		"rage":
			rage_t = lasting(4.0 + 2.0 * up("fury"))
			_fx("wave", pos, 160.0, 0.4)
		"nova":
			_drop(pos, 0.01, 220.0, 2.0, 0.0, "cold", 3.0 + m("freeze"))
			_nova_echoes(2.0, 1.5)
		"quake":
			for i in 1 + up("after"):
				_drop(pos, 0.2 + 0.6 * i, 230.0, 3.5, 60.0, "phys", 0.8)
		"star", "meteor", "snare", "cloud", "blizzard", "pods":
			var target = _best_cluster(380.0)
			if target == null:
				return false
			if id == "star":
				for i in 1 + up("twin"):
					_drop(target, 0.35 + 0.45 * i, 150.0, 4.0, 120.0, "light")
			elif id == "meteor":
				_drop(target, 0.8, 190.0, 7.0, 160.0, "fire")
				for i in 2 * up("rain"):
					_drop(target + _around(90.0, 210.0), 1.0 + 0.2 * i, 110.0, 3.0, 80.0, "fire")
			elif id == "cloud":
				_cloud(target, 180.0, 0.7, lasting(6.0))
			elif id == "blizzard":
				_cloud(target, 190.0, 0.62, lasting(6.0), "blizzard")
			elif id == "pods":
				_pods(4 if triggered else 7, 2.4, target, 120.0)
			else:
				_snare(target, 170.0, 0.55, lasting(2.2))
	sfx(SOUND_OF.get(id, "swing1"))
	return true

const SOUND_OF := {"c_war": "bell", "c_iron": "block", "c_dread": "quake", "ghost": "blink", "hook": "swing2", "vault": "dash", "spikes": "quake", "flame": "fire", "mines": "equip", "ball": "zap", "souls": "raise", "hammer": "axe", "cloud": "cast", "banner": "rage", "hour": "bell", "decoy": "raise", "offering": "boom", "spear": "ice", "spark": "zap", "tempest": "cast", "caustic": "cast", "viper": "swing2", "rend": "axe", "blizzard": "ice", "pods": "cast", "c_dead": "raise", "molten": "axe", "corpse": "blast", "stormbrand": "zap", "shell": "ward", "swap": "blink", "cleave": "axe", "palm": "punch", "barrage": "bow", "fireball": "fire", "charge": "dash", "flicker": "blink", "lance": "zap", "orb": "ice", "throw": "axe", "rain": "cast", "dash": "dash", "roll": "dash", "leap": "dash", "blink": "blink", "cyclone": "axe", "blades": "equip", "storm": "bow", "snare": "swing2", "ward": "ward",
	"rage": "rage", "chain": "zap", "skeletons": "raise", "golem": "raise", "totem": "raise", "meteor": "cast", "star": "cast", "nova": "cast", "quake": "cast"}

## Where the second skill points: the closest enemy, or ahead.
## A shout grows with the crowd that hears it.
func _shout(id: String) -> void:
	var r := 270.0 * area()
	var heard := _near(pos, r).filter(func(e): return e.hp > 0.0 and e.pos.distance_to(pos) < r)
	var n := 0
	for e in heard:
		n += 10 if e.chief else 1
	if boss and boss.pos.distance_to(pos) < r + boss.r:
		n += 10
	n = clampi(n, 2, 10)
	var k := (1.0 + m("cry")) * cast_k
	var sec := lasting(6.0) * (1.6 if sup("longcry") else 1.0)
	match id:
		"c_war":
			war_t = sec
			war_k = 0.04 * n * k
		"c_iron":
			iron_t = sec
			iron_k = minf(0.6, 0.03 * n * k)
			heal(full() * 0.01 * n * k)
			shield = minf(shield_cap(), shield + shield_cap() * 0.01 * n * k)
		"c_dread":
			dread_n = (3 if triggered else 6) + (3 if sup("longcry") else 0)
			dread_k = 0.5 * k
			for e in heard:
				if not e.chief and e.prop == "":
					e.push = (e.pos - pos).normalized() * 260.0
					e.frozen = maxf(e.frozen, 1.0)
		"c_dead":
			for i in clampi(ceili(n / 2.0), 1, 5):
				_raise("skeleton", pos + Vector2.from_angle(TAU * i / 5.0) * 60.0, 10.0)
	if sup("bloodcry"):
		var wound := power(1.0, ["skill", "phys"])
		for e in heard:
			Elements.bleed(self, e, wound)
		if boss and boss.pos.distance_to(pos) < r + boss.r:
			Elements.bleed(self, boss, wound)
	if hero_id == "crier":
		strikes.append(_strike(pos, 0.05, r / area(null), 3.0, 120.0))
	if has("cantor"):
		heal(full() * 0.08)
		shield = minf(shield_cap(), shield + shield_cap() * 0.08)
	_fx("wave", pos, r, 0.45)
	jolt = maxf(jolt, 4.0)

func _aim() -> Vector2:
	var goal = _closest(420.0)
	return (goal - pos).normalized() if goal != null else facing

## Frost Nova also bursts from orbs and spears of ice that are in the air.
func _nova_echoes(mult: float, freeze: float) -> void:
	var left := 3
	for b in bolts:
		if left > 0 and b.look in ["orb", "spear"]:
			left -= 1
			_drop(b.pos, 0.02, 125.0, mult, 20.0, "cold", freeze)

func _shoot_as(look: String, aim: Vector2, n: int, mult: float, size: float, tags: Array) -> void:
	bolt_look = look
	_volley(aim, n, 0.38, mult, size, false, tags)
	bolt_look = ""

## Burning embers fall around a place and burst.
func _embers(at: Vector2, n: int, mult: float) -> void:
	for i in n:
		_drop(at + _around(15.0, 80.0), 0.2 + 0.05 * i, 62.0, mult, 20.0, "fire")

## Places where enemies died in the last 6 seconds, the newest last.
func _fresh_graves(dist: float) -> Array:
	return graves.filter(func(g): return time - g[1] < 6.0 and g[0].distance_to(pos) < dist).map(func(g): return g[0])

func _open_graves(n: int, mult: float, dist: float) -> bool:
	var spots := _fresh_graves(dist).slice(-n - int(f("n")))
	for i in spots.size():
		_drop(spots[i], 0.05 + 0.05 * i, 92.0, mult, 60.0)
		strikes[-1].look = "gore"
	graves = graves.filter(func(g): return not g[0] in spots)
	return not spots.is_empty()

## Brands the enemies closest to the hero that have none yet.
func _brand(n: int, mult: float, sec: float, dist: float) -> bool:
	var done := false
	if foe():
		if boss.pos.distance_to(pos) > dist + boss.r:
			return false
		zones.append({"kind": "brand", "who": boss, "pos": boss.pos, "t": sec, "life": sec, "r": 70.0 * area(), "tick": 0.2, "main": cur, "k": cast_k * (1.0 + 0.5 * (n - 1)), "mult": mult})
		return true
	var near := _near(pos, dist).filter(func(e): return e.hp > 0.0 and e.pos.distance_to(pos) < dist and not zones.any(func(z): return z.kind == "brand" and z.who == e))
	near.sort_custom(func(a, b): return a.max_hp > b.max_hp if a.max_hp != b.max_hp else a.no < b.no)
	for e in near.slice(0, n):
		zones.append({"kind": "brand", "who": e, "pos": e.pos, "t": sec, "life": sec, "r": 70.0 * area(), "tick": 0.2, "main": cur, "k": cast_k, "mult": mult})
		done = true
	return done

## Blows of Far Hand land on two enemies beyond the reach of the weapon.
func _far_hand(from: float, mult: float, tags: Array) -> void:
	var left := 2
	for e in _near(pos, from + 220.0):
		if left > 0 and e.hp > 0.0 and e.pos.distance_to(pos) > from + e.r and e.pos.distance_to(pos) < from + 220.0:
			left -= 1
			_fx("slash", e.pos, 46.0, 0.18, (e.pos - pos).angle())
			_hurt(e, power(mult, tags), Vector2.ZERO)
	if left > 0 and foe() and boss.pos.distance_to(pos) > from + boss.r and boss.pos.distance_to(pos) < from + 220.0:
		_fx("slash", boss.pos, 60.0, 0.18, (boss.pos - pos).angle())
		_hurt_boss(power(mult, tags))

## Bone breaks out of the ground, one spike after another.
func _spikes(aim: Vector2, n: int, mult: float) -> void:
	for i in n + 2 * up("longer") + int(f("n")):
		_drop(pos + aim * (62.0 + 58.0 * i), 0.05 + 0.055 * i, 54.0, mult, 60.0)
		strikes[-1].look = "spike"

func _mine(at: Vector2, mult: float) -> void:
	zones.append({"kind": "mine", "pos": at, "t": 9.0, "life": 9.0, "r": 105.0, "tick": 0.0, "main": cur, "k": cast_k, "mult": mult})

func _cloud(at: Vector2, r: float, mult: float, sec: float, kind := "cloud") -> void:
	var own := "poison" if kind == "cloud" else "cold"
	zones.append({"kind": kind, "el": cur.turned if cur != null and cur.turned != "" else own, "pos": at, "t": sec * (1.0 + 0.4 * up("linger")) * _long(), "life": sec * _long(), "r": r * area(), "tick": 0.0, "main": cur, "k": cast_k, "mult": mult})

func _hammers(n: int, mult: float, tags: Array) -> void:
	n += up("split") + int(m("extra")) + (2 if by_main and sup("multi") else 0) + (4 if by_main and sup("ring") else 0) + int(f("n"))
	if has("onearrow") and n > 1:
		mult *= 1.0 + 0.45 * (n - 1)
		n = 1
	bolt_look = "hammer"
	for i in n:
		_bolt(pos, facing.rotated(TAU * i / n) * 400.0, power(mult, tags), 1.3, 900.0, 0.0, 60)
	bolt_look = ""

## Appears beside a random enemy in range and cuts everything around it.
func _flicker(range_: float, mult: float, tags: Array) -> bool:
	var goal := Vector2.ZERO
	var gap := 0.0
	if foe():
		if boss.pos.distance_to(pos) > range_ + boss.r:
			return false
		goal = boss.pos
		gap = boss.r
	else:
		var near := _near(pos, range_).filter(func(e): return e.hp > 0.0 and e.pos.distance_to(pos) < range_)
		if near.is_empty():
			return false
		var pick: Enemy = near[rng.randi_range(0, near.size() - 1)]
		# One jump in three goes to a miniboss, or he would drown in his own crowd.
		if rng.randf() < 0.33:
			for e in near:
				if e.chief:
					pick = e
					break
		goal = pick.pos
	var from := pos
	var side := Vector2.from_angle(rng.randf() * TAU)
	pos = goal + side * (gap + 30.0)
	if boss:
		_in_arena()
	else:
		_stay()
	aim_dir = (goal - pos).normalized()
	facing = aim_dir
	attack_age = 0.0
	invuln = maxf(invuln, 0.24)
	var r := 92.0 * area()
	_area(goal, r, power(mult, tags), 70.0)
	for i in int(f("n")):
		# The second strike of the same step lands on another enemy, or on the boss again.
		var other := goal
		if not foe():
			var rest := _near(pos, range_).filter(func(e): return e.hp > 0.0 and e.pos.distance_to(goal) > r * 0.6 and e.pos.distance_to(pos) < range_)
			if rest.is_empty():
				break
			other = rest[rng.randi_range(0, rest.size() - 1)].pos
		_area(other, r, power(mult, tags), 70.0)
		_fx("spin", other, r, 0.2, aim_dir.angle())
	fx.append({"kind": "flick", "el": el, "pos": pos, "from": from, "r": r, "t": 0.0, "life": 0.28, "ang": aim_dir.angle()})
	if up("after_image") > 0:
		_area(from, r, power(mult * 0.5, tags), 40.0)
		_fx("spin", from, r, 0.18, aim_dir.angle())
	if by_main and sup("spirit"):
		_volley(aim_dir, 1, 0.2, mult * 0.5, 1.5, false, ["attack", "phys", "proj"])
	return true

## Burns everything on a straight line at once.
func _lance(aim: Vector2, length: float, width: float, mult: float) -> void:
	width *= area()
	power(mult, ["skill", "fire"])
	for turn in ([0.0, PI] if up("prism") > 0 else [0.0]) + ([0.0 if foe() else 0.4] if f("n") > 0.0 else []):
		var dir := aim.rotated(turn)
		var mid := pos + dir * length * 0.5
		for e in _near(mid, length * 0.5 + 30.0):
			var to: Vector2 = e.pos - pos
			var along := to.dot(dir)
			if along > -10.0 and along < length and absf(to.cross(dir)) < width + e.r:
				_hurt(e, power(mult, ["skill", "fire"]), dir * 60.0)
		if boss:
			var to: Vector2 = boss.pos - pos
			if to.dot(dir) > 0.0 and to.dot(dir) < length + boss.r and absf(to.cross(dir)) < width + boss.r:
				_hurt_boss(power(mult, ["skill", "fire"]))
		fx.append({"kind": "beam", "el": el, "pos": pos, "r": length, "w": width, "t": 0.0, "life": 0.32, "ang": dir.angle()})

## Swords fall on random enemies, one after another.
func _blade_rain(n: int, mult: float, dist: float, gap: float) -> void:
	n += 2 * up("hail") + int(f("n"))
	var near := _near(pos, dist)
	for i in n:
		var at := pos + _around(60.0, dist * 0.8)
		if boss:
			at = boss.pos + _around(0.0, 70.0)
		elif not near.is_empty():
			at = near[rng.randi_range(0, near.size() - 1)].pos + _around(0.0, 25.0)
		_drop(at, 0.32 + gap * i, 66.0, mult, 30.0)
		strikes[-1].look = "sword"

func _around(from: float, to: float) -> Vector2:
	return Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(from, to)

func _more_skeletons() -> int:
	return int(m("minions")) + up("legion") + (3 if has("bonecrown") else 0) + (1 if hero_id == "binder" else 0)

## A delayed hit that remembers which skill made it.
func _drop(at: Vector2, wait: float, r: float, mult: float, push: float, element := "phys", freeze := 0.0) -> void:
	var s := _strike(at, wait, r, mult, push, element)
	s.r = r * area()
	if cur != null and cur.turned != "":
		s.el = cur.turned
		if element == "cold":
			freeze = 0.0
	s.freeze = freeze
	s.main = cur
	s.k = cast_k
	strikes.append(s)

## Drawn Out for a main skill. Skills with a button already count it in lasting().
func _long() -> float:
	return (1.5 if cur != null and cur == lead and sup("drawnout") else 1.0) * (1.0 + f("long"))

func _snare(at: Vector2, r: float, mult: float, sec: float) -> void:
	sec *= _long()
	zones.append({"kind": "snare", "pos": at, "t": sec, "life": sec, "r": r * area(), "tick": 0.0, "main": cur, "k": cast_k, "mult": mult})

func _chain_lightning(jumps: int, mult: float) -> bool:
	if foe():
		if boss.pos.distance_to(pos) > 460.0:
			return false
		_fx("zap", boss.pos, 0.0, 0.25)
		_hurt_boss(power(mult * (1.9 + 0.3 * up("fork") + 0.15 * f("n")), ["skill", "light"]))
		return true
	var at := pos
	var done := []
	for i in jumps + 2 * up("fork") + int(f("n")):
		var best: Enemy = null
		var d := 420.0 if i == 0 else 230.0
		for e in _near(at, d):
			if e.hp > 0.0 and not e in done and e.pos.distance_to(at) < d:
				d = e.pos.distance_to(at)
				best = e
		if best == null:
			break
		done.append(best)
		fx.append({"kind": "arc", "pos": best.pos, "from": at, "r": 0.0, "t": 0.0, "life": 0.25, "ang": 0.0})
		at = best.pos
		_hurt(best, power(mult, ["skill", "light"]), Vector2.ZERO)
	return not done.is_empty()

func _raise(kind: String, at: Vector2, life: float) -> void:
	var g := Minion.new()
	g.kind = kind
	g.pos = land.push(at, 12.0)
	g.mine = cur
	g.t = life * (1.0 + m("minion_life")) * (1.6 if sup("longdead") else 1.0) * (1.0 + f("long"))
	g.next = 0.7 + rng.randf() * 0.3
	if kind == "skeleton":
		var old := minions.filter(func(o): return o.kind == "skeleton")
		if old.size() >= MAX_SKELETONS:
			minions.erase(old[0])
	minions.append(g)

func _minions(dt: float) -> void:
	for g in minions:
		cur = g.mine
		var pace: float = (1.4 if sup("frenzy") else 1.0) * (1.0 + 0.15 * lit.get("v_bone", 0.0)) * (1.6 if puppet_t > 0.0 else 1.0) * (1.0 + m("minion_speed") + f("pace"))
		if beat % 15 == 0 and sup("legionfire"):
			var heat := power(0.5, ["minion", "fire"])
			for e in _near(g.pos, 80.0):
				if e.hp > 0.0 and e.pos.distance_to(g.pos) < 80.0:
					_burn(e, heat)
			if foe() and boss.pos.distance_to(g.pos) < 60.0 + boss.r:
				_burn(boss, heat)
		g.t -= dt
		g.age += dt
		g.next -= dt
		g.since += dt
		g.moving = false
		if g.age < 0.6:
			continue
		if g.pos.distance_to(pos) > 650.0:
			g.pos = pos - facing * 50.0
		var sight := 420.0 if g.kind == "totem" else 260.0
		var goal = null
		var gap := 16.0
		if foe():
			goal = boss.pos
			gap = boss.r
		else:
			var d := sight
			for e in _near(g.pos, sight if g.kind == "totem" else 150.0):
				if e.hp > 0.0 and e.pos.distance_to(g.pos) < d:
					d = e.pos.distance_to(g.pos)
					goal = e.pos
					gap = e.r
		if g.kind == "decoy":
			if g.t <= 0.0:
				_drop(g.pos, 0.01, 170.0, 5.0, 160.0, "fire")
			continue
		if g.kind == "totem":
			if goal != null and g.next <= 0.0 and g.pos.distance_to(goal) < sight + gap:
				g.next = 0.7 / pace
				g.since = 0.0
				var v: Vector2 = (goal - g.pos).normalized()
				_volley(v, 1, 0.2, atk.mult if g.mine == lead else 1.3, 0.85, true, ["minion", "fire", "proj"], g.pos + Vector2(0, -20))
				sfx("fire")
			continue
		var big: bool = g.kind == "golem"
		var hit: float = 44.0 if big else 26.0
		var walk: Vector2 = pos + (g.pos - pos).limit_length(110.0)
		if goal != null:
			walk = goal
		var to: Vector2 = walk - g.pos
		if goal != null and to.length() < hit + gap:
			g.dir = to
			if g.next <= 0.0:
				g.next = (1.2 if big else 0.75) / pace
				g.since = 0.0
				var tags := ["minion", "phys"]
				if big:
					_area(g.pos, 92.0 * area(), power(2.1 * (1.0 + 0.5 * up("titan")), tags), 170.0)
					_fx("slam", g.pos, 92.0 * area(), 0.3)
					sfx("quake")
				else:
					var wide := 34.0 * area()
					_area(goal, wide, power(atk.mult if g.mine == lead else 0.55, tags), 40.0)
					# Skeletons hold up what they strike, so they also guard the hero.
					for e in _near(goal, wide):
						if e.chief.is_empty() and e.pos.distance_to(goal) < wide + e.r:
							e.slow_t = maxf(e.slow_t, 0.9)
		elif to.length() > 6.0:
			g.moving = true
			g.dir = to
			g.pos += to.limit_length(1.0) * (125.0 if big else 215.0) * dt
		for o in minions:
			if o != g and not o.kind in ["totem", "decoy"] and o.pos.distance_squared_to(g.pos) < 600.0:
				g.pos += (g.pos - o.pos + Vector2(0.1, 0.0)).normalized() * 50.0 * dt
		g.pos = land.push(g.pos, 12.0)
		if g.t <= 0.0 and g.kind == "skeleton" and has("collar"):
			strikes.append(_strike(g.pos, 0.05, 90.0, 2.0, 80.0))
	cur = null
	minions = minions.filter(func(g): return g.t > 0.0)

func _passives(dt: float) -> void:
	thirst = minf(5.0, thirst + 5.0 * dt)
	leech = minf(6.0, leech + 6.0 * dt)
	stone_next = maxf(0.0, stone_next - dt)
	streak_t -= dt
	if streak_t <= 0.0:
		streak = 0
	if has("trail"):
		trail_drop -= dt
		if move_t > 0.2 and trail_drop <= 0.0:
			trail_drop = 0.16
			trails.append({"pos": pos, "t": 2.4})
		trail_tick -= dt
		if trail_tick <= 0.0:
			trail_tick = 0.4
			for i in range(0, trails.size(), 2):
				_area(trails[i].pos, 40.0 * area(), power(0.45, ["fire"]), 0.0)
		for p in trails:
			p.t -= dt
		trails = trails.filter(func(p): return p.t > 0.0)
	rime_next = maxf(0.0, rime_next - dt)
	if lit.has("v_pyre"):
		_pay(minf(full() * 0.01 * dt, maxf(0.0, (shield if has("hollow") else hp) - 1.0)))
		pyre_tick -= dt
		if pyre_tick <= 0.0:
			pyre_tick = 0.5
			var heat := power(0.55 * lit.v_pyre, ["skill", "fire"])
			for e in _near(pos, PYRE):
				if e.hp > 0.0 and e.pos.distance_to(pos) < PYRE:
					_burn(e, heat)
			if foe() and boss.pos.distance_to(pos) < PYRE + boss.r:
				_burn(boss, heat)
	if beat % 10 == 0 and lit.has("h_weak"):
		weak_near = (boss != null and _hex("h_weak", boss) > 0.0) or _near(pos, 260.0).any(func(e): return e.hp > 0.0 and _hex("h_weak", e) > 0.0)
	if not banner.is_empty():
		banner.t -= dt
		if banner.t <= 0.0:
			banner = {}
	if has("orbit"):
		orbit_tick -= dt
		if orbit_tick <= 0.0:
			orbit_tick = 0.25
			for p in orbit_spots():
				_area(p, 30.0 * area(), power(0.55, ["phys"]), 60.0)
	if has("pulse"):
		pulse_next -= dt
		if pulse_next <= 0.0:
			pulse_next = 4.0
			_drop(pos, 0.01, 175.0, 1.8, 40.0, "cold", 0.6)
			strikes[-1].tags = ["passive", "cold"]
	if has("bell"):
		bell_next -= dt
		if bell_next <= 0.0:
			bell_next = 8.0
			_area(pos, 230.0, power(0.6, ["phys"]), 0.0, 1.0)
			_fx("wave", pos, 230.0, 0.5)
			sfx("bell")
	if has("ember"):
		ember_next -= dt
		if ember_next <= 0.0:
			ember_next = 6.0
			strikes.append(_strike(pos, 0.01, 190.0, 2.0, 80.0, "fire"))
			sfx("fire")
	if has("comet"):
		comet_next -= dt
		var spot = _best_cluster(420.0) if comet_next <= 0.0 else null
		if spot != null:
			comet_next = 10.0
			strikes.append(_strike(spot, 0.6, 160.0, 6.0, 120.0, "cold"))
			strikes[-1].freeze = 1.0
	if has("cradle"):
		heal(0.3 * minions.size() * dt)
	if has("candelabra") and beat % 20 == 0:
		burning_n = _near(pos, 260.0).filter(func(e): return e.burn_t > 0.0).size() + (3 if boss and boss.burn_t > 0.0 else 0)
	glass_next -= dt
	if has("hourglass") and glass_next <= 0.0 and hp > 0.0 and hp < max_hp * 0.3:
		glass_next = 45.0
		hour_t = 4.0
		_fx("wave", pos, 420.0, 0.5)
	if has("robe"):
		robe_tick -= dt
		if robe_tick <= 0.0:
			robe_tick = 0.5
			for e in _near(pos, 150.0):
				if e.pos.distance_to(pos) < 150.0:
					Elements.poison(self, e, power(0.24, ["poison"]))
			if boss and boss.pos.distance_to(pos) < 150.0 + boss.r:
				Elements.poison(self, boss, power(0.24, ["poison"]))
	if has("wisp"):
		wisp_next -= dt
		if wisp_next <= 0.0:
			var goal = _closest(400.0)
			if goal != null:
				wisp_next = 0.85
				var from := wisp_spot()
				_bolt(from, (goal - from).normalized() * 600.0, power(1.2, ["minion", "light"]), 0.8, 460.0, 0.0, 1)
	if has("crown"):
		crown_next -= dt
		if crown_next <= 0.0:
			crown_next = 2.5
			if boss:
				_fx("zap", boss.pos, 0.0, 0.25)
				_hurt_boss(power(3.5, ["light"]))
				sfx("zap")
			else:
				var near := _near(pos, 340.0)
				for i in mini(3, near.size()):
					var e: Enemy = near[rng.randi_range(0, near.size() - 1)]
					_fx("zap", e.pos, 0.0, 0.25)
					_hurt(e, power(2.2, ["light"]), Vector2.ZERO)
				if not near.is_empty():
					sfx("zap")

func orbit_spots() -> Array:
	var out := []
	for i in 3:
		out.append(pos + Vector2.from_angle(-time * 3.4 + TAU * i / 3.0) * 84.0)
	return out

func wisp_spot() -> Vector2:
	return pos + Vector2(cos(time * 1.7) * 40.0, -46.0 + sin(time * 2.3) * 9.0)

func _closest(dist: float):
	if foe():
		return boss.pos if boss.pos.distance_to(pos) < dist + boss.r else null
	var best = null
	var d := dist
	for e in _near(pos, dist):
		if e.hp > 0.0 and e.pos.distance_to(pos) < d and (e.pos.distance_to(pos) < 110.0 or land.sees(pos, e.pos)):
			d = e.pos.distance_to(pos)
			best = e.pos
	return best

func _strike(at: Vector2, wait: float, r: float, mult: float, push: float, element := "phys") -> Dictionary:
	return {"pos": at, "t": wait, "life": wait, "r": r * area(null), "look": "", "tags": ["skill", element], "el": element, "mult": mult, "flat": 0.0, "push": push, "freeze": 0.0, "main": null, "k": 1.0}

func _best_cluster(dist: float):
	if foe() and boss.pos.distance_to(pos) < dist + boss.r:
		return boss.pos
	var best = null
	var score := 0
	for i in range(0, enemies.size(), maxi(1, enemies.size() / 24)):
		var e: Enemy = enemies[i]
		if e.pos.distance_to(pos) > dist:
			continue
		var n := _near(e.pos, 150.0).size()
		if n > score:
			score = n
			best = e.pos
	return best

func _nearest(d: float):
	var best = null
	for e in _near(pos, d + 20.0):
		var dd: float = e.pos.distance_to(pos) - e.r
		if dd < d:
			d = dd
			best = e.pos
	if foe() and boss.pos.distance_to(pos) - boss.r < d:
		best = boss.pos
	return best

## The basic attack: a plain hit with the weapon in hand. Nothing from the main skill applies to it.
func _basic(dt: float) -> void:
	basic_t -= dt
	basic_age += dt
	if basic_t > 0.0:
		return
	var target = _nearest(reach(weapon.range))
	if target == null:
		return
	basic_t = weapon.rate / _haste()
	basic_age = 0.0
	basic_dir = (target - pos).normalized()
	cur = lead if has("hand") else null
	hands_now = true
	basics += 1
	if lunge:
		lunge = false
		cast_k = 5.0
	if weapon.arc > 0.0:
		_swing(basic_dir, weapon)
	else:
		_volley(basic_dir, 3 if has("longbow") else 1, 0.13, weapon.mult, 0.8, weapon_id == "fire", weapon.tags)
		if has("longbow"):
			for i in mini(3, bolts.size()):
				bolts[-1 - i].pierce += 4
	if has("gavel") and basics % 4 == 0:
		_area(pos, 190.0, power(1.0, ["attack", "phys"]), 40.0, 0.8)
		_fx("wave", pos, 190.0, 0.4)
		sfx("bell")
	if has("harvest") and basics % 3 == 0:
		_shoot_as("axe", basic_dir, 1, 1.2, 1.1, ["attack", "phys", "proj"])
	cur = null
	cast_k = 1.0
	if has("knuckles") and basics % 5 == 0:
		_area(pos, 175.0, power(1.7, ["attack", "phys"]), 150.0)
		_fx("wave", pos, 175.0, 0.3)
	hands_now = false
	sfx(BASIC_SOUND[weapon_id])

const BASIC_SOUND := {"sword": "swing1", "axe": "axe", "fists": "punch", "bow": "bow", "fire": "fire"}

func _attack(dt: float) -> void:
	attack_t -= dt
	if attack_age > 2.0:
		pace_n = 0
	if echo_t > 0.0:
		echo_t -= dt
		if echo_t <= 0.0:
			var again = _nearest(reach())
			if again != null:
				_use_main(again, 1.0 if echo_full else 0.45)
			echo_full = false
	if attack_t > 0.0 or not main_on:
		return
	var target = _nearest(reach())
	if target == null:
		return
	attack_t = attack_time()
	if "pace" in lead.supports:
		pace_n = mini(12, pace_n + 1)
	if "tax" in lead.supports and _can_pay(8.0):
		_pay(1.0)
	if has("eye") and uses % 12 == 11:
		var struck := _near(pos, 330.0)
		for i in mini(6, struck.size()):
			var e: Enemy = struck[rng.randi_range(0, struck.size() - 1)]
			_fx("zap", e.pos, 0.0, 0.25)
			_hurt(e, power(3.0, ["light"]), Vector2.ZERO)
		if boss:
			_fx("zap", boss.pos, 0.0, 0.25)
			_hurt_boss(power(6.0, ["light"]))
		sfx("zap")
	aim_dir = (target - pos).normalized()
	attack_age = 0.0
	var k := (3.0 if empowered else 1.0) * (0.8 if has("echoblade") else 1.0)
	empowered = false
	if dread_n > 0:
		dread_n -= 1
		k *= 1.0 + dread_k
	combo += 1
	uses += 1
	var strong := combo >= wave_hits()
	if strong:
		combo = 0
	k *= _blow(lead)
	if uses % 4 == 0:
		k *= 1.0 + form.get("nth", 0.0)
	for i in (2 if strong and has("oath") else 1):
		_use_main(target, k * (2.0 if strong else 1.0))
	if "echo" in lead.supports:
		echo_t = 0.16
	_after_use(lead, k, pos)
	if uses % 6 == 0:
		_trigger("rhythm")
	if has("echoing") and rng.randf() < 0.2:
		attack_t = 0.07
	if hero_id == "monk":
		palm += 1
		if palm >= 10 or rng.randf() < 0.15:
			palm = 0
			_area(target, 85.0 * area(), power(2.6, ["attack", "phys"]), 140.0)
			_fx("burst", target, 85.0 * area(), 0.25)
	if has("coil") and rng.randf() < 0.25:
		var near := _near(pos, 300.0)
		for i in mini(3, near.size()):
			var e: Enemy = near[rng.randi_range(0, near.size() - 1)]
			_fx("zap", e.pos, 0.0, 0.2)
			_hurt(e, power(1.5, ["light"]), Vector2.ZERO)
		if boss:
			_fx("zap", boss.pos, 0.0, 0.2)
			_hurt_boss(power(1.5, ["light"]))

## One use of the main skill. Supports apply through by_main.
func _use_main(target: Vector2, k: float) -> void:
	cur = lead
	cast_k = k
	var aim: Vector2 = (target - pos).normalized()
	var mult: float = atk.mult
	var more := int(f("n"))
	match main_id:
		"barrage":
			_volley(aim, 3, 0.12, mult, 1.0, false, atk.tags)
		"fireball":
			_volley(aim, 1, 0.13, mult, 1.0 if k < 2.0 else 1.5, true, atk.tags)
		"storm":
			for i in 6 + more:
				_volley(aim.rotated(TAU * i / (6.0 + more)), 1, 0.16, mult, 1.0, false, atk.tags)
		"meteor":
			for i in 1 + more:
				_drop(_crowd(target) + (_around(20.0, 70.0) if i > 0 else Vector2.ZERO), 0.6 + 0.18 * i, 120.0, mult, 90.0, "fire")
			for i in up("rain"):
				_drop(target + _around(60.0, 170.0), 0.8, 90.0, mult * 0.5, 60.0, "fire")
		"star":
			for i in 1 + up("twin") + more:
				_drop(_crowd(target) + (_around(20.0, 60.0) if i > up("twin") else Vector2.ZERO), 0.32 + 0.3 * i, 105.0, mult / (1.0 + 0.4 * up("twin")), 60.0, "light")
		"nova":
			for i in 1 + more:
				_drop(pos, 0.01 + 0.3 * i, 190.0, mult, 30.0, "cold", 0.35 + 0.3 * m("freeze"))
			_nova_echoes(mult * 0.6, 0.35)
		"quake":
			for i in 1 + up("after") + more:
				_drop(pos, 0.12 + 0.4 * i, 200.0, mult / (1.0 + 0.4 * up("after")), 50.0)
		"chain":
			_chain_lightning(5, mult)
		"snare":
			_snare(_crowd(target), 135.0, mult, 2.0)
			for i in more:
				_snare(_crowd(target) if foe() else target, 135.0, mult, 2.0)
		"cyclone":
			cyclone_t = maxf(cyclone_t, 0.5)
			cyclone_k = k
		"blades":
			blades_t = maxf(blades_t, 0.7)
			blades_k = k
		"flicker":
			_flicker(reach(), mult, atk.tags)
		"lance":
			_lance(aim, reach() * 1.1, 26.0, mult)
		"orb":
			_shoot_as("orb", aim, 1, mult, 1.2, atk.tags)
		"throw":
			_shoot_as("axe", aim, 1, mult, 1.2, atk.tags)
		"rain":
			_blade_rain(3, mult, reach(), 0.1)
		"spikes":
			_spikes(aim, 5, mult)
		"flame":
			flame_t = maxf(flame_t, 0.45)
			flame_k = k
		"mines":
			if zones.filter(func(z): return z.kind == "mine").size() < 10 + 4 * up("cluster") + 6 * more:
				for i in 1 + up("cluster") + more:
					_mine(pos + _around(45.0, 120.0), mult)
				sfx("equip")
		"ball":
			_shoot_as("ball", aim, 1, mult, 1.1, atk.tags)
		"souls":
			_shoot_as("soul", aim, 3, mult, 0.9, atk.tags)
		"hammer":
			_hammers(1, mult, atk.tags)
		"cloud":
			for i in 1 + more:
				_cloud(_crowd(target) if i == 0 or foe() else target, 105.0, mult, 2.6)
		"blizzard":
			for i in 1 + more:
				_cloud(_crowd(target) if i == 0 or foe() else target, 120.0, mult, 2.6, "blizzard")
		"pods":
			_pods(3, mult, _crowd(target), 75.0)
		"tempest":
			_thunder(3 + up("wrath"), mult, reach(), 62.0)
		"spear":
			bolt_look = "spear"
			_volley(aim, 1, 0.16, mult, 1.1, false, atk.tags)
			bolt_look = ""
		"spark":
			_shoot_as("spark", aim, 3, mult, 0.9, atk.tags)
		"caustic":
			bolt_look = "caustic"
			_volley(aim, 1, 0.2, mult, 1.0 if k < 2.0 else 1.4, true, atk.tags)
			bolt_look = ""
		"molten":
			_swing(aim, atk if f("all") == 0.0 else atk.merged({"arc": 4.0}, true))
			_embers(target, 2 + more, mult * 0.6)
		"corpse":
			if not _open_graves(3, mult, reach()):
				# Nobody died here yet, so the ground opens under the crowd, but weaker.
				_drop(_crowd(target), 0.12, 78.0, mult * 0.8, 40.0)
				strikes[-1].look = "gore"
		"stormbrand":
			if zones.filter(func(z): return z.kind == "brand" and z.main == lead).size() < 5 + 3 * more:
				_brand(1 + more, mult, 4.0 * _long(), reach())
		"skeletons":
			var most := mini(MAX_SKELETONS, 5 + more + _more_skeletons() + (2 if sup("swarm") else 0))
			var have := minions.filter(func(g): return g.kind == "skeleton" and g.mine == lead).size()
			if have < most:
				# Two at a time while more than half are missing.
				for i in (2 if have * 2 < most else 1):
					_raise("skeleton", pos + _around(45.0, 70.0), 16.0)
				sfx("raise")
		"totem":
			if minions.filter(func(g): return g.mine == lead).size() < 1 + more + up("pair") + (1 if sup("swarm") else 0):
				_raise("totem", pos + aim * 70.0, 9.0)
				sfx("raise")
		_:
			var hit := atk.duplicate()
			hit.range *= 1.0 if k < 2.0 else 1.3
			if f("all") > 0.0:
				hit.arc = 4.0
			_swing(aim, hit)
	if f("embers") > 0.0:
		_embers(target, int(f("embers")), mult * 0.4)
	if f("leave") > 0.0 and uses % 4 == 0 and zones.size() < 16:
		_cloud(target, 80.0, 0.3, 2.5)
	if SOUND_MAIN.has(main_id):
		sfx(SOUND_MAIN[main_id])
	cur = null
	cast_k = 1.0

const SOUND_MAIN := {"molten": "axe", "corpse": "blast", "stormbrand": "zap", "spear": "ice", "spark": "zap", "caustic": "cast", "viper": "swing2", "rend": "swing1", "pods": "cast", "spikes": "quake", "ball": "zap", "souls": "cast", "hammer": "axe", "cloud": "cast", "flicker": "swing1", "lance": "zap", "orb": "ice", "throw": "axe", "rain": "swing2", "cleave": "axe", "palm": "punch", "barrage": "bow", "fireball": "fire", "storm": "bow", "chain": "zap", "meteor": "cast", "star": "cast", "snare": "swing2"}

func _crowd(target: Vector2) -> Vector2:
	var best = _best_cluster(reach())
	return best if best != null else target

## A melee hit with the numbers of the main skill or of the weapon.
func _swing(aim: Vector2, with: Dictionary) -> void:
	var rr := reach(with.range) * area()
	power(1.0, with.tags)
	for e in _near(pos, rr + 20.0):
		var to: Vector2 = e.pos - pos
		if to.length() < rr + e.r and absf(aim.angle_to(to)) < with.arc:
			_hurt(e, power(with.mult, with.tags), to.normalized() * 90.0)
	if boss and boss.pos.distance_to(pos) < rr + boss.r:
		_hurt_boss(power(with.mult, with.tags))
	_fx("spin" if with.arc > PI else "slash", pos, rr, 0.18, aim.angle())
	# Basic swings look paler, so the main skill stands out.
	fx[-1].look = el if by_main else "basic"
	if by_main and sup("farhand") and cur == lead:
		_far_hand(rr, with.mult, with.tags)
	if by_main and sup("spirit") and cur == lead:
		_volley(aim, 1, 0.2, with.mult * 0.5, 1.5, false, with.tags + ["proj"])
	if f("wave") > 0.0:
		_volley(aim, 1, 0.2, with.mult * f("wave"), 1.5, false, with.tags + ["proj"])
		bolts[-1].pierce += 6

## Main skills whose "n" adds projectiles to each volley. The others count something else.
const SHOTS := ["barrage", "fireball", "throw", "orb", "ball", "souls", "spear", "spark", "caustic"]

## Fires projectiles in a fan. Fiery ones explode. Supports and bonuses to projectiles are applied here.
func _volley(aim: Vector2, n: int, spread: float, mult: float, size: float, fiery: bool, tags: Array, from := Vector2.INF) -> void:
	var speed := (430.0 if fiery else 680.0) * (1.0 + m("projspeed"))
	var dist := maxf(reach(), 330.0) * 1.25
	n += up("split") + int(m("extra"))
	if main_id in SHOTS:
		n += int(f("n"))
	size *= 1.0 + f("big")
	if by_main:
		n += 2 if sup("multi") else 0
		speed *= (1.6 if sup("faster") else 1.0) * (0.6 if sup("slower") else 1.0)
		size *= 1.35 if sup("slower") else 1.0
		if sup("ring") and from == Vector2.INF:
			n += 4
			spread = TAU / n
	if has("onearrow") and n > 1:
		mult *= 1.0 + 0.45 * (n - 1)
		n = 1
	for i in n:
		var v := aim.rotated((i - (n - 1) * 0.5) * spread) * speed
		_bolt(pos + aim * 16.0 if from == Vector2.INF else from, v, power(mult, tags), size, dist,
			74.0 * size * (area() + 0.3 * up("wide")) * (1.4 if has("bough") else 1.0) if fiery else 0.0, up("pierce") + int(m("pierce")))

func _bolt(from: Vector2, v: Vector2, dmg: float, size: float, dist: float, blast: float, pierce: int) -> void:
	var b := {"pos": from, "v": v, "dmg": dmg, "size": size, "t": dist / v.length(), "pierce": pierce, "hit": [], "blast": blast,
		"main": cur, "life": dist / v.length(), "fork": false, "jumps": 0, "back": false, "look": bolt_look, "tick": 0.0, "el": el, "seek": bolt_look == "soul" or (by_main and sup("seek")), "from": from, "turn": v.angle(), "far": 30.0}
	if bolt_look == "soul":
		b.v = v * rng.randf_range(0.55, 0.75)
		b.t = 2.2
		b.life = b.t
	elif bolt_look == "hammer":
		b.pierce = 60
		b.t = 2.6
		b.life = b.t
	elif bolt_look == "spark":
		b.v = v * rng.randf_range(0.42, 0.55)
		b.pierce = 60
		b.t = 2.1
		b.life = b.t
		b.far = 0.0
	elif bolt_look == "spear":
		b.pierce = 60
	elif bolt_look != "" and bolt_look != "caustic":
		b.v = v * (0.75 if bolt_look == "axe" else 0.32)
		b.pierce = 60
		b.back = bolt_look == "axe"
		b.t = dist / b.v.length()
		b.life = b.t
	if by_main:
		b.pierce += 3 if sup("pierce") else 0
		b.fork = sup("fork")
		b.jumps = 2 if sup("ricochet") else 0
		b.back = (sup("back") or b.back or f("back") > 0.0) and bolt_look != "hammer"
		b.pierce += int(f("pierce"))
		b.fork = b.fork or f("fork") > 0.0
		b.jumps += int(f("jumps"))
		b.seek = b.seek or f("seek") > 0.0
	bolts.append(b)

func _bolts(dt: float) -> void:
	var born := []
	for b in bolts:
		cur = b.main
		el = b.el
		if b.look == "spark":
			# Wanders about, and can strike the same enemy again after a while.
			b.tick -= dt
			if b.tick <= 0.0:
				b.tick = 0.14
				b.v = b.v.rotated(rng.randf_range(-0.85, 0.85))
				b.far += 0.14
				if b.far > 0.5:
					b.far = 0.0
					b.hit = []
			if boss == null and land.stops(b.pos + b.v * dt * 2.0):
				b.v = -b.v
		if b.look == "hammer":
			# Out in a spiral around the place it was thrown from.
			b.turn += 5.2 * dt * (b.v.length() / 400.0)
			b.far += 62.0 * dt
			b.pos = b.from + Vector2.from_angle(b.turn) * b.far
			b.tick -= dt
			if b.tick <= 0.0:
				b.tick = 0.7
				b.hit = []
		else:
			if b.seek:
				var next = boss.pos if boss and not boss in b.hit else _next_target(b)
				if next != null:
					b.v = b.v.rotated(clampf(b.v.angle_to(next - b.pos), -7.0 * dt, 7.0 * dt))
			b.pos += b.v * dt
			if b.look != "soul" and boss == null and land.stops(b.pos):
				# Fireballs still burst where they meet a wall.
				if b.blast > 0.0:
					_area(b.pos, b.blast, b.dmg, 70.0)
					_burst_at(b)
				b.t = 0.0
				b.fork = false
				if not b.back:
					continue
		b.t -= dt
		if b.look == "ball":
			b.tick -= dt
			if b.tick <= 0.0:
				b.tick = 0.22
				var left := 3
				for e in _near(b.pos, 135.0 * area()):
					if left > 0 and e.hp > 0.0 and e.pos.distance_to(b.pos) < 135.0 * area():
						left -= 1
						fx.append({"kind": "arc", "pos": e.pos, "from": b.pos, "r": 0.0, "t": 0.0, "life": 0.2, "ang": 0.0})
						_hurt(e, b.dmg * 0.6, Vector2.ZERO)
				if boss and boss.pos.distance_to(b.pos) < 135.0 * area() + boss.r:
					fx.append({"kind": "arc", "pos": boss.pos, "from": b.pos, "r": 0.0, "t": 0.0, "life": 0.2, "ang": 0.0})
					_hurt_boss(b.dmg * 0.6)
		if b.look == "orb":
			b.tick -= dt
			if b.tick <= 0.0:
				# The orb throws ice shards while it drifts.
				b.tick = 0.11
				var c: Dictionary = b.duplicate()
				c.merge({"hit": [], "v": Vector2.from_angle(b.t * 9.0 + b.pos.x) * 520.0, "dmg": b.dmg * 0.55, "size": 0.9, "t": 0.36, "life": 0.36, "pierce": 1, "fork": false, "jumps": 0, "back": false, "look": "ice", "seek": false}, true)
				born.append(c)
		var met = null
		if boss and not boss in b.hit and b.pos.distance_to(boss.pos) < boss.r + 8.0 * b.size:
			met = boss
		else:
			for e in _near(b.pos, 30.0):
				if e.hp > 0.0 and not e in b.hit and e.pos.distance_to(b.pos) < e.r + 9.0 * b.size:
					met = e
					break
		if met != null:
			b.hit.append(met)
			if b.blast > 0.0:
				_area(b.pos, b.blast, b.dmg, 70.0)
				if has("bough"):
					for e in _near(b.pos, b.blast):
						_burn(e, b.dmg * 0.18)
				sfx("boom" if b.size > 1.5 else "blast")
				_burst_at(b)
			elif met is Boss:
				_hurt_boss(b.dmg)
			else:
				_hurt(met, b.dmg, b.v.normalized() * 60.0)
				if b.look in ["ice", "spear"] and b.el == "cold" and rng.randf() < 0.12:
					met.frozen = maxf(met.frozen, 0.8)
			if b.fork:
				b.fork = false
				for side in [-0.5, 0.5]:
					var c: Dictionary = b.duplicate()
					c.hit = [met]
					c.v = b.v.rotated(side)
					c.dmg = b.dmg * 0.6
					c.blast = b.blast * 0.8
					if c.look == "hammer":
						c.look = ""
					c.t = maxf(b.t, 0.35)
					born.append(c)
				b.t = 0.0
				b.back = false
			elif b.hit.size() > b.pierce:
				var next = _next_target(b) if b.jumps > 0 else null
				if next != null:
					b.jumps -= 1
					b.pierce += 1
					b.v = (next - b.pos).normalized() * b.v.length()
					b.t = maxf(b.t, 0.5)
				else:
					b.t = 0.0
					b.back = false
		if b.t <= 0.0 and b.back:
			b.back = false
			b.v = -b.v
			b.t = b.life
			b.hit = []
	cur = null
	bolts = bolts.filter(func(b): return b.t > 0.0)
	bolts.append_array(born)
	# A hard cap keeps extreme builds playable on weak phones.
	if bolts.size() > 260:
		bolts = bolts.slice(bolts.size() - 260)

func _burst_at(b: Dictionary) -> void:
	_fx(blast_look(), b.pos, b.blast, 0.3)
	if b.look == "caustic" and zones.size() < 16:
		_cloud(b.pos, 78.0, 0.18, 2.2)

func _next_target(b: Dictionary):
	var best = null
	var d := 260.0
	for e in _near(b.pos, d):
		if e.hp > 0.0 and not e in b.hit and e.pos.distance_to(b.pos) < d:
			d = e.pos.distance_to(b.pos)
			best = e.pos
	return best

func _skills(dt: float) -> void:
	attack_age += dt
	for a in again:
		a.t -= dt
		if a.t <= 0.0 and a.link.lead:
			var target = _nearest(reach())
			if target != null:
				_use_main(target, a.k)
		elif a.t <= 0.0:
			_cast_from(a.link, a.k)
	again = again.filter(func(a): return a.t > 0.0)
	if flick_n > 0:
		flick_t -= dt
		if flick_t <= 0.0:
			flick_t = 0.13
			cur = owner("flicker")
			cast_k = flick_k
			flick_n = flick_n - 1 if _flicker(420.0, 1.9, ["attack", "phys"]) else 0
			sfx("swing1")
	if cyclone_t > 0.0:
		cur = owner("cyclone")
		cyclone_t -= dt
		cyclone_tick -= dt
		if cyclone_tick <= 0.0:
			cyclone_tick += 0.25 * (attack_time() / atk.rate if cur == lead else 1.0)
			cast_k = cyclone_k
			_area(pos, 135.0 * area(), power(atk.mult if cur == lead else 0.6, ["skill", "phys"]), -110.0 if up("drag") > 0 else 30.0)
			sfx("swing2")
	if blades_t > 0.0:
		cur = owner("blades")
		blades_t -= dt
		blades_tick -= dt
		if blades_tick <= 0.0:
			blades_tick += 0.2 * (attack_time() / atk.rate if cur == lead else 1.0)
			cast_k = blades_k
			for p in blade_spots():
				_area(p, 46.0 * area(), power(atk.mult if cur == lead else 0.75, ["skill", "phys"]), 50.0)
	if flame_t > 0.0:
		cur = owner("flame")
		flame_t -= dt
		var goal = _closest(320.0)
		flame_dir = (goal - pos).normalized() if goal != null else facing
		flame_tick -= dt
		if flame_tick <= 0.0:
			flame_tick += 0.2 * (attack_time() / atk.rate if cur == lead else 1.0)
			cast_k = flame_k
			var far := flame_reach()
			var hot := power(atk.mult if cur == lead else 0.8, ["skill", "fire"])
			for e in _near(pos, far + 20.0):
				var to: Vector2 = e.pos - pos
				if to.length() < far + e.r and absf(flame_dir.angle_to(to)) < 0.5:
					_hurt(e, hot, to.normalized() * 25.0)
			if boss and boss.pos.distance_to(pos) < far + boss.r:
				_hurt_boss(hot)
			if rng.randf() < 0.3:
				sfx("fire")
	if ward_t > 0.0:
		cur = owner("ward")
		cast_k = ward_k
		ward_t -= dt
		ward_tick -= dt
		if ward_tick <= 0.0:
			ward_tick += 0.4
			_area(pos, 125.0 * area(), power(0.5, ["skill", "cold"]), 260.0)
	if tempest_t > 0.0:
		cur = owner("tempest")
		tempest_t -= dt
		tempest_tick -= dt
		if tempest_tick <= 0.0:
			tempest_tick += 0.3
			cast_k = tempest_k
			_thunder(1 + up("wrath"), 2.2, 400.0, 75.0)
	if storm_t > 0.0:
		cur = owner("storm")
		cast_k = storm_k
		storm_t -= dt
		storm_tick -= dt
		if storm_tick <= 0.0:
			storm_tick += 0.11
			for i in 3:
				_volley(Vector2.from_angle(storm_t * 5.0 + TAU * i / 3.0), 1, 0.2, 0.7, 1.0, false, ["skill", "phys", "proj"])
	cur = null
	cast_k = 1.0
	var due := strikes.filter(func(s): return s.t <= dt)
	strikes = strikes.filter(func(s): return s.t > dt)
	for s in strikes:
		s.t -= dt
	for s in due:
		cur = s.main
		cast_k = s.k
		var dmg := power(s.mult, s.tags)
		el = s.el
		veins = s.look == "rend"
		_area(s.pos, s.r, s.flat if s.flat > 0.0 else dmg, s.push, s.freeze)
		veins = false
		_fx({"spike": "spikes", "gore": "gore"}.get(s.look, blast_look()), s.pos, s.r, 0.45)
		sfx({"fire": "boom", "cold": "ice", "light": "star" if s.life > 0.2 else "zap", "poison": "blast"}.get(el, "quake" if s.look != "gore" else "blast"))
		jolt = maxf(jolt, minf(9.0, s.mult * 1.4))
	for z in zones:
		cur = z.main
		cast_k = z.k
		z.t -= dt
		z.tick -= dt
		match z.kind:
			"brand":
				if z.who.hp <= 0.0:
					# The bearer is gone, so it jumps to the next one.
					var next = null
					var d := 260.0
					for e in _near(z.pos, d):
						if e.hp > 0.0 and e.pos.distance_to(z.pos) < d:
							d = e.pos.distance_to(z.pos)
							next = e
					if next == null:
						z.t = minf(z.t, 0.0)
						continue
					z.who = next
				z.pos = z.who.pos
				if z.tick <= 0.0:
					z.tick += 0.4
					fx.append({"kind": "zap", "pos": z.pos, "r": 0.0, "t": 0.0, "life": 0.2, "ang": 0.0})
					_area(z.pos, z.r, power(z.mult, ["skill", "light"]), 10.0)
			"mine":
				if z.life - z.t > 0.35 and (_near(z.pos, 40.0).any(func(e): return e.pos.distance_to(z.pos) < 30.0 + e.r) or (boss and boss.pos.distance_to(z.pos) < 30.0 + boss.r)):
					z.t = 0.0
					_drop(z.pos, 0.01, z.r, z.mult, 110.0, "fire")
			"cloud":
				if z.tick <= 0.0:
					z.tick += 0.4
					_area(z.pos, z.r, power(z.mult, ["skill", "poison"]), 0.0)
			"blizzard":
				if z.tick <= 0.0:
					z.tick += 0.35
					_area(z.pos, z.r, power(z.mult, ["skill", "cold"]), 0.0)
			_:
				if z.tick <= 0.0:
					z.tick += 0.3
					_area(z.pos, z.r, power(z.mult, ["skill", "phys"]), -150.0)
				if z.t <= 0.0 and up("barbs") > 0:
					_drop(z.pos, 0.01, z.r / area(), 1.5 if z.main == lead else 5.0, 150.0)
	cur = null
	cast_k = 1.0
	zones = zones.filter(func(z): return z.t > 0.0)

## How an explosion of the element of this hit looks.
func blast_look() -> String:
	return {"fire": "fire", "cold": "frost", "light": "shock", "poison": "rot"}.get(el, "burst")

## Lightning strikes enemies near the hero.
func _thunder(n: int, mult: float, dist: float, r: float) -> void:
	n += int(f("n"))
	var near := _near(pos, dist).filter(func(e): return e.hp > 0.0 and e.pos.distance_to(pos) < dist)
	for i in n:
		if foe():
			if boss.pos.distance_to(pos) < dist + boss.r:
				_drop(boss.pos + _around(0.0, 30.0), 0.06 + 0.1 * i, r, mult, 20.0, "light")
		elif not near.is_empty():
			_drop(near[rng.randi_range(0, near.size() - 1)].pos, 0.06 + 0.1 * i, r, mult, 20.0, "light")

func _pods(n: int, mult: float, at: Vector2, wide: float) -> void:
	for i in n + up("brood") + int(f("n")):
		_drop(at + _around(0.0, wide), 0.8 + 0.09 * i, 84.0, mult, 20.0, "poison")
		strikes[-1].look = "pod"

func flame_reach() -> float:
	return 235.0 * area(owner("flame")) * (1.0 + 0.25 * up("bellows"))

func blade_spots() -> Array:
	var out := []
	var n := 3 + up("more")
	if main_id == "blades":
		n += int(form.get("n", 0.0))
	for i in n:
		out.append(pos + Vector2.from_angle(time * 5.0 + TAU * i / n) * 112.0 * area(owner("blades")))
	return out

func _area(c: Vector2, r: float, dmg: float, push: float, freeze := 0.0) -> void:
	for e in _near(c, r + 20.0):
		if e.pos.distance_to(c) < r + e.r:
			_hurt(e, dmg, (e.pos - c).normalized() * push)
			e.frozen = maxf(e.frozen, freeze)
	if boss and boss.pos.distance_to(c) < r + boss.r:
		_hurt_boss(dmg)

## Bonuses that depend on the target or on luck, shared by monsters and the boss.
func _final(dmg: float, t) -> float:
	var d: float = t.pos.distance_to(pos)
	var far := clampf((d - 80.0) / 300.0, 0.0, 1.0)
	if hero_id == "sniper":
		dmg *= 1.0 + 0.6 * far
	if has("farshot"):
		dmg *= 0.8 + 0.8 * far
	if d < 160.0:
		dmg *= 1.0 + m("close")
	if by_main and sup("close"):
		dmg *= 1.45 if d < 160.0 else 0.85
	if by_main and sup("far"):
		dmg *= 1.0 + 0.5 * far
	if by_main:
		if sup("deepcold") and Elements.iced(self, t):
			dmg *= 1.35
		if sup("frenzyblood") and t.bleed_t > 0.0:
			dmg *= 1.4
		if sup("fuel") and t.burn_t > 0.0:
			dmg *= 1.35
		if sup("weakblood") and t.venom > 0.0:
			dmg *= 1.35
		if cur == lead:
			dmg *= 1.0 + form.get("far", 0.0) * far + (form.get("near", 0.0) if d < 160.0 else 0.0)
			if t is Boss or t.chief:
				dmg *= 1.0 + form.get("boss", 0.0)
			if form.has("opener") and t.hp >= t.max_hp * (0.9 if t is Boss else 0.999):
				dmg *= 1.0 + form.opener
	if has("coldblood"):
		dmg *= 1.35 if Elements.iced(self, t) else 0.9
	if t.wither_t > 0.0:
		dmg *= 1.0 + 0.02 * t.wither
	if has("frostbite") and Elements.iced(self, t):
		dmg *= 1.2
	if by_main and sup("opener") and t.hp >= t.max_hp * (0.9 if t is Boss else 0.999):
		dmg *= 1.8
	if has("hood") and t.hp < t.max_hp * 0.35:
		dmg *= 1.5
	if has("monocle"):
		dmg *= 1.0 + 0.3 * far
	if has("femur") and cur != lead and t.hp > t.max_hp * 0.5:
		dmg *= 1.4
	if has("fang") and (t.burn_t > 0.0 or t.venom > 0.0):
		dmg *= 1.2
	if t.shock_t > 0.0:
		dmg *= (1.5 if has("sparks") else 1.25) * (1.2 if t is Boss and by_main and sup("conduct") else 1.0)
	var bare := _hex("h_bare", t)
	if el == realm.weak:
		dmg *= Elements.WEAK + 0.25 * bare
	elif el == realm.strong and not has("compass") and not (by_main and sup("breach")):
		dmg *= lerpf(Elements.STRONG, 1.0, minf(1.0, bare))
	dmg *= 1.0 + 0.18 * _hex("h_frail", t)
	var stare := _hex("h_eye", t)
	if has("omens"):
		dmg *= 1.0 + 0.12 * Elements.omens(t)
	crit = not (by_main and sup("steady")) and rng.randf() < crit_chance() + (0.12 * stare if not has("ironwill") else 0.0) + (0.25 if by_main and sup("brittle") and not has("ironwill") and Elements.iced(self, t) else 0.0)
	if crit:
		dmg *= 1.6 + m("critm") + 0.4 * (stare + lit.get("v_eye", 0.0)) + (0.9 if by_main and sup("critd") else 0.0) + f("critm") + (1.0 if has("glassedge") else 0.0)
	if has("assassin"):
		dmg *= 1.6 if crit else 0.75
	return dmg

func _burn(t, dps: float) -> void:
	Elements.burn(self, t, dps)

## Effects of a direct hit on a monster or the boss.
func _on_hit(t, dmg: float) -> void:
	var clean := sup("clean")
	if not clean:
		Elements.touch(self, t, dmg)
	if crit and has("y_spark") and spark_next <= 0.0:
		for o in _near(t.pos, 200.0):
			if o != t and o.hp > 0.0 and o.pos.distance_to(t.pos) < 200.0:
				spark_next = 0.2
				fx.append({"kind": "arc", "pos": o.pos, "from": t.pos, "r": 0.0, "t": 0.0, "life": 0.25, "ang": 0.0})
				strikes.append(_strike(o.pos, 0.04, 40.0, 1.3, 10.0, "light"))
				break
	if crit and has("crowfeather"):
		for c in chains:
			c.wait = maxf(0.0, c.wait - 0.05)
	if veins and not clean:
		Elements.bleed(self, t, dmg * 0.2)
	if hero_id == "sage":
		_burn(t, dmg * 0.15)
	if has("grip") and t is Enemy:
		t.slow_t = 2.0
	if crit and has("claws") and leech >= 1.0:
		leech -= 1.0
		heal(1.0)
	if cur != lead:
		if has("brand"):
			_burn(t, dmg * 0.2)
		if has("maul") and t is Enemy and rng.randf() < 0.1:
			t.frozen = maxf(t.frozen, 1.0)
	if cur == null:
		return
	if not cur.carries.is_empty():
		t.hexed = cur.carries
		t.hexed_t = 4.0
	if sup("wither") or f("wither") > 0.0:
		t.wither = mini(12, (t.wither if t.wither_t > 0.0 else 0) + 1)
		t.wither_t = 4.0
	if (sup("hobble") or f("slow") > 0.0) and t is Enemy:
		t.slow_t = 2.0
	if sup("bulwark"):
		guard_t = 3.0
	if sup("soulleech") and soak >= 0.8 and shield < shield_cap():
		soak -= 0.8
		shield = minf(shield_cap(), shield + 0.8)
	if crit and cur.trigger == "":
		# What a trigger casts never sets off another trigger.
		_trigger("oncrit")
	if has("thirst") and cur == lead and thirst >= 0.5:
		thirst -= 0.5
		heal(0.5)
	var drink := (0.6 if sup("leech") else 0.0) + m("leech") + f("drink")
	if drink > 0.0 and leech >= drink:
		leech -= drink
		heal(drink)
	if clean:
		return
	if cur == lead and not form.is_empty():
		if form.has("burn"):
			_burn(t, dmg * form.burn / 3.0)
		if form.has("toxin"):
			Elements.poison(self, t, dmg * form.toxin)
		if form.has("bleed") and rng.randf() < form.bleed:
			Elements.bleed(self, t, dmg * 0.2)
		if form.has("shock") and rng.randf() < form.shock:
			t.shock_t = 3.0
		if form.has("freeze") and t is Enemy and rng.randf() < form.freeze:
			t.frozen = maxf(t.frozen, 1.0)
	if has("venom") and cur == lead:
		Elements.poison(self, t, dmg * 0.4)
	if sup("toxin"):
		Elements.poison(self, t, dmg * 0.35)
	if sup("openveins") or cur.id == "rend" or (m("bleed") > 0.0 and rng.randf() < m("bleed")):
		Elements.bleed(self, t, dmg * 0.2)
	if sup("ignite") or (m("ignite") > 0.0 and rng.randf() < m("ignite")):
		_burn(t, dmg * 0.167)
	if rng.randf() < (0.25 if sup("shock") else 0.0) + m("shock"):
		t.shock_t = 3.0
	if t is Enemy and rng.randf() < (0.15 if sup("frost") else 0.0) + m("frost"):
		t.frozen = maxf(t.frozen, 1.0)

## Whether another elite of the list stands close to it.
func _led(e: Enemy, by: Array) -> bool:
	for w in by:
		if w != e and w.hp > 0.0 and w.pos.distance_squared_to(e.pos) < LEAD_R * LEAD_R:
			return true
	return false

func _hurt(e: Enemy, dmg: float, push: Vector2, plain := false) -> void:
	if e.hp <= 0.0:
		return
	if has_map_mod("armored"):
		dmg *= 0.8
	if e.frozen > 0.0 and up("shatter") > 0:
		dmg *= 1.6
	if not plain:
		# A warden's shield stops most of what comes from where it points.
		if e.kind == WARDEN and e.frozen <= 0.0 and absf(angle_difference(e.look, (pos - e.pos).angle())) < 1.0:
			dmg *= 0.3
			if rng.randf() < 0.3:
				_fx("guard", e.pos + Vector2.from_angle(e.look) * 20.0, 22.0, 0.2, e.look)
				sfx("block")
		dmg = _final(dmg, e)
		if not warders.is_empty() and _led(e, warders):
			dmg *= 0.6
		_on_hit(e, dmg)
		if crit or dmg >= 60.0:
			_number(e.pos, dmg, crit)
		if crit:
			sfx("crit")
		if has("overcharge") and not chaining:
			for o in _near(e.pos, 130.0):
				if o != e and o.hp > 0.0:
					chaining = true
					_hurt(o, dmg * 0.35, Vector2.ZERO, true)
					chaining = false
					break
		if by_main and sup("cull") and e.hp - dmg < e.max_hp * (0.06 if e.chief else 0.18):
			dmg = maxf(dmg, e.hp)
		if f("exec") > 0.0 and e.prop == "" and not e.chief and e.hp - dmg < e.max_hp * f("exec"):
			dmg = maxf(dmg, e.hp)
		if has("y_reap") and e.prop == "" and e.hp - dmg < e.max_hp * (0.05 if e.chief else 0.15):
			dmg = maxf(dmg, e.hp)
		if e.prop == "" and e.hp - dmg < e.max_hp * (0.04 if e.chief else 0.12) * _hex("h_reap", e):
			dmg = maxf(dmg, e.hp)
		if by_main and not chaining and ((sup("conduct") and e.shock_t > 0.0) or (sup("arcing") and rng.randf() < 0.25) or (f("arc") > 0.0 and rng.randf() < f("arc"))):
			for o in _near(e.pos, 170.0):
				if o != e and o.hp > 0.0:
					fx.append({"kind": "arc", "pos": o.pos, "from": e.pos, "r": 0.0, "t": 0.0, "life": 0.2, "ang": 0.0})
					chaining = true
					_hurt(o, dmg * 0.6, Vector2.ZERO, true)
					chaining = false
					break
	e.hp -= dmg
	if f("pull") > 0.0 and push != Vector2.ZERO:
		push = push.normalized() * -120.0
	e.push = push * (0.08 if e.chief else (0.3 if e.kind == BRUTE else 1.0)) * (2.5 if by_main and sup("knock") else 1.0)
	e.flash = 0.1
	e.hit_t = 0.0
	if e.hp <= 0.0:
		kills += 1
		trigger_kills += 0 if cur != null and cur.trigger != "" else 1
		if trigger_kills >= 10:
			trigger_kills = 0
			_trigger("onkill")
		if e.prop == "":
			graves.append([e.pos, time])
			if graves.size() > 14:
				graves.pop_front()
			_drops_of(e)
		if has("sickle"):
			for id in cooldown:
				cooldown[id] = maxf(0.0, cooldown[id] - 0.1)
		if has("twodeaths") and kills % 12 == 0 and main_on:
			echo_t = maxf(echo_t, 0.05)
			echo_full = true
		if by_main and sup("phantom") and rng.randf() < 0.08 and minions.size() < 10:
			var with := cur
			cur = null
			_raise("skeleton", e.pos, 10.0)
			cur = with
		if has("bandolier") and kills % 20 == 0 and zones.size() < 16:
			var with := cur
			cur = null
			_cloud(_crowd(e.pos), 130.0, 0.5, 3.0)
			cur = with
		if hero_id == "alchemist" and e.venom > 0.0:
			rotten += 1
			if rotten % 5 == 0 and zones.size() < 16:
				var with := cur
				cur = null
				_cloud(e.pos, 85.0, 0.35, 2.5)
				cur = with
		_heralds(e)
		if up("blood") > 0 and kills % 4 == 0:
			heal(up("blood"))
		heal_acc += m("killheal")
		if heal_acc >= 1.0:
			heal(floorf(heal_acc))
			heal_acc -= floorf(heal_acc)
		Elements.falls(self, e)
		if by_main and ((sup("finish") and rng.randf() < 0.25) or (f("burst") > 0.0 and rng.randf() < f("burst"))):
			strikes.append(_strike(e.pos, 0.1, 95.0, 1.8, 60.0, "fire"))
		if has("overkill") and not chaining and e.hp < -1.0:
			for o in _near(e.pos, 130.0):
				if o != e and o.hp > 0.0:
					chaining = true
					_hurt(o, -e.hp, Vector2.ZERO, true)
					chaining = false
					break
		if hero_id == "reaver" and low():
			heal(max_hp * 0.01)
		if hero_id == "binder" and kills % 6 == 0 and minions.size() < 10:
			var with := cur
			cur = null
			_raise("skeleton", e.pos, 12.0)
			cur = with
		if has("ratking") and kills % 40 == 0:
			for i in 4:
				_raise("skeleton", pos + Vector2.from_angle(TAU * i / 4.0) * 50.0, 10.0)
		if has("noose") and kills % 25 == 0:
			_snare(_crowd(e.pos), 170.0, 0.4, 1.6)
		if e.kind == DROWNED and pools.size() < 40:
			_pool_at(e.pos, 40.0, 2.4)
		elif e.kind == SPLITTER:
			for i in 3:
				later.append([RUNNER, e.pos + Vector2.from_angle(TAU * i / 3.0) * 26.0])
		if e.prop == "" and has_map_mod("blighted"):
			blighted_n += 1
			if blighted_n % 4 == 0 and pools.size() < 40:
				_pool_at(e.pos, 42.0, 2.0)
		if e.prop == "" and has_map_mod("volatile_dead"):
			volatile_n += 1
			if volatile_n % 8 == 0 and telegraphs.size() < 12:
				telegraphs.append({"pos": e.pos, "follow": false, "r": 78.0, "wait": 0.0, "t": 0.95, "life": 0.95, "dmg": 16.0})
		if e.chief:
			_chief_falls(e)
		if has("y_rise") and (e.elite != "" or e.chief) and minions.size() < 10:
			var with := cur
			cur = null
			_raise("golem", e.pos, 15.0)
			cur = with
		if e.elite != "":
			champions += 1
			heal(full() * (1.0 if has("molar") else 0.08))
			if has("names"):
				_take_powers(e)
			if e.bears("volatile"):
				telegraphs.append({"pos": e.pos, "follow": false, "r": 125.0, "wait": 0.0, "t": 0.9, "life": 0.9, "dmg": 18.0})
		if has("witchlamp") and rng.randf() < 0.2 and lit.keys().any(func(id): return _hex(id, e) > 0.0):
			strikes.append(_strike(e.pos, 0.12, 100.0, 2.0, 60.0, "poison"))
		if (has("lantern") and rng.randf() < 0.2) or (lent.has("volatile") and rng.randf() < 0.3):
			strikes.append(_strike(e.pos, 0.12, 95.0, 2.0, 80.0, "fire"))
		orbs.append({"pos": e.pos, "xp": (0 if e.voice > 0.0 or e.ends > 0.0 else (90 if e.big else 45) if e.chief else KINDS[e.kind].xp * (8 if e.elite != "" else 1)) + (1 if rng.randf() < m("xp") * KINDS[e.kind].xp else 0), "pull": false})
		streak += 1
		streak_t = 3.0
		if has("grave") and rng.randf() < 0.12 and minions.size() < 10:
			_raise("skeleton", e.pos, 10.0)
		_die(e)
	elif not plain:
		sfx("hit2")

## Heralds burn like auras and wake when a marked enemy dies.
func _heralds(e: Enemy) -> void:
	if strikes.size() > 60:
		return
	if lit.has("w_ash") and e.burn_t > 0.0 and rng.randf() < 0.4 * lit.w_ash:
		strikes.append(_strike(e.pos, 0.1, 100.0, 1.9, 60.0, "fire"))
	if lit.has("w_ice") and Elements.iced(self, e) and rng.randf() < 0.4 * lit.w_ice:
		strikes.append(_strike(e.pos, 0.1, 100.0, 1.7, 40.0, "cold"))
		strikes[-1].freeze = 0.5
	if lit.has("w_storm") and e.shock_t > 0.0 and rng.randf() < 0.6 * lit.w_storm:
		var left := 2
		for o in _near(e.pos, 260.0):
			if left > 0 and o != e and o.hp > 0.0 and o.pos.distance_to(e.pos) < 260.0:
				left -= 1
				_fx("zap", o.pos, 0.0, 0.25)
				strikes.append(_strike(o.pos, 0.06, 60.0, 1.8, 20.0, "light"))

## What a slain enemy leaves on the ground.
func _drops_of(e: Enemy) -> void:
	if e.voice > 0.0 or e.ends > 0.0:
		return
	var mod_more: float = 1.0 + Data.map_find(map_mods, atlas_mods) * 0.5
	var more: float = (1.0 + m("find")) * (1.6 if by_main and sup("robber") else 1.0) * mod_more
	var shift_more: float = am("shift") + Data.map_find(map_mods, atlas_mods) * 0.25
	if e.chief:
		_leave(e.pos, (1.0 if e.big else 0.5) + shift_more)
	elif luck.randf() < (1.0 if e.elite != "" and has("sack") else ((0.4 if e.also != "" else 0.25) * (1.0 + am("elite_find")) if e.elite != "" else 0.0025) * more):
		_leave(e.pos, (0.3 if e.elite != "" else 0.0) + shift_more)

func _leave(at: Vector2, shift: float, kind := -1) -> void:
	if spoils.size() < 30:
		spoils.append({"pos": land.push(at + Vector2.from_angle(luck.randf() * TAU) * 24.0, 14.0), "item": Loot.roll(luck, level_map, shift, kind), "t": 0.0, "pull": false})

## Items lie where they fell until the hero comes near, then they fly to him.
func _spoils(dt: float) -> void:
	for s in spoils:
		s.t += dt
		var d: float = s.pos.distance_to(pos)
		if s.t > 0.5 and d < 130.0 * (1.0 + m("pickup")):
			s.pull = true
		if s.pull:
			s.pos = s.pos.move_toward(pos, 460.0 * dt)
			if d < 22.0:
				haul.append(s.item)
				s.t = -1.0
				tell("%s: %s" % [Loot.KINDS[s.item.kind].name, Loot.name_of(s.item)])
				sfx("loot")
	spoils = spoils.filter(func(s): return s.t >= 0.0)

func _die(e: Enemy) -> void:
	if e.prop != "":
		_fx("burst", e.pos, 80.0, 0.45)
		sfx("quake")
		return
	fx.append({"kind": "die", "pos": e.pos, "r": e.r, "t": 0.0, "life": 0.75, "ang": (pos - e.pos).angle(), "who": e.kind, "push": e.push})
	sfx("bone%d" % rng.randi_range(1, 3))

func _number(at: Vector2, dmg: float, big: bool) -> void:
	fx.append({"kind": "num", "pos": at + Vector2(rng.randf_range(-10, 10), -40), "r": 0.0, "t": 0.0, "life": 0.6, "ang": 0.0, "text": str(roundi(dmg)), "big": big, "el": el})

func _hurt_boss(dmg: float, plain := false) -> void:
	if not trial.is_empty():
		return
	# His rage after 75 seconds also leaves him open, so even a weak build ends the duel.
	dmg *= (0.8 if has_map_mod("armored") else 1.0) * (1.0 + m("bossdmg") + am("bossdmg")) * (0.55 if choir() > 0 else 1.0) * ((1.4 + am("stun_dmg")) if boss.mode == "stun" else 1.0) * (1.0 + 0.05 * maxf(0.0, boss.age - 75.0))
	if not plain:
		dmg = _final(dmg, boss)
		_on_hit(boss, dmg)
		sfx("crit" if crit else "hit1")
		if dmg > 12.0:
			_number(boss.pos + Vector2(rng.randf_range(-30, 30), -60), dmg, crit)
		if by_main and sup("cull") and boss.hp < boss.max_hp * 0.06:
			dmg = boss.hp
		if has("y_reap") and boss.hp - dmg < boss.max_hp * 0.04:
			dmg = maxf(dmg, boss.hp)
	var gate := next_gate()
	if boss.hp - dmg <= boss.max_hp * gate:
		# No blow can skip a trial.
		dmg = maxf(0.0, boss.hp - boss.max_hp * gate)
		if gate > 0.0:
			trial = Trials.make(boss.info.trials[boss.tried % boss.info.trials.size()])
			boss.tried += 1
	boss.hp -= dmg
	boss.flash = 0.08
	if boss.hp <= 0.0 and state == "run":
		_boss_falls()

func hurt_player(dmg: float) -> void:
	if invuln > 0.0:
		return
	var slip: float = m("dodge") + (0.3 if has("evade") else 0.0) + 0.1 * lit.get("v_mist", 0.0)
	if slip > 0.0 and rng.randf() < slip:
		invuln = 0.3
		if has("antlers"):
			strikes.append(_strike(pos, 0.01, 160.0, 3.0, 120.0))
		fx.append({"kind": "num", "pos": pos + Vector2(0, -50), "r": 0.0, "t": 0.0, "life": 0.6, "ang": 0.0, "text": "Dodged", "big": false})
		return
	if hero_id == "binder" and bone_next <= 0.0:
		var guard = null
		for g in minions:
			if g.kind == "skeleton" and (guard == null or g.t < guard.t):
				guard = g
		if guard != null:
			# The one with the least time left falls in his place.
			bone_next = 3.0
			invuln = 0.4
			guard.t = 0.0
			_fx("block", guard.pos, 36.0, 0.35)
			sfx("block")
			return
	if has("stone") and stone_next <= 0.0:
		stone_next = 8.0
		invuln = 0.5
		_fx("block", pos, 36.0, 0.35)
		sfx("block")
		return
	sfx("hurt")
	jolt = maxf(jolt, 7.0)
	safe_t = 0.0
	scars += 1
	if has("runaway"):
		fear_t = 2.0
	if has("rime") and rime_next <= 0.0:
		rime_next = 3.0
		_drop(pos, 0.01, 165.0, 0.8, 60.0, "cold", 1.5)
	if has("thorns"):
		strikes.append(_strike(pos, 0.01, 150.0, 3.0, 160.0))
	var left := (dmg * dmg_scale() * (1.25 if has_map_mod("cruel") else 1.0) * (1.0 + am("boss_hurt") if boss != null else 1.0) * (1.0 - 0.02 * mini(10, minions.size()) if has("kin") else 1.0) * (0.6 if rage_t > 0.0 else 1.0)
		* (0.4 if ward_t > 0.0 else 1.0) * (0.8 if hero_id == "oath" else 1.0) * (1.0 - clampf(m("armor"), 0.0, 0.6)) * (0.7 if has("ironwill") else 1.0) * (1.2 if has("glassedge") else 1.0)
		* (1.0 - minf(0.6, 0.22 * lit.get("v_stone", 0.0))) * (1.0 - (iron_k if iron_t > 0.0 else 0.0))
		* (0.85 if guard_t > 0.0 else 1.0) * (1.0 - minf(0.4, 0.14 * lit.get("h_weak", 0.0)) if weak_near and lit.has("h_weak") else 1.0)
		* (0.7 if has("ballast") and still_t > 0.1 else 1.0)
		* ((0.75 if low() else 1.15) if has("bargain") else 1.0) * (0.9 if has("lastblood") and low() else 1.0))
	var stopped := minf(shell, left)
	shell -= stopped
	left -= stopped
	var kept := minf(shield, left)
	shield -= kept
	left -= kept
	if kept + stopped > 0.0:
		_fx("block", pos, 40.0, 0.3)
	if kept > 0.0:
		if has("mirror"):
			strikes.append(_strike(pos, 0.01, 170.0, 2.6, 100.0))
		if shield <= 0.0:
			_trigger("onbreak")
			if hero_id == "anchorite":
				strikes.append(_strike(pos, 0.02, 230.0, 5.0, 220.0, "cold"))
	hp = maxf(0.0, hp - left)
	_trigger("onhurt")
	if hero_id == "oath":
		strikes.append(_strike(pos, 0.01, 140.0, 2.5, 220.0))
	invuln = 0.4
	if hp <= 0.0 and has("breath") and not breath_used:
		breath_used = true
		hp = minf(cap(), max_hp * 0.4)
		shield = shield_cap() * 0.4
		invuln = 1.5
		strikes.append(_strike(pos, 0.01, 280.0, 6.0, 300.0))
	_fx("hurt", pos, 40.0, 0.25)

func _spawn(dt: float) -> void:
	spawn_acc += dt * (1.0 + minf(time, 300.0) / 36.0) * (1.35 if has_map_mod("swarming") else 1.0) * (1.0 + am("spawn"))
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		if enemies.size() >= MAX_ENEMIES:
			continue
		var kind := _kind()
		var at := land.outside(rng)
		if at == Vector2.INF or at.distance_to(land.goal) < BOSS_ARENA + 60.0:
			continue
		var e := _enemy(kind, at)
		if time > 50.0 and rng.randf() < (0.024 if tier > 0 else 0.012) * (1.0 + am("elite")) and kind != BOMBER:
			_make_elite(e)

func _kind() -> int:
	var roll := rng.randf()
	for row in HORDE[map_id]:
		if time > row[1] and roll < row[2]:
			return row[0]
	return HUSK

## Groups that wait on the map until the hero comes near. Every third one has an elite leader.
func _packs() -> void:
	if beat % 10 != 0:
		return
	for p in land.packs:
		if p.distance_to(pos) > 780.0:
			continue
		land.packs.erase(p)
		var n := 6 + int(minf(time, 240.0) / 24.0)
		for i in n:
			if enemies.size() < MAX_ENEMIES:
				_enemy(_kind(), p + Vector2.from_angle(TAU * i / n) * rng.randf_range(20.0, 110.0))
		if land.packs.size() % 3 == 0 and enemies.size() < MAX_ENEMIES:
			_make_elite(_enemy(_kind(), p))
		return

func _make_elite(e: Enemy) -> void:
	if e.kind == BOMBER:
		return
	_empower(e, mini(3, (2 if tier >= 2 else 1) + (1 if has_map_mod("empowered") else 0)))
	e.hp *= 12.0 if e.bears("stout") else 6.0
	e.max_hp = e.hp

func _empower(e: Enemy, n: int) -> void:
	var left: Array = Data.ELITES.keys()
	e.elite = left.pop_at(rng.randi() % left.size())
	if n > 1:
		e.also = left.pop_at(rng.randi() % left.size())
	if n > 2:
		e.third = left.pop_at(rng.randi() % left.size())

## What elites do besides their usual attacks, every few seconds while the hero is near.
func _elite_acts(e: Enemy, dt: float, d: float) -> void:
	if e.bears("mending"):
		e.hp = minf(e.max_hp, e.hp + e.max_hp * (0.004 if e.chief else 0.03) * dt)
	e.act -= dt
	if e.act > 0.0 or d > 520.0:
		return
	e.act = 3.4
	if e.bears("icy"):
		telegraphs.append({"pos": e.pos, "follow": false, "r": 125.0, "wait": 0.0, "t": 1.0, "life": 1.0, "dmg": 12.0})
	if e.bears("stormlit"):
		telegraphs.append({"pos": pos, "follow": false, "r": 60.0, "wait": 0.0, "t": 1.0, "life": 1.0, "dmg": 12.0})
	if e.bears("fiery"):
		for i in 6:
			_shoot(e.pos, Vector2.from_angle(TAU * i / 6.0 + e.age) * 170.0, 8.0)
		sfx("fire")
	if e.bears("foul") and pools.size() < 40:
		_pool_at(e.pos, 46.0, 3.2)
	if e.bears("calling"):
		_fx("call", e.pos, 60.0, 0.6)
		for i in 2:
			if enemies.size() + later.size() < MAX_ENEMIES:
				later.append([HUSK, e.pos + Vector2.from_angle(PI * i + e.age) * 45.0])

## Chests give an upgrade, shrines a blessing, a well heals. Chests are watched.
func _prizes() -> void:
	for p in prizes:
		if p.used or p.pos.distance_to(pos) > 52.0:
			continue
		p.used = true
		_fx("cast", p.pos, 90.0, 0.5)
		match p.kind:
			"chest":
				gifts += 2 if has("keys") else 1
				tell("A chest. Take two" if has("keys") else "A chest. Take one")
				sfx("loot")
			"might":
				might_t = (60.0 if has("veil") else 30.0) * (1.0 + am("shrine"))
				tell("Shrine of Might, 40% more damage")
				sfx("rage")
			"haste":
				haste_t = (60.0 if has("veil") else 30.0) * (1.0 + am("shrine"))
				tell("Shrine of Haste, 35% faster")
				sfx("ward")
			"well":
				heal(full() * 0.6)
				tell("The well heals you")
				sfx("level")

func _enemy(kind: int, at: Vector2) -> Enemy:
	var e := Enemy.new()
	born += 1
	e.no = born
	e.kind = kind
	e.pos = land.push(at, 16.0)
	e.look = (pos - at).angle()
	e.hp = KINDS[kind].hp * hp_scale()
	e.max_hp = e.hp
	e.r = KINDS[kind].r
	e.shoot = rng.randf_range(1.0, 2.6)
	enemies.append(e)
	return e

## Two minibosses hold the seals of the boss: the first on the way there, an elite boss further on. From Witching Hour on
## they bring a second one. A seal breaks when everyone who holds it is slain.
func _chiefs() -> void:
	var rows: Array = Data.CHIEFS[map_id]
	for g in guards:
		if g[2]:
			continue
		if g[0].distance_to(pos) > 560.0:
			# Whoever takes the other road is not spared: the guard comes after the hero.
			if beat % 10 != 0 or land.progress(pos) < land.progress(g[0]) + 0.05:
				continue
			var there := land.outside(rng)
			if there == Vector2.INF:
				continue
			g[0] = there
		g[2] = true
		var second: bool = g[1]
		for i in (2 if tier >= 2 else 1):
			_chief_comes(rows[(int(second) + i) % 2], second, g[0] + Vector2(60.0 * i, 0.0))
		tell(rows[int(second)][1] + " holds a seal")
		sfx("bell")
	if beat % 10 != 0:
		return
	var left := guards.filter(func(g): return not g[2]).size()
	for big in [false, true]:
		left += int(enemies.any(func(e): return not e.chief.is_empty() and e.big == big and e.hp > 0.0))
	if left < seals:
		seals = left
		tell("The way to the boss is open" if seals == 0 else "A seal breaks. One is left")
		sfx("bell")

func _chief_comes(row: Array, big: bool, at: Vector2) -> void:
	var e := _enemy(row[0], at)
	e.chief = row
	e.big = big
	e.r = 34.0 if big else 30.0
	e.hp = (3800.0 if big else 1200.0) * _grow(1.3, 1.2) * (1.4 if has_map_mod("wealthy") else 1.0) * (1.0 + am("chief_hp"))
	if big or tier > 0:
		_empower(e, mini(3, 1 + (1 if has_map_mod("empowered") else 0)))
	if e.bears("stout"):
		e.hp *= 1.35
	e.max_hp = e.hp
	_fx("call", e.pos, 110.0, 0.8)

func _chief_falls(e: Enemy) -> void:
	trophies.append("elite" if e.big else "mini")
	if e.elite == "":
		champions += 1
	if has_map_mod("wealthy"):
		_leave(e.pos, 0.3 + am("shift"))
	heal(full() * (1.0 if has("molar") else 0.25))
	tell(e.chief[1] + " is slain")
	jolt = maxf(jolt, 8.0)
	_fx("wave", e.pos, 260.0, 0.6)

func chief() -> Enemy:
	for e in enemies:
		if e.chief and e.hp > 0.0:
			return e
	return null

## A miniboss walks at the hero and uses his moves in turn. Rushes work like those of a zealot.
func _chief_moves(e: Enemy, dt: float, to: Vector2, d: float) -> Vector2:
	var dir := to / maxf(d, 0.01)
	if e.wind > 0.0:
		e.wind -= dt
		if e.wind <= 0.0:
			e.rush = 0.6
		return Vector2.ZERO
	if e.rush > 0.0:
		e.rush -= dt
		return e.aim * 540.0 / KINDS[e.kind].speed
	e.next -= dt
	if e.next > 0.0 or d > 560.0:
		return dir * (1.0 if d < 300.0 else 1.7)
	var moves: Array = e.chief[2]
	var what: String = moves[e.step % moves.size()]
	e.step += 1
	e.next = 2.6 if e.big else 3.2
	match what:
		"slam":
			for i in (3 if e.big else 2):
				telegraphs.append({"pos": pos, "follow": true, "r": 92.0, "wait": 0.45 * i, "t": 0.85, "life": 0.85, "dmg": 18.0})
		"scatter":
			for i in (9 if e.big else 6):
				telegraphs.append({"pos": pos + _around(0.0, 230.0), "follow": false, "r": 62.0, "wait": 0.09 * i, "t": 0.95, "life": 0.95, "dmg": 15.0})
			sfx("cast")
		"ring":
			var n := 16 if e.big else 12
			for i in n:
				_shoot(e.pos, Vector2.from_angle(TAU * i / n + e.age) * 165.0, 10.0)
		"seek":
			for i in (4 if e.big else 3):
				_seeker(e.pos, i * TAU / 4.0)
		"pool":
			for i in 5:
				telegraphs.append({"pos": pos + _around(0.0, 190.0), "follow": false, "r": 70.0, "wait": 0.12 * i, "t": 0.9, "life": 0.9, "dmg": 12.0, "pool": 4.0})
		"call":
			_fx("call", e.pos, 90.0, 0.7)
			sfx("raise")
			for i in 6:
				later.append([HUSK, e.pos + Vector2.from_angle(TAU * i / 6.0) * 70.0])
		"rush":
			e.wind = 0.65
			e.aim = dir
	return Vector2.ZERO

func choir() -> int:
	return enemies.filter(func(e): return e.voice > 0.0 and e.hp > 0.0).size() if boss else 0

func _build_grid() -> void:
	grid.clear()
	for e in enemies:
		var c := Vector2i((e.pos / CELL).floor())
		if grid.has(c):
			grid[c].append(e)
		else:
			grid[c] = [e]

func _near(c: Vector2, r: float) -> Array:
	var out := []
	var a := Vector2i(((c - Vector2(r, r)) / CELL).floor())
	var b := Vector2i(((c + Vector2(r, r)) / CELL).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var cell = grid.get(Vector2i(x, y))
			if cell != null:
				out.append_array(cell)
	return out

func _enemies(dt: float) -> void:
	burn_tick += dt
	var burning := burn_tick >= 0.5
	if burning:
		burn_tick -= 0.5
		if foe():
			var worn := Elements.rot(self, boss)
			if worn > 0.0:
				_hurt_boss(worn, true)
	var called := []
	warders.clear()
	drivers.clear()
	for e in enemies:
		if e.elite != "" and e.hp > 0.0:
			if e.bears("warding"):
				warders.append(e)
			if e.bears("driving"):
				drivers.append(e)
	var lures := minions.filter(func(g): return g.kind in ["golem", "decoy"])
	for e in enemies:
		if e.hp <= 0.0:
			continue
		if burning and (e.burn_t > 0.0 or e.bleed_t > 0.0 or e.venom > 0.0):
			_hurt(e, Elements.rot(self, e), Vector2.ZERO, true)
			if e.hp <= 0.0:
				continue
		e.flash -= dt
		e.age += dt
		e.hit_t += dt
		e.shock_t -= dt
		e.chill_t -= dt
		e.hexed_t -= dt
		e.wither_t -= dt
		e.marks_t -= dt
		if e.voice > 0.0:
			e.voice -= dt
			if e.voice <= 0.0:
				e.hp = 0.0
				_die(e)
				continue
		if e.ends > 0.0:
			e.ends -= dt
			if e.ends <= 0.0:
				e.hp = 0.0
				_die(e)
				continue
		if e.prop != "":
			continue
		e.slow_t -= dt
		if e.frozen > 0.0:
			# Minibosses shake off ice quickly.
			e.frozen -= dt * (4.0 if e.chief else 1.0)
			continue
		var k: Dictionary = KINDS[e.kind]
		var to: Vector2 = pos - e.pos
		if to.length() > (1500.0 if e.chief.is_empty() else 1100.0):
			# Left far behind: it comes back from somewhere near. A miniboss too, or his seal could never break.
			var there := land.outside(rng)
			if there != Vector2.INF:
				e.pos = there
			continue
		var d := to.length()
		var dir := to / maxf(d, 0.01)
		if e.elite != "":
			_elite_acts(e, dt, d)
		var lured := false
		for g in lures:
			if g.pos.distance_squared_to(e.pos) < 52900.0:
				lured = true
				dir = (g.pos - e.pos).normalized()
				if g.pos.distance_squared_to(e.pos) < 1900.0:
					dir = Vector2.ZERO
		if e.chief:
			dir = _chief_moves(e, dt, to, d)
		elif e.kind == SIREN:
			e.shoot -= dt
			if e.shoot <= 0.0 and d < 520.0:
				e.shoot = 4.2
				_seeker(e.pos, (to).angle())
			dir = _shy(dir, d, 280.0, 360.0)
		elif e.kind == STALKER:
			# Aims for a moment, then shoots three bolts along that line.
			e.shoot -= dt
			if e.wind > 0.0:
				e.wind -= dt
				dir = Vector2.ZERO
				if e.wind <= 0.0:
					for side in [-0.16, 0.0, 0.16]:
						_shoot(e.pos, e.aim.rotated(side) * 330.0, k.dmg)
					sfx("bow")
			elif e.shoot <= 0.0 and d < 420.0:
				e.shoot = 3.6
				e.wind = 0.7
				e.aim = to / maxf(d, 0.01)
			else:
				dir = _shy(dir, d, 250.0, 340.0)
		elif e.kind == SPITTER:
			e.shoot -= dt
			if e.shoot <= 0.0 and d < 460.0:
				e.shoot = 2.8
				_shoot(e.pos, dir * 190.0, k.dmg)
			if d < 300.0:
				dir = -dir * 0.6
			elif d < 360.0:
				dir = Vector2.ZERO
		elif e.kind == BOMBER:
			if e.lit:
				dir = Vector2.ZERO
				e.shoot -= dt
				if e.shoot <= 0.0:
					e.hp = 0.0
					_fx("fire", e.pos, BOMB_R, 0.4)
					sfx("boom")
					jolt = maxf(jolt, 5.0)
					if d < BOMB_R + 10.0:
						hurt_player(k.dmg)
					continue
			elif d < 75.0:
				e.lit = true
				e.shoot = 0.75
		elif e.kind == WARDEN:
			e.look = rotate_toward(e.look, to.angle(), 1.2 * dt)
		elif e.kind == ACOLYTE:
			e.shoot -= dt
			if e.shoot <= 0.0:
				e.shoot = 0.6
				var hurt := _near(e.pos, HEAL_R).filter(func(o): return o != e and o.hp > 0.0 and o.hp < o.max_hp * 0.95 and o.pos.distance_to(e.pos) < HEAL_R)
				if not hurt.is_empty():
					e.shoot = 3.0
					_fx("heal", e.pos, HEAL_R, 0.6)
					for o in hurt:
						o.hp = minf(o.max_hp, o.hp + o.max_hp * (0.3 if o.chief.is_empty() else 0.02))
			dir = _shy(dir, d, 240.0, 310.0)
		elif e.kind == CALLER:
			e.shoot -= dt
			if e.shoot <= 0.0 and d < 620.0:
				e.shoot = 6.0
				_fx("call", e.pos, 70.0, 0.7)
				sfx("raise")
				for i in 3:
					if enemies.size() + called.size() < MAX_ENEMIES:
						called.append(e.pos + Vector2.from_angle(TAU * i / 3.0 + e.age) * 55.0)
			dir = _shy(dir, d, 300.0, 380.0)
		elif e.kind == ZEALOT:
			e.shoot -= dt
			if e.wind > 0.0:
				e.wind -= dt
				dir = Vector2.ZERO
				if e.wind <= 0.0:
					e.rush = 0.5
			elif e.rush > 0.0:
				e.rush -= dt
				dir = e.aim * 7.0
			elif d < 230.0 and e.shoot <= 0.0:
				e.shoot = 4.0
				e.wind = 0.6
				e.aim = to / maxf(d, 0.01)
		if e.mourns:
			to = boss.pos - e.pos
			dir = to.normalized() * 0.85
			if to.length() < boss.r + 24.0:
				e.hp = 0.0
				boss.hp = minf(boss.max_hp, boss.hp + boss.max_hp * 0.025)
				if not trial.is_empty():
					trial.fails += 1
				_fx("heal", boss.pos, 90.0, 0.5)
				sfx("raise")
				continue
		if boss == null and e.rush <= 0.0 and not lured and dir.dot(to) > 0.0:
			# Whoever wants to come closer takes the way around the walls.
			if e.path == Vector2.ZERO or (beat + e.no) % 5 == 0:
				e.path = land.way(e.pos, pos)
			dir = e.path * dir.length()
		if e.bears("swift"):
			dir *= 1.25 if e.chief else 1.6
		if not drivers.is_empty() and e.rush <= 0.0 and _led(e, drivers):
			dir *= 1.3
		var v: Vector2 = dir * k.speed * (0.65 if d < 200.0 and has("chill") else 1.0) * (1.0 - minf(0.6, 0.3 * _hex("h_lead", e))) * (0.55 if e.slow_t > 0.0 else (0.72 if e.chill_t > 0.0 else 1.0)) * (0.7 if d < 170.0 and has("shackles") else 1.0) * (1.12 if tier >= 3 else 1.0) * (1.2 if has_map_mod("hasted") else 1.0)
		var cell = grid.get(Vector2i((e.pos / CELL).floor()))
		if cell != null:
			for i in mini(cell.size(), 6):
				var o: Enemy = cell[i]
				if o != e:
					var away: Vector2 = e.pos - o.pos
					var l := away.length()
					if l < e.r * 2.0:
						v += (away / l if l > 0.1 else Vector2.from_angle(rng.randf() * TAU)) * 60.0
		e.pos = land.push(e.pos + (v + e.push) * dt, minf(e.r, 24.0))
		e.push = e.push.move_toward(Vector2.ZERO, 600.0 * dt)
		if d < e.r + 16.0 and not e.mourns and (e.kind != BOMBER or e.chief):
			hurt_player((k.dmg if not e.chief else (20.0 if e.rush > 0.0 else 14.0)) * (1.5 if e.bears("savage") else 1.0) * (0.5 if e.burn_t > 0.0 and has("apron") else 1.0))
	enemies = enemies.filter(func(e): return e.hp > 0.0)
	for at in called:
		_enemy(HUSK, at)
	for row in later:
		if enemies.size() < MAX_ENEMIES + 20:
			_enemy(row[0], row[1])
	later.clear()

## Keeps a caster between two distances from the hero.
func _shy(dir: Vector2, d: float, near: float, far: float) -> Vector2:
	return -dir * 0.8 if d < near else (Vector2.ZERO if d < far else dir)

func _shoot(from: Vector2, v: Vector2, dmg: float) -> void:
	shots.append({"pos": from, "v": v, "dmg": dmg, "t": 5.0, "seek": false})

## A slow orb that turns toward the hero.
func _seeker(from: Vector2, ang: float) -> void:
	shots.append({"pos": from, "v": Vector2.from_angle(ang) * 150.0, "dmg": 11.0, "t": 5.5, "seek": true})

func _shots(dt: float) -> void:
	for s in shots:
		if s.seek:
			s.v = s.v.rotated(clampf(s.v.angle_to(pos - s.pos), -1.5 * dt, 1.5 * dt))
		s.pos += s.v * dt
		s.t -= dt
		if boss == null and land.stops(s.pos):
			s.t = 0.0
		if s.pos.distance_to(pos) < 22.0 and invuln <= 0.0:
			hurt_player(s.dmg)
			s.t = 0.0
		if boss and s.pos.distance_to(boss_center) > BOSS_ARENA:
			s.t = 0.0
	shots = shots.filter(func(s): return s.t > 0.0)

func _orbs(dt: float) -> void:
	var pick := 85.0 * (1.0 + 0.5 * up("magnet") + m("pickup"))
	for o in orbs:
		var d: float = o.pos.distance_to(pos)
		if d < pick:
			o.pull = true
		if o.pull:
			o.pos = o.pos.move_toward(pos, 520.0 * dt)
			if d < 20.0:
				xp += o.xp
				if has("moth"):
					heal(0.3)
				sfx("pickup")
				o.xp = 0
	orbs = orbs.filter(func(o): return o.xp > 0)
	# Merge the oldest orb into the newest so the list stays short on weak phones.
	while orbs.size() > 260:
		var old = orbs.pop_front()
		orbs[-1].xp += old.xp

func _level_up() -> void:
	xp -= xp_need()
	level += 1
	if has("embalm"):
		heal(full() * 0.2)
	_offer()

## Upgrades this build can still take.
func _pool() -> Array:
	var pool: Array = Data.SHARED_UPS.duplicate()
	for piece in links.map(func(l): return l.id) + passives:
		for id in Data.BUILD_UPS.get(piece, []):
			if not id in pool:
				pool.append(id)
	pool.erase("vital" if has("hollow") else "")
	if max_shield > 0.0:
		pool.append("vessel")
	return pool.filter(func(id): return up(id) < Data.UPGRADES[id].max)

func _offer() -> void:
	var pool := _pool()
	choices.clear()
	while choices.size() < (4 if has("fortune") else 3) and not pool.is_empty():
		choices.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	if not choices.is_empty():
		state = "levelup"
		sfx("level")

func _take(id: String) -> void:
	ups[id] = up(id) + 1
	if id == "vital":
		max_hp += 25.0
		heal(40.0)
	elif id == "vessel":
		max_shield += 20.0
		shield = minf(shield_cap(), shield + 20.0)

func pick(i: int) -> void:
	if state != "levelup" or i < 0 or i >= choices.size():
		return
	_take(choices[i])
	invuln = maxf(invuln, 0.6)
	state = "run"

func _start_boss() -> void:
	for e in enemies:
		_die(e)
	enemies.clear()
	grid.clear()
	shots.clear()
	pools.clear()
	later.clear()
	graves.clear()
	zones = zones.filter(func(z): return z.kind != "brand")
	for o in orbs:
		o.pull = true
	sounds.clear()
	sfx("bell")
	jolt = 8.0
	boss = Boss.new()
	boss.id = queue.pop_front()
	boss.info = Data.BOSSES[boss.id]
	realm = boss.info
	boss.r = boss.info.r
	# At the far side, so the hero sees who waits there.
	boss.pos = boss_center + (boss_center - pos).normalized() * 230.0
	# In the pit four of them come in a row, so each has less life.
	boss.max_hp = 9500.0 * boss.info.hp * {1: 1.0, 4: 0.7, 6: 0.65}.get(Data.MAPS[map_id].bosses.size(), 0.85) * _grow(1.26, 1.2)
	boss.hp = boss.max_hp
	heal(full() * 0.3)
	_fx("wave", boss.pos, 300.0, 0.8)

func _boss_falls() -> void:
	fallen += 1
	trial = {}
	champions += 1
	trophies.append("boss")
	# A boss always leaves something good, and one who stands alone something more.
	var bshift: float = 1.0 + am("shift") + am("boss_shift") + Data.map_find(map_mods, atlas_mods) * 0.25
	_leave(boss.pos, bshift, maxi(2, Loot.pick_kind(luck, level_map, bshift)))
	if Data.MAPS[map_id].bosses.size() == 1:
		_leave(boss.pos, bshift)
	if queue.is_empty():
		state = "won"
		# Nothing is left behind after a won run.
		haul.append_array(spoils.map(func(s): return s.item))
		spoils.clear()
		return
	tell(boss.info.name + " is dead")
	for i in 5:
		_fx("fire", boss.pos + _around(0.0, 60.0), 120.0, 0.45)
	sfx("boom")
	for e in enemies:
		_die(e)
	enemies.clear()
	grid.clear()
	telegraphs.clear()
	waves.clear()
	walls.clear()
	shots.clear()
	pools.clear()
	heal(full() * 0.15)
	boss = null
	wait = 3.0

## Part of the boss bar at which his next trial begins, 0 if none is left.
func next_gate() -> float:
	var gates := Trials.gates(tier, Data.MAPS[map_id].bosses.size(), map_id == "throne", 1 if has_map_mod("trial_plus") else 0)
	return gates[boss.tried] if boss.tried < gates.size() else 0.0

## Part of the boss bar at which he becomes enraged.
func rage_at() -> float:
	return 0.6 if tier >= 2 else 0.4

func enraged() -> bool:
	return boss != null and (boss.hp < boss.max_hp * rage_at() or boss.age > 100.0)

func _boss(dt: float) -> void:
	if boss == null or state != "run":
		return
	boss.flash -= dt
	boss.shock_t -= dt
	boss.chill_t -= dt
	boss.wither_t -= dt
	boss.hexed_t -= dt
	boss.marks_t -= dt
	boss.age += dt
	boss.since += dt
	if not trial.is_empty():
		# His patience does not run out while he cannot be hurt.
		boss.age -= dt
		Trials.step(self, dt)
		return
	if boss.chill_t > 0.0:
		dt *= 0.9
	for l in walls:
		l[0] -= dt
		if l[0] <= 0.0:
			_shoot(l[1], l[2], 11.0)
	walls = walls.filter(func(l): return l[0] > 0.0)
	boss.t -= dt * (1.35 if tier >= 3 and boss.mode == "idle" else 1.0) * (1.25 if has_map_mod("hasted") and boss.mode == "idle" else 1.0)
	var to := pos - boss.pos
	match boss.mode:
		"stun":
			if boss.t <= 0.0:
				_rest(0.6)
			return
		"wind":
			if boss.t <= 0.0:
				boss.mode = "charge"
				sfx("axe")
				boss.t = 0.55
		"charge":
			boss.pos += boss.dir * 1000.0 * dt
			var from := boss.pos - boss_center
			if from.length() > BOSS_ARENA - boss.r:
				boss.pos = boss_center + from.limit_length(BOSS_ARENA - boss.r)
				boss.t = 0.0
			if boss.t <= 0.0:
				_rest(0.9 if enraged() else 1.5)
		"beams":
			boss.beam_a += boss.turn * (0.55 if enraged() else 0.42) * dt
			# The beams only glow at first, then they burn.
			if boss.t < 3.4:
				for i in boss.beams:
					var ray := Vector2.from_angle(boss.beam_a + TAU * i / boss.beams)
					if to.dot(ray) > 0.0 and absf(to.cross(ray)) < 24.0:
						hurt_player(12.0)
			if boss.t <= 0.0:
				_rest(1.0)
		"spiral":
			boss.beam_a += boss.turn * 2.1 * dt
			boss.count += 1
			if boss.count % 8 == 0:
				for arm in (4 if enraged() else 3):
					_shoot(boss.pos, Vector2.from_angle(boss.beam_a + TAU * arm / (4.0 if enraged() else 3.0)) * 190.0, 9.0)
			if boss.t <= 0.0:
				_rest(1.2)
		"drag":
			boss.dir = to.normalized()
			if boss.t <= 0.0:
				telegraphs.append({"pos": boss.pos, "follow": false, "r": 185.0, "wait": 0.0, "t": 0.8, "life": 0.8, "dmg": 26.0})
				_rest(1.8)
		"fans":
			boss.dir = to.normalized()
			if boss.t <= 0.0:
				var n := 7 if enraged() else 5
				for i in n:
					_shoot(boss.pos, boss.dir.rotated((i - (n - 1) * 0.5) * 0.2) * 300.0, 10.0)
				sfx("bow")
				boss.count -= 1
				boss.t = 0.6
				if boss.count <= 0:
					_rest(1.4)
		"ambush":
			boss.dir = to.normalized()
			if boss.t <= 0.0:
				if boss.count <= 0:
					_rest(1.3)
				else:
					boss.count -= 1
					boss.t = 0.95
					_fx("burst", boss.pos, 60.0, 0.35)
					boss.pos = boss_center + (pos + Vector2.from_angle(rng.randf() * TAU) * 85.0 - boss_center).limit_length(BOSS_ARENA - 60.0)
					_fx("burst", boss.pos, 70.0, 0.35)
					sfx("blink")
					telegraphs.append({"pos": boss.pos, "follow": false, "r": 130.0, "wait": 0.0, "t": 0.75, "life": 0.75, "dmg": 20.0})
		_:
			boss.dir = to.normalized()
			if boss.info.shy:
				var step := _shy(boss.dir, to.length(), 190.0, 290.0) + boss.dir.orthogonal() * 0.5
				boss.pos += step * boss.info.speed * (1.0 - minf(0.3, 0.15 * _hex("h_lead", boss))) * dt
				boss.pos = boss_center + (boss.pos - boss_center).limit_length(BOSS_ARENA - 60.0)
			elif to.length() > 90.0:
				boss.pos += boss.dir * boss.info.speed * (1.0 - minf(0.3, 0.15 * _hex("h_lead", boss))) * dt
			if boss.t <= 0.0:
				_boss_move()
	if boss.pos.distance_to(pos) < boss.r + 14.0:
		hurt_player(26.0 if boss.mode == "charge" else 14.0)

func _rest(sec: float) -> void:
	boss.mode = "idle"
	boss.t = sec

## The moves a boss uses now. The last boss has other ones below 66% and below 33% HP.
func _moves() -> Array:
	var later_: Array = boss.info.get("later", [])
	var part := 0 if boss.hp > boss.max_hp * 0.66 else (1 if boss.hp > boss.max_hp * 0.33 else 2)
	return boss.info.moves if part == 0 or later_.is_empty() else later_[part - 1]

func _boss_move() -> void:
	var angry := enraged()
	var moves := _moves()
	boss.last = moves[boss.pattern % moves.size()]
	boss.since = 0.0
	boss.pattern += 1
	boss.t = 1.6 if angry else 2.4
	match boss.last:
		"slams":
			for i in (5 if angry else 3):
				telegraphs.append({"pos": pos, "follow": true, "r": 105.0, "wait": 0.45 * i, "t": 0.85, "life": 0.85, "dmg": 24.0})
			boss.t += 1.2
		"charge":
			boss.mode = "wind"
			boss.dir = (pos - boss.pos).normalized()
			boss.t = 0.55 if angry else 0.8
		"ring":
			var n := 22 if angry else 16
			var gap := rng.randi_range(0, n - 1)
			for i in n:
				if (i - gap + n) % n > 2:
					_shoot(boss.pos, Vector2.from_angle(TAU * i / n) * 210.0, 12.0)
		"rows":
			# Rows of fire cross under the hero.
			var a := rng.randf() * PI
			for row in (3 if angry else 2):
				var way := Vector2.from_angle(a + PI * row / (3.0 if angry else 2.0))
				for i in range(-4, 5):
					telegraphs.append({"pos": pos + way * 112.0 * i, "follow": false, "r": 58.0, "wait": 0.55 * row, "t": 0.95, "life": 0.95, "dmg": 17.0})
			boss.t += 1.0
			sfx("cast")
		"choir":
			for i in (5 if angry else 4):
				var e := _enemy(HUSK, boss.pos + Vector2.from_angle(TAU * i / (5.0 if angry else 4.0)) * 95.0)
				e.voice = 9.0
				e.hp *= 0.8
				e.max_hp = e.hp
			_fx("call", boss.pos, 130.0, 0.8)
			sfx("raise")
		"beams":
			boss.mode = "beams"
			boss.beams = 3 if angry else 2
			boss.turn = 1.0 if rng.randf() < 0.5 else -1.0
			boss.beam_a = _beam_start()
			boss.t = 4.4
			sfx("ward")
		"blink":
			_fx("burst", boss.pos, 70.0, 0.4)
			boss.pos = boss_center - (pos - boss_center).limit_length(300.0)
			_fx("burst", boss.pos, 90.0, 0.4)
			sfx("blink")
			var n := 18 if angry else 13
			for wave in 2:
				for i in n:
					_shoot(boss.pos, Vector2.from_angle(TAU * (i + 0.5 * wave) / n) * (150.0 + 65.0 * wave), 9.0)
		"toll":
			# Rings with one gap. The gap starts near the hero and wanders from ring to ring.
			var gap := (pos - boss.pos).angle() + rng.randf_range(-0.5, 0.5)
			for i in (3 if angry else 2):
				waves.append({"pos": boss.pos, "r": boss.r, "wait": 0.5 + 1.15 * i, "v": 215.0, "gap": gap, "half": 0.42, "dmg": 15.0})
				gap += rng.randf_range(0.5, 0.9) * (1.0 if rng.randf() < 0.5 else -1.0)
			boss.t += 1.6
			sfx("bell")
		"pools":
			for i in (9 if angry else 6):
				telegraphs.append({"pos": pos + _around(20.0, 260.0), "follow": false, "r": 78.0, "wait": 0.14 * i, "t": 0.95, "life": 0.95, "dmg": 14.0, "pool": 6.0})
			boss.t += 0.6
			sfx("cast")
		"drag":
			boss.mode = "drag"
			boss.t = 1.5
			sfx("ward")
		"seekers":
			for i in (6 if angry else 4):
				_seeker(boss.pos, TAU * i / 6.0)
			sfx("raise")
		"fans":
			boss.mode = "fans"
			boss.count = 4 if angry else 3
			boss.t = 0.6
		"traps":
			for i in (18 if angry else 13):
				telegraphs.append({"pos": boss_center + _around(0.0, BOSS_ARENA - 60.0) if i > 3 else pos + _around(0.0, 150.0), "follow": false, "r": 82.0, "wait": 0.07 * i, "t": 1.15, "life": 1.15, "dmg": 16.0})
			boss.t += 1.0
			sfx("equip")
		"ambush":
			boss.mode = "ambush"
			boss.count = 4 if angry else 3
			boss.t = 0.1
		"spiral":
			boss.mode = "spiral"
			boss.t = 2.8 if angry else 2.2
			boss.turn = 1.0 if rng.randf() < 0.5 else -1.0
			boss.beam_a = rng.randf() * TAU
			boss.count = 0
			sfx("ward")
		"walls":
			# Lines of shots sweep over the arena. Each has one opening.
			for line in (3 if angry else 2):
				var way := Vector2.from_angle(rng.randi_range(0, 3) * PI / 2.0)
				var hole := rng.randi_range(-4, 4)
				for i in range(-8, 9):
					if absi(i - hole) > 1:
						walls.append([0.9 * line, boss_center - way * (BOSS_ARENA - 30.0) + way.orthogonal() * 58.0 * i, way * 205.0])
			boss.t += 1.8
			sfx("bell")
		"quakes":
			# Blows run outward from the boss in five or seven lines.
			var n := 7 if angry else 5
			var a := boss.dir.angle()
			for line in n:
				for i in range(1, 7):
					telegraphs.append({"pos": boss.pos + Vector2.from_angle(a + TAU * line / n) * (50.0 + 92.0 * i), "follow": false, "r": 54.0, "wait": 0.13 * i, "t": 0.8, "life": 0.8, "dmg": 18.0})
			boss.t += 1.0
			sfx("quake")
		"rain":
			for i in (26 if angry else 18):
				telegraphs.append({"pos": boss_center + _around(0.0, BOSS_ARENA - 50.0) if i % 3 > 0 else pos + _around(0.0, 110.0), "follow": false, "r": 66.0, "wait": 0.11 * i, "t": 0.9, "life": 0.9, "dmg": 16.0})
			boss.t += 1.7
			sfx("cast")
		"hounds":
			for i in (6 if angry else 4):
				var e := _enemy(RUNNER, boss.pos + Vector2.from_angle(TAU * i / 6.0) * 80.0)
				e.ends = 10.0
			_fx("call", boss.pos, 120.0, 0.8)
			sfx("raise")

## First angle of the beams: the hero stands in the middle between two of them.
func _beam_start() -> float:
	return (pos - boss.pos).angle() + PI / boss.beams

func _waves(dt: float) -> void:
	for w in waves:
		if w.wait > 0.0:
			w.wait -= dt
			if w.wait <= 0.0:
				sfx("ward")
			continue
		w.r += w.v * dt
		var to: Vector2 = pos - w.pos
		if absf(to.length() - w.r) < 13.0 and absf(angle_difference(w.gap, to.angle())) > w.half:
			hurt_player(w.dmg)
	waves = waves.filter(func(w): return w.r < BOSS_ARENA * 2.0 and boss != null)

func _pool_at(at: Vector2, r: float, sec: float) -> void:
	pools.append({"pos": at, "r": r, "t": sec, "life": sec})

func _pools(dt: float) -> void:
	for p in pools:
		p.t -= dt
		if p.life - p.t > 0.4 and p.pos.distance_to(pos) < p.r and not has("mask") and not has("hollow"):
			hurt_player(6.0)
	pools = pools.filter(func(p): return p.t > 0.0)

func _telegraphs(dt: float) -> void:
	for g in telegraphs:
		if g.wait > 0.0:
			g.wait -= dt
			if g.follow:
				g.pos = pos
			continue
		g.t -= dt
		if g.t <= 0.0:
			_fx("slam", g.pos, g.r, 0.35)
			sfx("slam")
			jolt = maxf(jolt, 6.0)
			if g.has("pool"):
				_pool_at(g.pos, g.r * 0.85, g.pool)
			if g.pos.distance_to(pos) < g.r + 10.0:
				hurt_player(g.dmg)
	telegraphs = telegraphs.filter(func(g): return g.t > 0.0)

func _fx(kind: String, p: Vector2, r: float, life: float, ang := 0.0) -> void:
	fx.append({"kind": kind, "pos": p, "r": r, "t": 0.0, "life": life, "ang": ang})

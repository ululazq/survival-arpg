extends RefCounted
## What worn equipment looks like. Each item names a shape from tools/make_gear.py and how it is dyed.
## A hero, everything worn and its colours become one mesh, so a dressed hero costs no more to draw than a bare one.

const Models = preload("res://scripts/models.gd")
const Look = preload("res://scripts/look.gd")
const Data = preload("res://scripts/data.gd")

## Base of a random item: [shape]. Its trim takes the colour of the rarity. Weapons without a shape keep the plain one of their kind.
const BASES := {
	"ironhood": "ironhood", "bonemask": "bonemask", "cowl": "cowl", "mail": "mail", "shroud": "shroud", "coat": "coat",
	"gauntlets": "ironhands", "bandages": "bandages", "silk": "silk", "chainbelt": "chainbelt", "rope": "rope", "vials": "vials",
	"greaves": "ironshoes", "boots": "boots", "slippers": "slippers", "chain": "silverchain", "teeth": "teeth", "candle": "candles",
}
## Unique item: [shape, dye, colour of the trim]. Rings and earrings are too small to see.
const UNIQUES := {
	"oath": ["twin", "ffffff", "e8d59a"], "harvest": ["scythe", "ffffff", "dfe6b0"], "knuckles": ["knuckles", "ffffff", "e6c77c"],
	"longbow": ["goodbye", "ffffff", "9fc4d8"], "bough": ["bough", "ffffff", "ff8a3c"], "brand": ["branded", "ffffff", "ff7a35"],
	"rapier": ["rapier", "ffffff", "e0606a"], "femur": ["femur", "ffffff", "b59a72"], "maul": ["maul", "ffffff", "c98a4a"],
	"candelabra": ["candelabra", "ffffff", "ffc061"], "gavel": ["toll", "ffffff", "e6c77c"], "quill": ["quill", "ffffff", "8fa8e0"],
	"rod": ["rod", "ffffff", "9ad8a4"], "sickle": ["sickle", "e4ecf4", "b8d88c"],
	"glass": ["crown", "b4d8ee", "a9def2"], "bonecrown": ["crown", "fff4dc", "e6d9b4"], "lastblood": ["crown", "dc8c84", "e0505a"],
	"blindfold": ["blindfold", "ffffff", "c0464e"], "veil": ["veil", "f0e4ff", "d9c8f0"], "hood": ["sack", "ffffff", "c7a978"],
	"mask": ["beak", "ffffff", "a8d468"], "monocle": ["goggles", "ffffff", "e6c77c"], "scholar": ["scholar", "ffffff", "ffb04a"],
	"antlers": ["antlers", "ffffff", "8fd48a"],
	"still": ["fullplate", "a8a8bc", "e0606a"], "mirror": ["fullplate", "ffffff", "c4ecff"], "thorns": ["briar", "ffffff", "9fae6a"],
	"shroud": ["shroud", "a494a8", "d9c48a"], "pall": ["shroud", "68686e", "b0a0dc"], "robe": ["shroud", "8ea868", "b4e060"],
	"cradle": ["shroud", "f4f0ff", "f0b8c4"], "spine": ["ribs", "ffffff", "ff9a4a"], "apron": ["apron", "ffffff", "ff9a4a"],
	"patchwork": ["coat", "f0b07c", "7cc4a8"],
	"tempo": ["silk", "5c5464", "e0606a"], "hand": ["bandages", "ffffff", "e6c77c"], "grip": ["ironhands", "786c7c", "b47adc"],
	"claws": ["claws", "ffffff", "d8c89c"], "thimble": ["claws", "b8b0b8", "e4ecf4"], "frostbite": ["claws", "a8d4f0", "a9def2"],
	"shackles": ["shackles", "ffffff", "c98a4a"], "cantor": ["silk", "f0cc84", "f4dc98"], "puppet": ["silk", "b87078", "f0e0c0"],
	"lantern": ["lantern", "ffffff", "ffc061"], "censer": ["lantern", "a89888", "ff7a35"], "witchlamp": ["lantern", "90a090", "9ee070"],
	"noose": ["rope", "ffffff", "e0c890"], "sash": ["rope", "d8686c", "e8c87c"], "embalm": ["vials", "ffffff", "8fd4c4"],
	"bandolier": ["vials", "c0d098", "a8e050"], "satchel": ["satchel", "b8a090", "ff9a4a"], "sack": ["satchel", "ffffff", "e6c77c"], "names": ["rope", "d0b0f0", "cc73ff"],
	"debt": ["boots", "b8a490", "e6c77c"], "runaway": ["boots", "e0a070", "e4ecf4"], "spurs": ["ironshoes", "c8a080", "e6c77c"],
	"winter": ["furboots", "ffffff", "a9def2"], "twice": ["slippers", "c89cd8", "d9c8f0"], "moon": ["slippers", "e8f0ff", "dfe6ff"],
	"barefoot": ["slippers", "f0d8a0", "f4dc98"], "ballast": ["anchors", "88b0b0", "7cc4b8"],
	"breath": ["amulet", "ffffff", "c4ecff"], "locket": ["amulet", "e0b080", "e0606a"], "eye": ["amulet", "ffffff", "8fb4ff"],
	"compass": ["amulet", "e8c890", "f0e0b0"], "orrery": ["amulet", "c0b0e0", "b79aff"], "collar": ["teeth", "ffffff", "e4ecf4"],
	"rosary": ["teeth", "a08878", "c7a978"], "keys": ["silverchain", "d8b070", "e6c77c"], "epitaph": ["candles", "c0c0d0", "dfe6ff"],
	"reliquary": ["candles", "ffffff", "ffc061"],
}
const PLACES := ["helmet", "armor", "gloves", "belt", "shoes", "necklace"]
const GREY := 0.7 # what the trim is painted with before it is dyed

## What the hero wears: place -> [shape, dye, trim, glow]. "kind" is the kind of basic attack and "bag" holds the random items.
static func of(gear: Dictionary, bag: Dictionary, kind: String) -> Dictionary:
	var out := {}
	for place in PLACES + ["weapon"]:
		var id: String = gear.get(place, "")
		if UNIQUES.has(id):
			out[place] = [UNIQUES[id][0], Color(UNIQUES[id][1]), Color(UNIQUES[id][2]), 0.4]
		elif bag.has(id):
			var shape: String = kind if place == "weapon" else BASES[bag[id].base]
			var grade: int = bag[id].kind
			out[place] = [shape, Color.WHITE, Look.GRADES[grade], [0.0, 0.0, 0.0, 0.3, 0.5][grade]]
	return out

## One mesh of a baked model without the parts that something worn replaces, together with what is worn.
static func join(model: String, worn := {}) -> ArrayMesh:
	var base: Mesh = load(Models.DIR + model + ".res")
	var hidden := worn.keys()
	if worn.has("armor"):
		hidden.append("trunk")
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	_take(all, base, hidden, null)
	for place in worn:
		_take(all, load(Models.DIR + "gear_%s.res" % worn[place][0]), [], worn[place])
	return _made(all, base)

## A weapon in the colours of an item.
static func weapon(shape: String, item = null) -> ArrayMesh:
	var base: Mesh = load(Models.DIR + "weapon_%s.res" % shape)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	_take(all, base, [], item)
	return _made(all, base)

static func _made(all: Array, base: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	if base.has_meta("bones"):
		out.set_meta("bones", base.get_meta("bones"))
	return out

static func _take(all: Array, from: Mesh, hidden: Array, item) -> void:
	var zones: Array = from.get_meta("zones", [])
	for s in from.get_surface_count():
		var zone: String = zones[s] if s < zones.size() else ""
		if zone in hidden:
			continue
		var a: Array = from.surface_get_arrays(s)
		if item != null:
			var paint: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var dye: Color = item[2] if zone == "trim" else item[1]
			var plain := zone != "trim" and dye == Color.WHITE
			for i in (0 if plain else paint.size()):
				var c := paint[i]
				if zone == "trim":
					paint[i] = Color(minf(1.0, dye.r * c.r / GREY), minf(1.0, dye.g * c.g / GREY), minf(1.0, dye.b * c.b / GREY), minf(c.a, 1.0 - item[3]))
				elif c.a > 0.5:
					paint[i] = Color(c.r * dye.r, c.g * dye.g, c.b * dye.b, c.a)
			a[Mesh.ARRAY_COLOR] = paint
		var first: int = all[Mesh.ARRAY_VERTEX].size() if all[Mesh.ARRAY_VERTEX] != null else 0
		for part in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			if a[part] == null:
				continue
			if all[part] == null:
				all[part] = a[part]
			else:
				# A packed array inside an array is a copy, so it goes back after it grew.
				var grown = all[part]
				grown.append_array(a[part])
				all[part] = grown
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if first > 0:
			for i in index.size():
				index[i] += first
		if all[Mesh.ARRAY_INDEX] == null:
			all[Mesh.ARRAY_INDEX] = index
		else:
			var list: PackedInt32Array = all[Mesh.ARRAY_INDEX]
			list.append_array(index)
			all[Mesh.ARRAY_INDEX] = list

extends SceneTree
## Bot runs for one hero: godot --headless --path . -s tests/smoke.gd -- <hero> <map>

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Main = preload("res://scripts/main.gd")
const Sim = preload("res://scripts/sim.gd")
const Bot = preload("res://tests/bot.gd")
const Trials = preload("res://scripts/trials.gd")

var dice := RandomNumberGenerator.new()

func _any(list: Array):
	return list[dice.randi() % list.size()]

func _some(list: Array, n: int) -> Array:
	var out := []
	for i in n:
		out.append(list.pop_at(dice.randi() % list.size()))
	return out

## A build like a curious player would make: any skill anywhere, with supports that work with it.
func _random_links() -> Dictionary:
	var out := {}
	var used := []
	for place in Data.LINKS:
		var pool: Array = Data.MAINS.keys() if place == "weapon" else (Data.MOVES if place == "shoes" else Data.SKILLS.keys().filter(func(id): return not id in Data.MOVES))
		var skill: String = _any(pool.filter(func(id): return not id in used))
		used.append(skill)
		var fit: Array = Data.SUPPORTS.keys().filter(func(id): return Data.works(id, skill, [], place == "weapon"))
		var casts: Array = fit.filter(func(id): return Data.SUPPORTS[id].has("trigger"))
		fit = fit.filter(func(id): return not id in casts)
		var row: Array = [skill]
		if not casts.is_empty() and (place == "armor" or dice.randf() < 0.5):
			row.append(_any(casts))
		row.append_array(_some(fit, mini(fit.size(), Data.LINKS[place] - row.size())))
		while row.size() < Data.LINKS[place]:
			row.append("")
		out[place] = row
	return out

func _init() -> void:
	var hero: String = OS.get_cmdline_user_args()[0]
	var place: String = OS.get_cmdline_user_args()[1]
	var items: Array = Data.UNIQUES.keys()
	var bosses := 0
	var fails := 0
	dice.seed = hash(hero)
	# Level 11 is only reported: what it shows helps to judge the later difficulties.
	for map_level in [1, 5, 11]:
		for s in range(1, 9 if map_level < 11 else 5):
			# Odd seeds play the default build, even seeds a random one with uniques. Later levels wear more of them.
			var free: bool = s % 2 == 0
			var gear: Array = []
			for place_ in _some(Data.GEAR.keys(), {1: 2, 5: 5, 11: 9}[map_level]):
				if free or map_level > 1:
					gear.append(_any(items.filter(func(id): return Data.UNIQUES[id].slot == place_)))
			var ranks := {}
			for id in gear:
				ranks[id] = 1 + map_level / 5
			var h: Dictionary = Data.HEROES[hero]
			var b: Dictionary = h.build.duplicate(true)
			b.tree = []
			if free:
				b.weapon = _any(Data.WEAPONS.keys())
				b.passives = _some(Data.PASSIVES.keys(), 2)
				b.links = _random_links()
			while b.tree.size() < {1: 3, 5: 14, 11: 36}[map_level]:
				var open: Array = Passives.nodes.keys().filter(func(id): return Passives.can_take(b.tree, h.sector, id))
				b.tree.append(open[dice.randi() % open.size()])
			if not Passives.valid(b.tree, h.sector):
				printerr("SCRIPT ERROR: broken tree ", b.tree)
			# As many sockets as a player with this many points has.
			b.links = Data.opened(b.links, b.tree.size())
			var sim = Sim.new(map_level, s, hero, b, gear, place, ranks)
			var most := 0
			var slow := 0
			var steps := 0
			var met := 0.0 # when the first boss came
			while sim.state in ["run", "levelup"] and steps < 60 * 720:
				var t0 := Time.get_ticks_usec()
				Bot.play(sim, 1.0 / 60.0)
				slow = maxi(slow, Time.get_ticks_usec() - t0)
				most = maxi(most, sim.enemies.size())
				steps += 1
				if met == 0.0 and sim.boss != null:
					met = sim.time
			bosses += int(sim.boss != null or sim.fallen > 0)
			fails += int(map_level < 11 and not sim.state in ["won", "dead"])
			print("%-16s map %d %s %-4s start=%.0f t=%.0f hp=%.0f lv=%d kills=%d boss=%.0f%% peak=%d slowest=%.1fms" % [
				hero + "@" + place, map_level, ("free " if free else "base ") + b.weapon + "/" + sim.main_id + " [" + "+".join(sim.lead.supports) + "] " + "+".join(sim.links.filter(func(l): return not l.lead).map(func(l): return l.id + ("<" + l.trigger if l.trigger != "" else ""))) + " " + "+".join(b.passives) + " " + "+".join(gear) + " " + "".join(Passives.keystones(b.tree)), sim.state, met, sim.time, sim.hp, sim.level, sim.kills,
				100.0 * sim.boss.hp / sim.boss.max_hp if sim.boss else -1.0, most, slow / 1000.0])
	if Main.points_for(499) != 0 or Main.points_for(500) != 1 or Main.points_for(1100) != 2 or Main.reward(100, true, 1) != 900:
		printerr("SCRIPT ERROR: XP or point maths changed")
	if hero == "reaver" and place == "graveyard":
		_check_lands()
		_check_same_seed()
		_check_trials()
		_check_elements()
		_check_main_button()
		_check_old_builds()
		_check_saves()
		_use_everything()
	print("SMOKE " + hero + " reached_boss=%d unfinished=%d" % [bosses, fails])
	quit(0 if bosses > 0 and fails == 0 else 1)

## Every plan must lead from the start to the boss, with room to walk past everything that stands in the way.
func _check_lands() -> void:
	var Land = Sim.Land
	for id in Data.MAPS:
		var most := 0
		var short := 9999
		var long := 0
		for s in range(1, 25):
			var luck := RandomNumberGenerator.new()
			luck.seed = s * 7919
			var t0 := Time.get_ticks_usec()
			var land = Land.new(Data.MAPS[id].plan, luck)
			most = maxi(most, Time.get_ticks_usec() - t0)
			short = mini(short, land.longest)
			long = maxi(long, land.longest)
			if not land.is_floor(Vector2.ZERO) or not land.is_floor(land.goal) or land.route.size() < 8 or land.route[-1] != land.index(land.goal):
				printerr("SCRIPT ERROR: no way to the boss on %s, seed %d" % [id, luck.seed])
			for e in land.ends:
				if not land.is_floor(e):
					printerr("SCRIPT ERROR: a side way ends in a wall on %s, seed %d" % [id, luck.seed])
			for i in range(1, land.solids.size()):
				for k in i:
					if land.solids[i][0].distance_to(land.solids[k][0]) < land.solids[i][1] + land.solids[k][1] + 34.0:
						printerr("SCRIPT ERROR: obstacles too close on %s, seed %d: %s %s" % [id, luck.seed, land.solids[i], land.solids[k]])
		print("LAND %-12s way %d to %d steps, slowest %.1f ms" % [id, short, long, most / 1000.0])

## Every trial of every boss must come to an end, and a careful player must be able to pass it.
func _check_trials() -> void:
	for place in Data.MAPS:
		if Data.MAPS[place].bosses.size() > 1:
			continue
		for kind in Data.BOSSES[Data.MAPS[place].bosses[0]].trials:
			for map_level in [1, 16]:
				var clean := 0
				var longest := 0.0
				for s in range(1, 7):
					var sim = Sim.new(map_level, s, ["reaver", "sniper"][s % 2], {}, [], place)
					sim.pos = sim.land.goal + Vector2(-300, 0)
					sim.seals = 0
					var n := 0
					while sim.boss == null and n < 900:
						sim.hp = sim.max_hp
						Bot.play(sim, 1.0 / 60.0)
						n += 1
					if sim.boss == null:
						printerr("SCRIPT ERROR: no boss for the trial on ", place)
						break
					# As strong as a hero who has come this far. Later difficulties hit harder than a bare hero can take.
					for i in 20:
						var pool: Array = sim._pool()
						if not pool.is_empty():
							sim._take(pool[sim.rng.randi() % pool.size()])
					sim.max_hp = 100000.0
					sim.trial = Trials.make(kind)
					var hp: float = sim.boss.hp
					var from: float = sim.time
					n = 0
					var kept := hp
					while not sim.trial.is_empty() and n < 60 * 60:
						# In the step that ends the trial he may be hit again already, so look before each step.
						kept = minf(kept, sim.boss.hp)
						sim.hp = sim.max_hp
						sim._hurt_boss(50.0, true)
						if sim.trial.t > 0.0 and Trials.hint(sim) == "":
							printerr("SCRIPT ERROR: a trial without words: ", kind)
						Bot.play(sim, 1.0 / 60.0)
						n += 1
					if not sim.trial.is_empty() or sim.boss == null or kept < hp or sim.boss.mode != "stun":
						printerr("SCRIPT ERROR: trial %s on %s does not end as it should: left %s, hp %.0f of %.0f, %s" % [kind, place, sim.trial, kept, hp, sim.boss.mode if sim.boss else "gone"])
						break
					clean += int(sim.boss.t > 4.0)
					longest = maxf(longest, sim.time - from)
				print("TRIAL %-10s %-12s level %-2d passed without a mistake %d of 6, longest %.0f s" % [kind, place, map_level, clean, longest])
	# No blow may skip a trial.
	var big = Sim.new(1, 1, "reaver", {}, [], "abbey")
	big._start_boss()
	big._hurt_boss(1e9, true)
	if big.trial.get("kind", "") != "sanctuary" or not is_equal_approx(big.boss.hp, big.boss.max_hp * 0.5):
		printerr("SCRIPT ERROR: a big blow skipped the trial")
	big.trial = {}
	big._hurt_boss(1e9, true)
	if big.state != "won":
		printerr("SCRIPT ERROR: the boss should fall after his last trial")

## Each element leaves its own mark, a rite turns the main skill, and wounds go on or burst when an enemy dies.
func _check_elements() -> void:
	var El = Sim.Elements
	var make := func(b: Dictionary):
		b.merge({"passives": ["vigor", "stone"], "tree": []})
		var sim = Sim.new(1, 5, "monk", b, [], "graveyard")
		sim.enemies.clear()
		for i in 6:
			var e = sim._enemy(sim.BRUTE, sim.pos + Vector2(60 + 6 * i, 0))
			e.max_hp = 1e6
			e.hp = 1e6
		sim._build_grid()
		return sim
	var marks := {"fire": "burn_t", "cold": "chill_t", "light": "shock_t", "poison": "venom", "phys": "bleed_t"}
	for id in Data.MAINS:
		if "minion" in Data.MAINS[id].tags:
			continue
		for rite in [""] + El.RITES.keys():
			if rite != "" and not Data.works(rite, id, [rite]):
				continue
			var supports: Array = ["swift", "heavy", "crits"] + ([rite] if rite != "" else ["critd"])
			var sim = make.call({"weapon": "bow", "main": id, "supports": supports})
			var want: String = El.RITES.get(rite, Data.element(id))
			sim.weapon = sim.weapon.duplicate()
			sim.weapon.range = 0.0
			var seen := false
			for n in 60 * 14:
				if sim.state != "run":
					sim.pick(0)
				sim.hp = sim.max_hp
				sim.step(1.0 / 60.0, Vector2.ZERO)
				seen = seen or sim.enemies.any(func(e): return e.get(marks[want]) > 0.0)
				if seen:
					break
			if not seen:
				printerr("SCRIPT ERROR: %s with '%s' leaves no mark of %s" % [id, rite, want])
	var sim = make.call({"main": "cleave", "supports": ["rite_cold", "rite_fire", "spread", "bloodburst"]})
	if sim.lead.turned != "cold" or "rite_fire" in sim.lead.supports or Data.works("rite_phys", "cleave", ["rite_phys"]):
		printerr("SCRIPT ERROR: only the first useful rite may work")
	# Bonuses of both elements count.
	sim.mods = {"phys": 0.5, "cold": 0.5}
	sim.cur = sim.lead
	if not is_equal_approx(sim.power(1.0, ["attack", "phys"]), 14.0 * 2.0 * 1.15):
		printerr("SCRIPT ERROR: a rite should keep the bonuses of the old element")
	sim.cur = null
	# A bleeding, poisoned enemy dies: three others carry on what he had, and a blast follows.
	var first = sim.enemies[0]
	El.bleed(sim, first, 10.0)
	El.poison(sim, first, 100.0)
	sim._hurt(first, 2e6, Vector2.ZERO, true)
	if sim.enemies.filter(func(e): return e.venom >= 50.0 and e.bleed_t > 0.0).size() != 4 or not sim.strikes.any(func(s): return s.look == "gore"):
		printerr("SCRIPT ERROR: wounds do not go on when an enemy dies")
	# Poison adds up and drains completely.
	var e = sim.enemies[5]
	e.venom = 0.0
	for i in 3:
		El.poison(sim, e, 40.0)
	var sum := 0.0
	for i in 200:
		sum += El.rot(sim, e)
	if not is_equal_approx(sum, 120.0) or e.venom > 0.0:
		printerr("SCRIPT ERROR: poison should deal exactly what was added, not ", sum)
	for b in Data.BOSSES.values():
		if b.weak == b.strong or not El.NAMES.has(b.weak) or not El.NAMES.has(b.strong):
			printerr("SCRIPT ERROR: odd weakness of ", b.name)
	print("ELEMENTS checked for %d main skills" % Data.MAINS.size())

## A seed gives the same run again, down to the last kill.
func _check_same_seed() -> void:
	var ends := []
	for i in 2:
		var sim = Sim.new(1, 77, "dancer", {}, [], "abbey")
		for n in 60 * 60:
			sim.hp = sim.max_hp
			Bot.play(sim, 1.0 / 60.0)
		ends.append([sim.kills, sim.pos, sim.level])
	print("SEED ", ends)
	if ends[0] != ends[1]:
		printerr("SCRIPT ERROR: the same seed gave two different runs")

## Off means off: no blow of the main skill and no jump of Flicker Strike.
func _check_main_button() -> void:
	for id in ["flicker", "cyclone", "blades", "flame"]:
		var sim = Sim.new(1, 2, "dancer", {"main": id, "supports": ["swift", "heavy", "echo", "crits"], "passives": ["vigor", "stone"]}, [])
		for n in 60 * 30:
			if sim.state == "levelup":
				sim.pick(0)
			sim.hp = sim.max_hp
			sim.step(1.0 / 60.0, Vector2.ZERO)
		if sim.uses == 0:
			printerr("SCRIPT ERROR: main skill never worked: ", id)
		sim.set_main(false)
		var uses: int = sim.uses
		var from: Vector2 = sim.pos
		for n in 60 * 5:
			if sim.state == "levelup":
				sim.pick(0)
			sim.hp = sim.max_hp
			sim.step(1.0 / 60.0, Vector2.ZERO)
			if sim.cyclone_t > 0.0 or sim.blades_t > 0.0 or sim.flame_t > 0.0:
				printerr("SCRIPT ERROR: main skill goes on after it was stopped: ", id)
				break
		if sim.uses != uses or sim.pos.distance_to(from) > 30.0:
			printerr("SCRIPT ERROR: main skill still works while off: ", id)
		sim.set_main(true)
		for n in 60 * 5:
			if sim.state == "levelup":
				sim.pick(0)
			sim.hp = sim.max_hp
			sim.step(1.0 / 60.0, Vector2.ZERO)
		print("BUTTON %s: %d uses before, %d after it was switched on again" % [id, uses, sim.uses - uses])
		if sim.uses == uses:
			printerr("SCRIPT ERROR: main skill does not come back: ", id)

## Builds saved by v0.4 must load with their skills kept, and every support must be usable by some main skill.
func _check_old_builds() -> void:
	var m = Main.new()
	var b: Dictionary = m._checked("sniper", {"attack": "bow", "skills": ["roll", "storm", "snare"], "passives": ["venom", "wisp"], "tree": []})
	if b.weapon != "bow" or b.lead != "weapon" or b.links.weapon[0] != "barrage" or b.links.shoes[0] != "roll" or b.links.armor[0] != "storm" or b.passives != ["venom", "wisp"]:
		printerr("SCRIPT ERROR: old build not converted ", b)
	b = m._checked("sage", {"attack": "gone", "skills": ["meteor", "nova", "star"], "main": "meteor", "second": "meteor"})
	if b.links.weapon[0] != "meteor" or b.links.armor[0] in ["", "meteor"] or not b.links.shoes[0] in Data.MOVES:
		printerr("SCRIPT ERROR: broken build not repaired ", b)
	for id in Data.SUPPORTS.keys() + Data.SKILLS.keys() + Data.PASSIVES.keys():
		if not ResourceLoader.exists("res://assets/icons/%s.svg" % id):
			printerr("SCRIPT ERROR: no icon for ", id)
	for id in Data.SUPPORTS:
		if not Data.mains().keys().any(func(k): return Data.works(id, k, []) or Data.works(id, k, [], false)):
			printerr("SCRIPT ERROR: support fits nothing: ", id)
	if not Data.works("faster", "cleave", ["spirit"]) or Data.works("faster", "cleave", []):
		printerr("SCRIPT ERROR: Spirit Blade should open projectile supports")
	# Every item must be found on exactly one map.
	for id in Data.UNIQUES:
		if Data.MAPS.values().filter(func(p): return id in p.drops).size() != 1:
			printerr("SCRIPT ERROR: item without one home: ", id)
	b = m._checked("oath", {"main": "axe", "supports": ["spirit", "heavy", "frost", "onhurt"], "move": "dash", "second": "ward", "passives": ["stone", "crown"], "tree": []})
	if b.weapon != "axe" or b.links.weapon != ["cleave", "spirit", "heavy", "frost", "", ""] or b.links.armor.slice(0, 2) != ["ward", "onhurt"]:
		printerr("SCRIPT ERROR: v0.6 build not converted ", b)
	m.free()
	for id in Passives.nodes:
		if Passives.nodes[id].kind != "start" and not ResourceLoader.exists("res://assets/icons/%s.svg" % Passives.icon(id)):
			printerr("SCRIPT ERROR: no icon for node ", id)
	_check_links()

func _links(rows: Dictionary) -> Dictionary:
	var out := {}
	for place in Data.LINKS:
		out[place] = rows.get(place, [])
	return out

func _check_links() -> void:
	# Each trigger has to cast its skill during a run, and that skill has no button.
	for t in Data.SUPPORTS.keys().filter(func(id): return Data.SUPPORTS[id].has("trigger")):
		var sim = Sim.new(1, 3, "reaver", {"links": _links({"weapon": ["cleave", "heavy", "swift", "crits"], "helmet": ["nova", t], "shoes": ["dash"]})}, [])
		var nova = sim.owner("nova")
		if sim.skills != ["dash"] or sim.use("nova"):
			printerr("SCRIPT ERROR: a triggered skill still has a button: ", t)
		var casts := 0
		for i in 60 * 90:
			if sim.state == "levelup":
				sim.pick(0)
			var before: float = nova.wait
			if t == "onmove":
				sim.use("dash")
			sim.hp = sim.max_hp
			sim.sounds.clear()
			# Some triggers need a hero who stands still for a while.
			sim.step(1.0 / 60.0, Vector2.ZERO if t == "onstill" and i % 240 > 60 else Vector2.from_angle(i / 200.0))
			casts += int(nova.wait > before)
		print("TRIGGER %s cast %d times in 90 s" % [t, casts])
		if casts == 0:
			printerr("SCRIPT ERROR: trigger never fired: ", t)
	# Critical cyclones cast skills from two other pieces. What was cast that way sets nothing off.
	var sim = Sim.new(1, 4, "dancer", {"lead": "gloves", "links": _links({"gloves": ["cyclone", "crits", "swift"], "weapon": ["meteor", "oncrit", "wider"], "helmet": ["star", "oncrit"], "armor": ["nova", "heavy"], "shoes": ["leap", "onkill"]})}, [])
	if sim.main_id != "cyclone" or sim.skills != ["leap", "nova"] or sim.owner("leap").trigger != "" or sim.lead.supports != ["crits", "swift"]:
		printerr("SCRIPT ERROR: links are read wrong: ", sim.main_id, sim.skills)
	var seen := {}
	for i in 60 * 60:
		if sim.state == "levelup":
			sim.pick(0)
		sim.hp = sim.max_hp
		var rests: Array = sim.links.map(func(l): return l.wait)
		sim.step(1.0 / 60.0, Vector2.from_angle(i / 200.0))
		for n in sim.links.size():
			if sim.links[n].wait > rests[n]:
				seen[sim.links[n].id] = seen.get(sim.links[n].id, 0) + 1
	print("TRIGGER critical cyclone, 60 s: ", seen)
	if not seen.has("meteor") or not seen.has("star"):
		printerr("SCRIPT ERROR: both skills should be cast on critical hits: ", seen, " ", sim.state, " ", sim.time)
	sim.owner("star").wait = 0.0
	sim.owner("star").due = false
	sim.cur = sim.owner("meteor")
	sim.crit = true
	sim._on_hit(sim._enemy(sim.HUSK, sim.pos + Vector2(80, 0)), 10.0)
	if sim.owner("star").due:
		printerr("SCRIPT ERROR: a triggered skill set off another trigger")
	# A support changes only the skill beside it.
	sim.cur = sim.owner("meteor")
	var wide: float = sim.area()
	sim.cur = sim.owner("nova")
	if not is_equal_approx(wide, sim.area() * 1.35):
		printerr("SCRIPT ERROR: a support reaches skills in other pieces")
	sim.cur = null
	if Data.sockets(0).values() != [5, 2, 1, 1, 1] or Data.sockets(14) != Data.LINKS or Data.opens_at("weapon", 5) != 3 or Data.opens_at("armor", 5) != 14:
		printerr("SCRIPT ERROR: sockets open in the wrong order")
	# Moving things around in the menu keeps every build playable.
	var m = Main.new()
	m.audio = Silent.new()
	m.saving = false
	m.xp = 1000000
	for id in Data.HEROES:
		m.builds[id] = m._checked(id, {})
		if m._checked(id, m.builds[id]) != m.builds[id]:
			printerr("SCRIPT ERROR: a good build is changed on loading: ", id)
		for place in Data.LINKS:
			var row: Array = m.builds[id].links[place]
			for k in row.slice(1):
				if k != "" and not Data.works(k, row[0], row.slice(1), place == "weapon"):
					printerr("SCRIPT ERROR: %s starts with a useless support: %s with %s" % [id, k, row[0]])
	for i in 4000:
		m.hero = _any(Data.HEROES.keys())
		var place: String = _any(Data.LINKS.keys())
		var at: int = dice.randi() % Data.LINKS[place]
		if i % 9 == 0:
			m.lead_with(place)
		elif at > 0:
			m.equip(place, at, _any(Data.SUPPORTS.keys() + [""]))
		else:
			m.equip(place, 0, _any((Data.MAINS if m.build().lead == place else Data.SKILLS).keys()))
		var b: Dictionary = m.build()
		var skills: Array = b.links.values().map(func(r): return r[0]).filter(func(k): return k != "")
		if not Data.MAINS.has(b.links[b.lead][0]) or skills.any(func(k): return skills.count(k) > 1) or m._checked(m.hero, b) != b:
			printerr("SCRIPT ERROR: a build broke in the menu: ", b)
			break
	m.audio.free()
	m.free()

class Silent extends Node:
	func play(_id: String) -> void:
		pass

## Saves from older versions keep their progress and items.
func _check_saves() -> void:
	if Main.beaten_from(5) != {"graveyard": 4} or Main.beaten_from({"graveyard": 3, "abbey": 1}) != {"graveyard": 2}:
		printerr("SCRIPT ERROR: old progress not converted")
	var m = Main.new()
	m.owned = ["glass", "bonecrown", "lantern"]
	if m._checked_gear(["glass", "bonecrown", "lantern", "coil"]) != {"helmet": "glass", "belt": "lantern"}:
		printerr("SCRIPT ERROR: old items not put in their places")
	var want := func(what: String, id: String, level: int) -> void:
		if m.open_level(id) != level:
			printerr("SCRIPT ERROR: %s: %s opens at %d, not %d" % [what, id, m.open_level(id), level])
	want.call("new game", "graveyard", 1)
	want.call("new game", "abbey", 0)
	m.beaten = {"graveyard": 5, "abbey": 5, "crypt": 5, "wood": 4}
	want.call("before the king", "graveyard", 5)
	want.call("before the king", "pit", 1)
	want.call("before the king", "village", 1)
	want.call("before the king", "night", 0)
	want.call("before the king", "throne", 4)
	m.beaten.wood = 5
	m.beaten.throne = 5
	want.call("after the king", "graveyard", 6)
	want.call("after the king", "throne", 5)
	m.beaten = {"graveyard": 20, "abbey": 20, "crypt": 20, "wood": 20, "throne": 20}
	want.call("the end", "graveyard", 20)
	want.call("the end", "throne", 20)
	m.gear = {"weapon": "longbow"}
	m.builds = {"monk": {"weapon": "fists"}}
	if m.weapon_of("monk") != "bow":
		printerr("SCRIPT ERROR: a unique weapon should set the basic attack")
	m.free()

## Every skill, support, passive and item takes part in a short fight, horde and boss.
func _use_everything() -> void:
	var mains: Array = Data.mains().keys()
	var moves: Array = Data.MOVES.duplicate()
	var others: Array = Data.SKILLS.keys().filter(func(id): return not id in moves)
	var supports: Array = Data.SUPPORTS.keys()
	var passives: Array = Data.PASSIVES.keys()
	var used := {}
	for i in 60:
		var main: String = mains[i % mains.size()]
		# Two skills with a button and one that is cast by itself, each with other supports.
		var rest: Array = others.filter(func(id): return id != main)
		var take := func(n: int, k: int) -> Array: return range(n).map(func(q): return supports[(i * 7 + k + q) % supports.size()])
		var cast: Array = ["oncrit", "onkill", "onhurt", "onmove", "rhythm", "onstill"]
		var b := {"weapon": Data.WEAPONS.keys()[i % 5], "tree": [], "passives": range(2).map(func(k): return passives[(i * 2 + k) % passives.size()]),
			"links": {"weapon": [main] + take.call(5, 0), "armor": [rest[i % rest.size()]] + take.call(5, 5).filter(func(id): return not id in cast), "helmet": [rest[(i + 20) % rest.size()], cast[i % 6]] + take.call(2, 10),
				"gloves": [""], "shoes": [moves[i % moves.size()]] + take.call(3, 12)}}
		var gear: Array = Data.GEAR.keys().map(func(p):
			var fit: Array = Data.UNIQUES.keys().filter(func(id): return Data.UNIQUES[id].slot == p)
			return fit[i % fit.size()])
		var sim = Sim.new(1, i + 1, "monk", b, gear, ["graveyard", "forge", "throne"][i % 3])
		var done := {b.links.shoes[0]: 0, b.links.armor[0]: 0}
		var chances := done.duplicate()
		for n in 60 * 26:
			if sim.state == "levelup":
				sim.pick(n % sim.choices.size())
			if sim.state != "run":
				break
			sim.hp = sim.max_hp
			for k in done:
				var id: String = k
				var before: float = sim.cooldown[id]
				var goal: bool = sim._best_cluster(380.0) != null
				sim.use(id)
				done[k] += int(sim.cooldown[id] > before)
				# Some skills wait for something to aim at, and during a trial there may be nothing.
				chances[k] += int(before <= 0.0 and goal)
			sim.sounds.clear()
			sim.step(1.0 / 60.0, Vector2.from_angle(n / 150.0) if n % 200 < 150 else Vector2.ZERO)
		for id in b.links.values().reduce(func(a, r): return a + r, []) + b.passives + gear:
			used[id] = true
		for k in done:
			if done[k] == 0 and chances[k] > 0 and sim.state == "run" and not (not k in moves and "reaction" in sim.perks):
				printerr("SCRIPT ERROR: never cast: ", k)
	var all: Array = mains + moves + Data.SKILLS.keys().filter(func(id): return not id in moves) + supports + passives + Data.UNIQUES.keys()
	var left := all.filter(func(id): return not used.has(id))
	print("USED %d of %d parts, left out: %s" % [all.size() - left.size(), all.size(), left])

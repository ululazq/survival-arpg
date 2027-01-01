extends SceneTree
## Bot runs for one hero: godot --headless --path . -s tests/smoke.gd -- <hero> <map>

const Data = preload("res://scripts/data.gd")
const Passives = preload("res://scripts/tree.gd")
const Main = preload("res://scripts/main.gd")
const Sim = preload("res://scripts/sim.gd")
const Bot = preload("res://tests/bot.gd")
const Trials = preload("res://scripts/trials.gd")
const Loot = preload("res://scripts/loot.gd")
const Forms = preload("res://scripts/forms.gd")
const Outfit = preload("res://scripts/outfit.gd")

var dice := RandomNumberGenerator.new()

func _any(list: Array):
	return list[dice.randi() % list.size()]

func _some(list: Array, n: int) -> Array:
	var out := []
	for i in n:
		out.append(list.pop_at(dice.randi() % list.size()))
	return out

## What a player who got this far wears from the bag, one piece for each place in the list.
func _finds(places: Array, map_level: int) -> Array:
	return places.map(func(p): return Loot.roll(dice, map_level, 0.5, -1, p))

## Every part of a build at the level a player who got this far has.
func _trained(b: Dictionary, n: int) -> Dictionary:
	var out := {}
	for id in b.links.values().reduce(func(a, r): return a + r, []):
		if id != "":
			out[id] = n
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
	# Often a piece holds more than one skill, which then share their supports and their trigger.
	for place in ["armor", "helmet", "gloves"]:
		if dice.randf() < 0.4:
			var more: String = _any(Data.SKILLS.keys().filter(func(id): return not id in used and not id in Data.MOVES))
			used.append(more)
			out[place][dice.randi() % (Data.LINKS[place] - 1) + 1] = more
	return out

func _init() -> void:
	var hero: String = OS.get_cmdline_user_args()[0]
	var place: String = OS.get_cmdline_user_args()[1]
	if place == "lives":
		dice.seed = 7
		_compare_lives(hero)
		quit()
		return
	var items: Array = Data.UNIQUES.keys()
	var bosses := 0
	var fails := 0
	dice.seed = hash(hero)
	# Level 11 is only reported: what it shows helps to judge the later difficulties.
	for map_level in [1, 5, 11]:
		for s in range(1, 9 if map_level < 11 else 7):
			# Odd seeds play the default build, even seeds a random one with uniques. Later levels wear more of them.
			# Two more fights at level 11 wear nine legendary and mythic items instead, to compare them with unique ones.
			var rolled: bool = map_level == 11 and s > 4
			var free: bool = s % 2 == 0 and not rolled
			var gear: Array = []
			var worn: Array = _some(Data.GEAR.keys(), {1: 2, 5: 5, 11: 9}[map_level])
			for place_ in worn if not rolled else []:
				if free or map_level > 1:
					gear.append(_any(items.filter(func(id): return Data.UNIQUES[id].slot == place_)))
			var loot: Array = _finds(Data.GEAR.keys().filter(func(p): return not p in worn), map_level) if map_level > 1 else []
			if rolled:
				loot = Data.GEAR.keys().map(func(p): return Loot.roll(dice, map_level, 0.0, 3 + int(dice.randf() < 0.25), p))
			# The random lines of the unique items.
			for id in gear:
				loot.append({"level": map_level, "lines": [Loot.line(dice, Data.UNIQUES[id].slot, map_level, [])]})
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
			var sim = Sim.new(map_level, s, hero, b, gear, place, ranks, loot, _trained(b, {1: 1, 5: 6, 11: 12}[map_level]))
			var most := 0
			var slow := 0
			var steps := 0
			var met := 0.0 # when the first boss came
			# Twelve minutes, or four from the moment the boss came: a slow road alone is not a run that hangs.
			while sim.state in ["run", "levelup"] and (steps < 60 * 720 or met > 0.0 and sim.time < met + 240.0):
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
				hero + "@" + place, map_level, ("free " if free else ("loot " if rolled else "base ")) + b.weapon + "/" + sim.main_id + " [" + "+".join(sim.lead.supports) + "] " + "+".join(sim.links.filter(func(l): return not l.lead).map(func(l): return l.id + ("<" + l.trigger if l.trigger != "" else ""))) + " " + "+".join(b.passives) + " " + "+".join(gear) + " " + "".join(Passives.keystones(b.tree)), sim.state, met, sim.time, sim.hp, sim.level, sim.kills,
				100.0 * sim.boss.hp / sim.boss.max_hp if sim.boss else -1.0, most, slow / 1000.0])
	if Main.points_for(499) != 0 or Main.points_for(500) != 1 or Main.points_for(1100) != 2 or Main.reward(100, true, 1) != 900:
		printerr("SCRIPT ERROR: XP or point maths changed")
	if hero == "reaver" and place == "graveyard":
		_check_lands()
		_check_same_seed()
		_check_trials()
		_check_elites()
		_check_elements()
		_check_main_button()
		_check_old_builds()
		_check_saves()
		_check_presets()
		_check_chains()
		_check_auras()
		_check_loot()
		_check_levels()
		_check_map_mods()
		_check_atlas_tree()
		_check_outfits()
		_check_forms()
		_check_keystones()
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
				if id == "corpse" and sim.graves.is_empty():
					# Nothing dies here, so somebody has to have died before.
					sim.graves.append([sim.pos + Vector2(70, 0), sim.time])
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

## Builds saved by v0.4 must load with their skills kept, and every support must be usable by some main skill, aura or shout.
func _check_old_builds() -> void:
	var m = Main.new()
	var b: Dictionary = m._checked("sniper", {"attack": "bow", "skills": ["roll", "storm", "snare"], "passives": ["venom", "wisp"], "tree": []})
	if b.weapon != "bow" or b.lead != "barrage" or b.links.weapon[0] != "barrage" or b.links.shoes[0] != "roll" or b.links.armor[0] != "storm" or b.passives != ["venom", "wisp"]:
		printerr("SCRIPT ERROR: old build not converted ", b)
	b = m._checked("sage", {"attack": "gone", "skills": ["meteor", "nova", "star"], "main": "meteor", "second": "meteor"})
	if b.links.weapon[0] != "meteor" or b.links.armor[0] in ["", "meteor"] or not b.links.shoes[0] in Data.MOVES:
		printerr("SCRIPT ERROR: broken build not repaired ", b)
	for id in Data.SUPPORTS.keys() + Data.SKILLS.keys() + Data.PASSIVES.keys():
		if not ResourceLoader.exists("res://assets/icons/%s.svg" % id):
			printerr("SCRIPT ERROR: no icon for ", id)
	for id in Data.SUPPORTS:
		if not (Data.mains().keys() + Data.AURAS.keys() + Data.CRIES).any(func(k): return Data.works(id, k, ["h_lead", "nova"]) or Data.works(id, k, [], false)):
			printerr("SCRIPT ERROR: support fits nothing: ", id)
	if not Data.works("faster", "cleave", ["spirit"]) or Data.works("faster", "cleave", []):
		printerr("SCRIPT ERROR: Spirit Blade should open projectile supports")
	# Every item has exactly one home among the 14 original maps; later Atlas maps share themed pools.
	var core := ["graveyard", "abbey", "crypt", "wood", "village", "gaol", "orchard", "causeway", "ossuary", "forge", "observatory", "pit", "night", "throne"]
	for id in Data.UNIQUES:
		if core.filter(func(k): return id in Data.MAPS[k].drops).size() != 1:
			printerr("SCRIPT ERROR: item without one core home: ", id)
		if Data.MAPS.values().filter(func(p): return id in p.drops).is_empty():
			printerr("SCRIPT ERROR: item dropped nowhere: ", id)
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
		var sim = Sim.new(1, 3, "reaver", {"links": _links({"weapon": ["cleave", "heavy", "swift", "crits"], "helmet": ["nova", t], "shoes": ["dash"]})}, ["reliquary"] if t == "onbreak" else [])
		var nova = sim.chains[0]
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
			if t == "onbreak":
				sim.shield = 2.0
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
		var rests: Array = sim.chains.map(func(c): return c.wait)
		sim.step(1.0 / 60.0, Vector2.from_angle(i / 200.0))
		for n in sim.chains.size():
			if sim.chains[n].wait > rests[n]:
				var id: String = sim.chains[n].links[0].id
				seen[id] = seen.get(id, 0) + 1
	print("TRIGGER critical cyclone, 60 s: ", seen)
	if not seen.has("meteor") or not seen.has("star"):
		printerr("SCRIPT ERROR: both skills should be cast on critical hits: ", seen, " ", sim.state, " ", sim.time)
	for c in sim.chains:
		c.wait = 0.0
		c.step = -1
		c.due = false
	sim.cur = sim.owner("meteor")
	sim.crit = true
	sim._on_hit(sim._enemy(sim.HUSK, sim.pos + Vector2(80, 0)), 10.0)
	if sim.chains.any(func(c): return c.due):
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
		var dark: Array = Sim.new(1, 1, id, m.builds[id], []).auras.filter(func(a): return not a.lit)
		if not dark.is_empty():
			printerr("SCRIPT ERROR: %s starts with an aura that does not burn: %s" % [id, dark])
		m.hero = id
		for place in Data.LINKS:
			var row: Array = m.builds[id].links[place]
			for at in row.size():
				if row[at] != "" and not m.fits(place, at, row[at]):
					printerr("SCRIPT ERROR: %s starts with a useless support: %s in the %s" % [id, row[at], place])
	for i in 4000:
		m.hero = _any(Data.HEROES.keys())
		var place: String = _any(Data.LINKS.keys())
		var at: int = dice.randi() % Data.LINKS[place]
		if i % 9 == 0:
			m.lead_with(_any(m.parts().map(func(part): return part.id)))
		else:
			m.equip(place, at, _any(Data.SUPPORTS.keys() + ["", "", ""] if i % 2 == 0 else Data.SKILLS.keys()))
		var b: Dictionary = m.build()
		var skills: Array = b.links.values().reduce(func(a, r): return a + r, []).filter(func(k): return Data.SKILLS.has(k))
		if not b.lead in skills or not Data.MAINS.has(b.lead) or skills.any(func(k): return skills.count(k) > 1) or m._checked(m.hero, b) != b:
			printerr("SCRIPT ERROR: a build broke in the menu: ", b)
			break
	m.audio.free()
	m.free()

## Several skills in one piece: they share supports, one trigger casts them in turn, and the four supports that need such links.
func _check_chains() -> void:
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: chains: ", what)
	var clash: Array = Data.SKILLS.keys().filter(func(id): return Data.SUPPORTS.has(id) or Data.LINKS.has(id))
	want.call("skills and supports have names of their own %s" % [clash], clash.is_empty())
	var run := func(sim, sec: float, each: Callable) -> void:
		for i in int(sec * 60.0):
			if sim.state == "levelup":
				sim.pick(0)
			sim.hp = sim.max_hp
			sim.sounds.clear()
			sim.step(1.0 / 60.0, Vector2.from_angle(i / 200.0))
			each.call()
	var make := func(rows: Dictionary): return Sim.new(1, 4, "dancer", {"lead": "weapon", "passives": ["vigor", "stone"], "links": _links(rows)}, [])
	var sim = make.call({"weapon": ["swift", "cleave", "wider", "nova"], "armor": ["wider", "nova", "onkill", "tempest", "c_war", "heavy"], "shoes": ["dash"]})
	want.call("the main skill may sit anywhere", sim.main_id == "cleave" and sim.lead.supports == ["swift", "wider"])
	var c = sim.chains[0]
	want.call("one trigger casts them all", sim.chains.size() == 1 and c.links.map(func(l): return l.id) == ["nova", "tempest", "c_war"] and "wider" in c.links[0].supports and "wider" in c.links[1].supports and not "heavy" in c.links[2].supports)
	want.call("more skills rest longer", sim.chain_time(c) > sim.trigger_time(c.links[0]) and sim.chain_time(c) < c.links.map(func(l): return sim.trigger_time(l)).reduce(func(a, b): return a + b))
	var order := []
	var last := [0]
	run.call(sim, 120.0, func():
		if sim.casts > last[0] and order.size() < 6:
			order.append(sim.cast_id)
		last[0] = sim.casts)
	print("CHAIN cast in this order: ", order)
	want.call("in the order of the sockets", order == ["nova", "tempest", "c_war", "nova", "tempest", "c_war"])
	# A hex that hits carry locks nothing and has no ring.
	sim = make.call({"weapon": ["fireball", "hexhand", "h_frail"], "armor": ["nova"], "shoes": ["dash"]})
	want.call("a carried hex is free", sim.auras[0].lock == 0.0 and sim.auras[0].lit and sim.hexes.is_empty() and sim.lead.carries == ["h_frail"])
	var hexed := [0]
	run.call(sim, 20.0, func(): hexed[0] += int(sim.enemies.any(func(e): return sim._hex("h_frail", e) > 0.0)))
	want.call("hits put it on enemies", hexed[0] > 60)
	want.call("alone it does nothing", not Data.works("hexhand", "fireball", ["fireball", "nova"]) and not Data.works("hexhand", "h_frail", ["h_frail", "dash"]))
	# Mounting Wrath grows with the main skill and falls with it.
	sim = make.call({"weapon": ["fireball", "mounting"], "shoes": ["dash"]})
	run.call(sim, 25.0, func(): pass)
	var top: float = sim.rise
	sim.set_main(false)
	run.call(sim, 4.0, func(): pass)
	print("CHAIN wrath rose to %.1f, then fell to %.1f" % [top, sim.rise])
	want.call("wrath rises and falls", top > 3.0 and sim.rise == 0.0)
	# Strikes are kept back while the skill waits. The main skill is off and has stored some by now.
	sim = make.call({"weapon": ["fireball", "hoard"], "armor": ["star", "hoard"], "shoes": ["dash"]})
	run.call(sim, 12.0, func(): pass)
	want.call("a button that waits stores strikes", sim.owner("star").stored == 4.0)
	var n := [0, false]
	# Starfall waits for something to aim at.
	run.call(sim, 10.0, func():
		if not n[1]:
			n[0] = sim.casts
			n[1] = sim.use("star")
			if n[1]:
				want.call("the next use lets them go", sim.owner("star").stored == 0.0 and sim.again.filter(func(a): return a.link == sim.owner("star")).size() == 4))
	run.call(sim, 1.0, func(): pass)
	want.call("and they are cast", n[1] and sim.casts >= n[0] + 4)
	# A shade works from its own place and never moves the hero.
	for id in Data.MAINS.keys().filter(func(k): return Data.works("shade", k, [])):
		sim = make.call({"weapon": [id, "shade"], "armor": ["star" if id != "star" else "nova", "shade"], "shoes": ["dash"]})
		var seen := [0, 0]
		run.call(sim, 14.0, func():
			sim.use(sim.skills[1])
			seen[0] += int(sim.shades.any(func(s): return s.link == sim.lead and s.since < 0.1))
			seen[1] += int(sim.shades.any(func(s): return s.link != sim.lead)))
		if seen[0] == 0 or seen[1] == 0:
			printerr("SCRIPT ERROR: chains: no shade for ", id, " ", seen)
	print("CHAINS checked")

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
	# The six maps added to the Atlas do not all hang off the first win. The Barrow waits for
	# the Village only (it is the Keeper's downs, but the graveyard must open two roads on the
	# first win), so a new player still sees two roads open at once. The others wait for their
	# own boss's line: fen after the Crypt, thicket after the Wood, cinder after the Forge,
	# maw after the Catacombs, and eclipse after the Spire.
	want.call("new game", "fen", 0)
	want.call("new game", "barrow", 0)
	want.call("new game", "thicket", 0)
	want.call("new game", "cinder", 0)
	want.call("new game", "maw", 0)
	want.call("new game", "eclipse", 0)
	m.beaten = {"graveyard": 1}
	want.call("after the graveyard only", "abbey", 1)
	want.call("after the graveyard only", "village", 1)
	want.call("after the graveyard only", "fen", 0)
	want.call("after the graveyard only", "barrow", 0)
	want.call("after the graveyard only", "thicket", 0)
	want.call("after the graveyard only", "cinder", 0)
	want.call("after the graveyard only", "maw", 0)
	# the old Abbey/Village gate no longer opens them
	m.beaten = {"graveyard": 1, "abbey": 1}
	want.call("after the abbey", "fen", 0)
	want.call("after the abbey", "thicket", 0)
	m.beaten = {"graveyard": 1, "village": 1}
	want.call("after the village", "barrow", 1)
	want.call("after the village", "cinder", 0)
	# each opens behind its own boss's line
	m.beaten = {"graveyard": 1, "abbey": 1, "crypt": 1}
	want.call("after the crypt", "fen", 1)
	m.beaten = {"graveyard": 1, "village": 1, "wood": 1}
	want.call("after the wood", "thicket", 1)
	m.beaten = {"graveyard": 1, "abbey": 1, "gaol": 1, "forge": 1}
	want.call("after the forge", "cinder", 1)
	m.beaten = {"graveyard": 1, "abbey": 1, "crypt": 1, "ossuary": 1, "belfry": 1, "catacombs": 1}
	want.call("after the catacombs", "maw", 1)
	m.beaten = {"graveyard": 5, "abbey": 5, "crypt": 5, "wood": 4}
	want.call("before the king", "graveyard", 6)
	want.call("before the king", "pit", 1)
	want.call("before the king", "village", 1)
	want.call("before the king", "night", 0)
	want.call("before the king", "throne", 4)
	m.beaten.wood = 5
	m.beaten.throne = 5
	want.call("a king of level 5", "throne", 5)
	m.beaten = {"graveyard": 12, "abbey": 12, "crypt": 12, "wood": 10, "throne": 9}
	want.call("twelve levels without the king", "graveyard", 12)
	want.call("twelve levels without the king", "wood", 11)
	m.beaten.throne = 10
	want.call("after the king", "graveyard", 13)
	m.beaten = {"graveyard": 20, "abbey": 20, "crypt": 20, "wood": 20, "throne": 20}
	want.call("the end", "graveyard", 20)
	want.call("the end", "throne", 20)
	m.gear = {"weapon": "longbow"}
	m.builds = {"monk": {"weapon": "fists"}}
	if m.weapon_of("monk") != "bow":
		printerr("SCRIPT ERROR: a unique weapon should set the basic attack")
	# Old saves without maps_bag or atlas_tree load cleanly, and new ones round-trip.
	var old_data := {"beaten": {"graveyard": 2, "abbey": 1}, "map": "abbey", "hero": "reaver"}
	m._take(old_data)
	if not m.maps_bag.is_empty() or not m.atlas_tree.is_empty():
		printerr("SCRIPT ERROR: old save should start with empty map bag and atlas tree")
	m.maps_bag = {"m1": Data.roll_map(dice, "graveyard", 2, 4)}
	m.next_map = 2
	m.atlas_tree = ["root", "h1"]
	var saved_p: Dictionary = m.progress().duplicate(true)
	m.maps_bag = {}
	m.atlas_tree = []
	m._take(saved_p)
	if not m.maps_bag.has("m1") or m.atlas_tree != ["root", "h1"] or m.next_map != 2:
		printerr("SCRIPT ERROR: map bag or atlas tree did not survive save round-trip")
	m.free()
	_check_code()

## A saved build comes back exactly, whatever was done in between, and bad ones do no harm.
func _check_presets() -> void:
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: saved builds: ", what)
	var luck := RandomNumberGenerator.new()
	luck.seed = 9
	var m = Main.new()
	m.audio = Silent.new()
	m.saving = false
	m.xp = 60000
	m.owned = ["glass", "longbow"]
	m.bag = {"#1": Loot.roll(luck, 5, 0.0, 0, "belt"), "#2": Loot.roll(luck, 5, 0.0, 0, "belt")}
	m._complete()
	m.hero = "sage"
	m.gear = {"helmet": "glass", "belt": "#1"}
	m.toggle_node("4a")
	m.take_form("fireball", 0, 1)
	want.call("the starting tree takes a point", m.build().tree == ["4a"])
	var was: Dictionary = m.build().duplicate(true)
	want.call("the first is kept", m.save_preset() == 0 and m.in_use(0) and not m.would_lose(0))
	want.call("its items are not broken in bulk", m.loose(0) == ["#2"] and m.presets_with("#1").size() == 1)
	# Changing the build must not reach into the saved one.
	m.equip("weapon", 0, "meteor")
	m.toggle_node("4b")
	m.gear = {"weapon": "longbow", "belt": "#2"}
	want.call("it is told apart from a changed one", not m.in_use(0) and m.would_lose(0))
	m.hero = "monk"
	m.use_preset(0)
	want.call("it comes back", m.hero == "sage" and m.build() == was and m.gear == {"helmet": "glass", "belt": "#1"} and m.in_use(0))
	m.equip("weapon", 0, "meteor")
	want.call("playing on does not change it", m.presets[0].build == was)
	m.rename_preset(0, "  Fire  ")
	m.rename_preset(0, "   ")
	want.call("it has a name", m.presets[0].name == "Fire")
	m.break_item("#1")
	m.gear = {"belt": "#2", "weapon": "longbow"}
	want.call("a broken item is named", m.missing(0) == ["belt"])
	m.use_preset(0)
	want.call("and what is worn there stays", m.gear == {"helmet": "glass", "belt": "#2"} and m.in_use(0))
	while m.save_preset() >= 0:
		pass
	var names: Array = m.presets.map(func(p): return p.name)
	want.call("there is an end, and each has a name of its own", m.presets.size() == Main.PRESETS and names.all(func(n): return names.count(n) == 1))
	m.delete_preset(0)
	want.call("one can be deleted", m.presets.size() == Main.PRESETS - 1 and not "Fire" in m.presets.map(func(p): return p.name))
	var good: Dictionary = m.presets[0].duplicate(true)
	for bad in [null, 5, {}, [5, null, {}], [{"name": 3, "hero": "sage", "build": {}, "gear": {}}], [{"name": "a", "hero": "nobody", "build": {}, "gear": {}}], [{"name": "a", "hero": "sage", "build": {}, "gear": []}]]:
		want.call("a broken one is left out", m._sound_presets(bad).is_empty())
	want.call("a good one stays", m._sound_presets([{}, good]) == [good])
	# Every hero, with the build it starts with and with an empty one.
	m.presets = []
	for id in Data.HEROES:
		m.hero = id
		m.gear = {}
		want.call("a hero can be saved: " + id, m.save_preset() >= 0 and m.in_use(m.presets.size() - 1))
	# Progress from before there were saved builds.
	var old: Dictionary = m.progress().duplicate(true)
	old.erase("presets")
	m.load_progress(old)
	want.call("old progress has none", m.presets == [] and m.xp == 60000 and Main.Code.read(Main.Code.write(old))[1] == "")
	m.audio.free()
	m.free()

## A progress code gives back everything, survives a chat app, and says so when it is broken.
func _check_code() -> void:
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: progress code: ", what)
	var luck := RandomNumberGenerator.new()
	luck.seed = 4
	var a = Main.new()
	a.saving = false
	a.beaten = {"graveyard": 12, "abbey": 3, "village": 2}
	a.map_id = "abbey"
	a.hero = "witch"
	a.xp = 48000
	a.owned = ["glass", "bonecrown", "longbow"]
	a.ranks = {"glass": 3}
	a.dust = 77
	a.next_item = 121
	for i in Loot.BAG:
		a.bag["#%d" % (i + 1)] = Loot.roll(luck, 1 + i % 20, 0.0)
	a.gear = {"weapon": "longbow", "helmet": "glass"}
	a.skill_xp = {"cleave": 5000}
	a._complete()
	a.save_preset()
	var text: String = Main.Code.write(a.progress())
	print("CODE with a full bag has %d letters" % text.length())
	var broken := ""
	for i in range(0, text.length(), 76):
		broken += text.substr(i, 76) + "\n"
	for form in [text, "my save: " + text + "\nsee you", broken]:
		var got: Array = Main.Code.read(form)
		want.call("is found in a message", got[1] == "")
		var b = Main.new()
		b.saving = false
		if got[1] == "":
			b.load_progress(got[0])
			want.call("gives back the same progress", b.progress() == a.progress())
		b.free()
	for bad in ["", "hello", text.left(text.length() - 9), text.replace("TOLL1", "TOLL9"), text.left(40) + ("A" if text[40] != "A" else "B") + text.substr(41), Main.Code.write({"xp": 5}), Main.Code.write({})]:
		var got: Array = Main.Code.read(bad)
		want.call("a broken one is refused: " + bad.left(20), got[0].is_empty() and got[1] != "")
	a.free()

## Every skill, support, passive and item takes part in a short fight, horde and boss.
func _use_everything() -> void:
	var mains: Array = Data.mains().keys()
	var moves: Array = Data.MOVES.duplicate()
	var others: Array = Data.SKILLS.keys().filter(func(id): return not id in moves)
	var supports: Array = Data.SUPPORTS.keys()
	var passives: Array = Data.PASSIVES.keys()
	var used := {}
	for i in 76:
		var main: String = mains[i % mains.size()]
		# Two skills with a button and one that is cast by itself, each with other supports.
		var rest: Array = others.filter(func(id): return id != main)
		var take := func(n: int, k: int) -> Array: return range(n).map(func(q): return supports[(i * 7 + k + q) % supports.size()])
		var cast: Array = ["oncrit", "onkill", "onhurt", "onmove", "rhythm", "onstill", "auto", "onflow", "onbreak"]
		var b := {"weapon": Data.WEAPONS.keys()[i % 5], "tree": [], "passives": range(2).map(func(k): return passives[(i * 2 + k) % passives.size()]),
			"links": {"weapon": [main] + take.call(5, 0), "armor": [rest[i % rest.size()]] + take.call(5, 5).filter(func(id): return not id in cast), "helmet": [rest[(i + 20) % rest.size()], cast[i % cast.size()]] + take.call(2, 10),
				"gloves": [""], "shoes": [moves[i % moves.size()]] + take.call(3, 12)}}
		var gear: Array = Data.GEAR.keys().map(func(p):
			var fit: Array = Data.UNIQUES.keys().filter(func(id): return Data.UNIQUES[id].slot == p)
			return fit[i % fit.size()])
		# Every third fight in random items, among them each mythic power.
		var loot: Array = Data.GEAR.keys().map(func(p): return Loot.roll(dice, 1 + i % 20, 0.0, 4, p)) if i % 3 == 2 else []
		for item in loot:
			used[item.power] = true
		var sim = Sim.new(1, i + 1, Data.HEROES.keys()[i % Data.HEROES.size()], b, [] if i % 3 == 2 and i > 60 else gear, ["graveyard", "forge", "throne"][(i / 3) % 3], {}, loot, _trained(b, 1 + i % 20))
		var done := {b.links.shoes[0]: 0}
		if not Data.AURAS.has(b.links.armor[0]):
			done[b.links.armor[0]] = 0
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
				# Open the Graves needs a grave besides.
				var goal: bool = sim._best_cluster(380.0) != null and (id != "corpse" or not sim._fresh_graves(400.0).is_empty())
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
	var all: Array = mains + moves + Data.SKILLS.keys().filter(func(id): return not id in moves) + supports + passives + Data.UNIQUES.keys() + Loot.POWERS.keys()
	var left := all.filter(func(id): return not used.has(id))
	print("USED %d of %d parts, left out: %s" % [all.size() - left.size(), all.size(), left])

## What a fight looked like after some seconds, to tell two of them apart.
func _fight(sim, seconds: float) -> String:
	for n in int(60 * seconds):
		if sim.state == "levelup":
			sim.pick(0)
		if sim.state != "run":
			break
		sim.hp = maxf(sim.hp, sim.cap() * 0.3)
		if n % 90 == 0:
			for id in sim.cooldown.keys():
				sim.use(id)
		sim.sounds.clear()
		sim.step(1.0 / 60.0, Vector2.from_angle(n / 150.0) if n % 200 < 150 else Vector2.ZERO)
	var life := 0.0
	for e in sim.enemies:
		life += e.hp
	return "%d %d %.3f %.3f %.3f" % [sim.kills, sim.enemies.size(), life, sim.hp, sim.pos.x]

## Every form of every main skill has a text and changes the fight. Against weak enemies more damage shows nothing, and
## against strong ones what happens at a kill is rare, so one of two fights has to differ.
func _check_forms() -> void:
	var same := []
	var bare := {}
	for id in Data.mains():
		if not Forms.ALL.has(id):
			printerr("SCRIPT ERROR: no forms for ", id)
			continue
		for map_level in [4, 12]:
			bare[map_level] = _with_form(id, {}, map_level)
			if not bare[map_level].ends_with(" 22"):
				printerr("SCRIPT ERROR: the fight of %s ended early: %s" % [id, bare[map_level]])
		for step in 2:
			for i in 2:
				var form: Array = Forms.ALL[id][step][i]
				if form[0].contains("—") or not Forms.text(id, form[1]).ends_with("."):
					printerr("SCRIPT ERROR: text of ", form)
				if [4, 12].all(func(n): return _with_form(id, form[1], n) == bare[n]):
					same.append("%s/%s" % [id, form[0]])
	if not same.is_empty():
		printerr("SCRIPT ERROR: forms that change nothing: ", same)
	print("FORMS %d skills" % Forms.ALL.size())
	var chosen: Dictionary = Forms.numbers("cleave", 20, [1, 0])
	if chosen.get("dmg") != 0.35 or not chosen.has("bleed") or Forms.numbers("cleave", 9, [0, 0]) != {} or Forms.numbers("cleave", 10, [0, 0]) != {"area": 0.25}:
		printerr("SCRIPT ERROR: forms open at the wrong level ", chosen)

## A fight of a hero who cannot fall, with the seconds it took at the end.
func _with_form(id: String, form: Dictionary, map_level: int) -> String:
	var b := {"weapon": "sword", "tree": [], "passives": [], "links": _links({"weapon": [id], "shoes": ["dash"]})}
	var sim = Sim.new(map_level, 5, "reaver", b, [], "graveyard", {}, [], {id: 20})
	sim.form = form
	sim.max_hp = 1000000.0
	sim.hp = sim.max_hp
	return _fight(sim, 22.0) + " %d" % roundi(sim.time)

## Each keystone and each bonus of the tree can be read and survives a fight. What changes nothing here is listed.
func _check_keystones() -> void:
	var same := []
	var b := {"weapon": "sword", "tree": [], "passives": [], "links": {"weapon": ["barrage", "openveins"], "armor": ["meteor", "oncrit"], "helmet": ["skeletons"], "gloves": ["v_phys"], "shoes": ["dash"]}}
	# Often critical, with a soul shield and some healing, so each keystone finds something to change.
	var help := [{"lines": [["crit", 0, 0.3], ["shield", 0, 30.0], ["regen", 0, 1.0]]}]
	var bare := _fight(Sim.new(9, 5, "reaver", b, [], "graveyard", {}, help), 20.0)
	var count := 0
	for id in Passives.nodes:
		if Passives.keystones([id]).is_empty():
			continue
		count += 1
		var with: Dictionary = b.duplicate(true)
		with.tree = [id]
		if _fight(Sim.new(9, 5, "reaver", with, [], "graveyard", {}, help), 20.0) == bare:
			same.append(Passives.keystones([id])[0])
	print("TREE %d stones, %d keystones" % [Passives.nodes.size(), count])
	if not same.is_empty():
		printerr("SCRIPT ERROR: keystones that change nothing: ", same)

## Everything that can be worn and seen has a shape. tests/figures.gd puts all of them on.
func _check_outfits() -> void:
	for id in Data.UNIQUES:
		if Outfit.UNIQUES.has(id) != (not Data.UNIQUES[id].slot in ["ring", "earring"]):
			printerr("SCRIPT ERROR: no look for ", id)
	for id in Loot.BASES:
		if Outfit.BASES.has(id) != (not Loot.BASES[id].slot in ["ring", "earring", "weapon"]):
			printerr("SCRIPT ERROR: no look for ", id)

## Auras lock life, the soul shield takes hits first, and Hollow Vessel lives on its shield alone.
func _check_auras() -> void:
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: auras: ", what)
	var make := func(rows: Dictionary, tree: Array, gear: Array, hero := "sage"):
		return Sim.new(1, 5, hero, {"links": _links(rows), "tree": tree, "passives": ["vigor", "stone"]}, gear)
	var plain = make.call({"weapon": ["fireball"]}, [], [])
	var sim = make.call({"weapon": ["fireball"], "armor": ["v_fire"], "helmet": ["v_haste"], "gloves": ["v_stone"], "shoes": ["h_lead", "bloodwick"]}, [], [])
	want.call("spirit is enough for two, and a third on Blood Wick locks HP", sim.lit.keys() == ["v_fire", "v_haste", "h_lead"] and is_equal_approx(sim.hp_lock, 0.15))
	sim = make.call({"weapon": ["fireball"], "armor": ["v_fire"], "helmet": ["v_haste"]}, [], [])
	want.call("spirit leaves the HP alone", sim.hp == sim.max_hp and sim.lit.size() == 2)
	# From here on all auras lock HP.
	sim = make.call({"weapon": ["fireball"], "armor": ["v_fire", "heavy", "oncrit", "wider"], "helmet": ["v_haste"], "gloves": ["v_stone"], "shoes": ["dash"]}, ["0y"], [])
	want.call("three of them lock 65%", is_equal_approx(sim.hp_lock, 0.65) and sim.hp == roundf(sim.max_hp * 0.35) and sim.low())
	want.call("they have no button and take no other support", sim.skills == ["dash"] and sim.owner("v_fire").supports.is_empty())
	want.call("a vigil helps its element", is_equal_approx(sim.power(1.0, ["fire"]), plain.power(1.0, ["fire"]) * 1.22) and is_equal_approx(sim.power(1.0, ["cold"]), plain.power(1.0, ["cold"])))
	sim.heal(500.0)
	want.call("healing stops at the lock", sim.hp == sim.cap())
	sim = make.call({"weapon": ["fireball"], "armor": ["v_fire"], "helmet": ["v_haste"], "gloves": ["v_eye"], "shoes": ["v_phys"]}, ["0y"], [])
	want.call("the fourth finds too little life", sim.lit.size() == 3 and not sim.lit.has("v_phys") and sim.hp >= 1.0)
	sim = make.call({"weapon": ["fireball"], "armor": ["v_fire", "thrift"], "helmet": ["v_cold", "devotion"]}, ["0y"], ["chalice"])
	want.call("supports and items change the lock", is_equal_approx(sim.hp_lock, 0.25 * 0.65 * 0.8 + 0.25 * 1.4 * 0.8) and is_equal_approx(sim.lit.v_cold, 1.4))
	# The soul shield.
	sim = make.call({"weapon": ["fireball"], "armor": ["v_pale", "soulbound"]}, [], ["pall", "reliquary"])
	want.call("Soul Bound takes the same amount from the shield", sim.hp == sim.max_hp and is_equal_approx(sim.shield, roundf(70.0 + 45.0 - sim.max_hp * 0.2)))
	sim.enemies.clear()
	sim.invuln = 0.0
	sim.stone_next = 99.0
	var before: float = sim.shield
	sim.hurt_player(10.0)
	want.call("it takes the hit", sim.hp == sim.max_hp and sim.shield < before)
	for i in 60 * 7:
		sim.enemies.clear()
		sim.shots.clear()
		if sim.state == "run":
			sim.step(1.0 / 60.0, Vector2.ZERO)
	want.call("it refills", sim.shield == sim.shield_cap())
	want.call("no shield, no Soul Bound", make.call({"weapon": ["fireball"], "armor": ["v_fire", "soulbound"]}, [], []).lit.is_empty())
	# Hollow Vessel.
	var path := ["4a", "4c", "4h", "4w1", "4w2", "4w3", "4v1", "4vn", "4z"]
	want.call("the way to Hollow Vessel is whole", Passives.valid(path, 4))
	want.call("and the one to Blood Wax", Passives.valid(["0a", "0c", "0h", "0w1", "0w4", "0w3", "0v2", "0y"], 0))
	sim = make.call({"weapon": ["fireball"], "armor": ["v_fire"]}, path, [])
	want.call("spirit spares the shield", sim.lit.has("v_fire") and sim.shield == sim.max_shield)
	sim = make.call({"weapon": ["fireball", "tax"], "armor": ["v_fire", "bloodwick"], "helmet": ["offering"], "gloves": ["c_iron"], "shoes": ["dash"]}, path, [])
	want.call("one HP and a shield", sim.max_hp == 1.0 and sim.hp == 1.0 and sim.shield > 60.0 and sim.soul_lock > 0.0 and sim.hp_lock == 0.0 and not sim.low())
	before = sim.shield
	want.call("Blood Offering takes the shield", sim.use("offering") and sim.hp == 1.0 and sim.shield < before)
	before = sim.shield
	want.call("a shout fills it", sim.use("c_iron") and sim.shield > before and sim.iron_t > 0.0)
	want.call("upgrades fit", not "vital" in sim._pool() and "vessel" in sim._pool() and not "vessel" in plain._pool())
	sim.invuln = 0.0
	sim.stone_next = 99.0
	sim.shield = 0.0
	sim.hurt_player(5.0)
	sim.step(1.0 / 60.0, Vector2.ZERO)
	want.call("without it the first hit kills", sim.state == "dead")
	# Hexes reach as far as their ring and no farther.
	sim = make.call({"weapon": ["fireball"], "armor": ["h_reap", "wider"]}, [], [])
	var e = sim._enemy(sim.HUSK, sim.pos + Vector2(100, 0))
	e.pos = sim.pos + Vector2(300, 0)
	var inside: float = sim._hex("h_reap", e)
	e.pos = sim.pos + Vector2(320, 0)
	want.call("a hex has an edge", is_equal_approx(sim.hexes.h_reap, 230.0 * 1.35) and inside > 0.0 and sim._hex("h_reap", e) == 0.0)
	e.pos = sim.pos + Vector2(100, 0)
	e.max_hp = 1000.0
	e.hp = 115.0
	sim._hurt(e, 0.01, Vector2.ZERO)
	want.call("the reaper takes the weak", e.hp <= 0.0)
	# A menu that shows something else than the run would lie.
	var m = Main.new()
	m.saving = false
	m.xp = 1000000
	m.hero = "sage"
	m.builds = {"sage": m._checked("sage", {"links": {"weapon": ["fireball"], "armor": ["v_fire", "thrift", "heavy"], "helmet": ["v_eye"], "gloves": ["v_haste"], "shoes": ["v_cold"]}, "lead": "weapon"})}
	sim = Sim.new(1, 1, "sage", m.fighting_build(), [], "graveyard", {})
	want.call("menu and run agree", m.candles().map(func(a): return [a.id, a.lock, a.lit, a.from]) == sim.auras.map(func(a): return [a.id, a.lock, a.lit, a.from]) and m.pressed().is_empty())
	m.free()
	print("AURAS checked")

## Random items: their rolls stay in bounds, survive a save, and the bench and the bag count right.
func _check_loot() -> void:
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: loot: ", what)
	var kinds := {}
	for i in 6000:
		var level: int = [1, 6, 13, 20][i % 4]
		var item: Dictionary = Loot.roll(dice, level, [0.0, 0.5, 1.0][i % 3])
		kinds[level] = kinds.get(level, [0, 0, 0, 0, 0])
		kinds[level][item.kind] += 1
		var families: Array = item.lines.map(func(l): return Loot.family(l[0]))
		var fine: bool = item.lines.size() == Loot.KINDS[item.kind].lines and families.all(func(f): return families.count(f) == 1) and item.has("power") == (item.kind == 4)
		for l in item.lines:
			var row: Dictionary = Loot.MODS[Loot.family(l[0])]
			fine = fine and l[1] <= Loot.best_tier(level) and l[2] > 0.0 and l[2] <= row.v[l[1]] + 0.0051 and (row.at.is_empty() or Loot.slot_of(item) in row.at)
		if not fine or not Loot.sound(str_to_var(var_to_str(item))) or Loot.name_of(item) == "" or Loot.line_text(item.lines[0]).strip_edges() == "":
			printerr("SCRIPT ERROR: loot: an odd item ", item)
			break
		if i % 5 == 0:
			var at: int = i % (item.lines.size() + int(item.kind == 4))
			var was: Dictionary = item.duplicate(true)
			Loot.again(dice, item, Loot.slot_of(item), level, at)
			var same := range(item.lines.size()).filter(func(k): return k != at and item.lines[k] != was.lines[k]).is_empty()
			want.call("a new roll leaves the other lines alone", same and item.lines.size() == was.lines.size() and Loot.sound(item) and (at < item.lines.size() or item.power != was.power))
	print("LOOT kinds by map level ", kinds)
	want.call("better maps give better items", kinds[20][3] + kinds[20][4] > kinds[1][3] + kinds[1][4])
	for bad in [null, {}, {"base": "gone", "kind": 1, "level": 1, "lines": []}, {"base": "blade", "kind": 9, "level": 1, "lines": []}, {"base": "blade", "kind": 4, "level": 1, "lines": []}, {"base": "blade", "kind": 0, "level": 1, "lines": [["gone", 0, 1.0]]}]:
		want.call("broken saves are not read", not Loot.sound(bad))
	# Items wear on the hero.
	var ring := {"base": "band", "kind": 1, "level": 5, "lines": [["hp", 1, 0.045], ["shield", 1, 10.0]]}
	var bare = Sim.new(1, 1, "reaver", {}, [], "graveyard")
	var clad = Sim.new(1, 1, "reaver", {}, [], "graveyard", {}, [ring, Loot.roll(dice, 1, 0.0, 0, "weapon")])
	want.call("modifiers count", clad.max_hp > bare.max_hp and clad.max_shield >= 10.0)
	# What falls on the ground is picked up by walking over it, and a dead hero leaves the rest behind.
	clad._leave(clad.pos + Vector2(60, 0), 1.0)
	for i in 120:
		clad.hp = clad.max_hp
		clad.step(1.0 / 60.0, Vector2.ZERO)
	want.call("an item near the hero flies to him", clad.haul.size() == 1 and clad.spoils.is_empty())
	# The bag and the bench.
	var m = Main.new()
	m.saving = false
	m.audio = Silent.new()
	m._keep([ring, Loot.roll(dice, 3, 0.0, 0, "ring"), Loot.roll(dice, 3, 0.0, 4, "helmet")])
	var ids: Array = m.found.duplicate()
	want.call("a run fills the bag", ids.size() == 3 and m.bag.size() == 3 and m.dust == 0)
	m.toggle(ids[0])
	m.toggle(ids[2])
	want.call("random items can be worn", m.gear == {"ring": ids[0], "helmet": ids[2]} and m.worn().is_empty() and m.worn_loot().size() == 2)
	m.roll_again(ids[0], 0)
	want.call("no dust, no new roll", m.bag[ids[0]].lines[0] == ["hp", 1, 0.045])
	m.break_all(0)
	want.call("breaking gives dust and spares what is worn", m.dust == 1 and m.bag.size() == 2 and not m.bag.has(ids[1]))
	m.break_item(ids[2])
	want.call("a broken item is taken off", m.dust == 61 and m.gear == {"ring": ids[0]})
	m.roll_again(ids[0], 1)
	want.call("a new roll costs dust", m.dust == 56 and m.bag[ids[0]].lines.size() == 2)
	m.owned = ["signet"]
	m._adorn("signet")
	want.call("a unique item gets one random line", m.extras.signet.lines.size() == 1)
	m.ranks = {"signet": 3}
	m._adorn("signet")
	want.call("and a second one at rank 3", m.extras.signet.lines.size() == 2)
	m.auto_break[0] = true
	m._keep([Loot.roll(dice, 1, 0.0, 0), Loot.roll(dice, 1, 0.0, 1)])
	want.call("a rarity can break at once", m.found.size() == 1 and m.found_dust == 1)
	for i in 4:
		m._keep(range(40).map(func(_i): return Loot.roll(dice, 1, 0.0, 1)))
	want.call("a full bag turns the rest to dust", m.bag.size() == Loot.BAG and m.found_dust > 0)
	m.audio.free()
	m.free()
	# A legendary item is worth more than its lines, and whole levels stay whole.
	var good := {"base": "band", "kind": 3, "level": 12, "lines": [["dmg", 3, 0.06], ["lvl_weapon", 3, 1.0]]}
	want.call("legendary lines are stronger", is_equal_approx(Loot.mods(good).dmg, 0.096) and Loot.mods(good).lvl_weapon == 1.0 and Loot.line_text(good.lines[0], 3) != Loot.line_text(good.lines[0]))
	# How often unique items come: about one in two won runs, not two in each.
	var sum := {}
	for level in [1, 11, 20]:
		var twice: int = 2 if level > 10 else 1
		sum[level] = twice * Main.find_chance("mini", "forge", level) + twice * Main.find_chance("elite", "forge", level) + Main.find_chance("boss", "forge", level)
	print("UNIQUES for each won run ", sum)
	want.call("unique items are rare", sum[1] > 0.4 and sum[1] < 0.6 and sum[20] < 1.1)
	print("LOOT checked")

## Elites: each power does something to the fight, and the Belt of Borrowed Names takes it over.
func _check_elites() -> void:
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: elites: ", what)
	for id in Data.ELITES:
		var row: Dictionary = Data.ELITES[id]
		want.call(id + " lends something", not row.gain.is_empty() or row.has("text"))
		for k in row.gain:
			want.call(id + " can be read", Passives.describe({k: row.gain[k]}) != "")
		var sim = Sim.new(1, 3, "reaver", {}, ["names"], "graveyard")
		sim.main_on = false
		var e = sim._enemy(sim.HUSK, sim.pos + Vector2(170, 0))
		var other = sim._enemy(sim.HUSK, sim.pos + Vector2(230, 0))
		e.elite = id
		e.hp = 500.0
		e.max_hp = 1000.0
		other.hp = 500.0
		sim._enemies(1.0 / 60.0)
		sim.cur = null
		sim.crit = false
		match id:
			"warding": want.call("warding shields its neighbours, not itself", sim._led(other, sim.warders) and not sim._led(e, sim.warders))
			"driving": want.call("driving drives its neighbours", sim._led(other, sim.drivers))
		if id in ["icy", "stormlit", "fiery", "foul", "calling", "mending"]:
			var before := [sim.telegraphs.size(), sim.shots.size(), sim.pools.size(), sim.enemies.size()]
			for i in 120:
				sim.hp = sim.max_hp
				sim._enemies(1.0 / 60.0)
			var after := [sim.telegraphs.size(), sim.shots.size(), sim.pools.size(), sim.enemies.size()]
			want.call(id + " acts", before != after or e.hp > 500.0)
		# Slain, it lends its power for a while.
		var bare: Dictionary = {}
		for k in row.gain:
			bare[k] = sim.m(k)
		sim._hurt(e, 99999.0, Vector2.ZERO, true)
		want.call(id + " is taken", sim.lent.has(id) and row.gain.keys().all(func(k): return is_equal_approx(sim.m(k), bare[k] + row.gain[k])))
		if id == "calling":
			want.call("calling raises three", sim.minions.size() == 3)
		sim._borrow(sim.LENT + 1.0)
		want.call(id + " runs out", sim.lent.is_empty() and row.gain.keys().all(func(k): return is_equal_approx(sim.m(k), bare[k])))
	var late = Sim.new(11, 3, "reaver", {}, [], "graveyard")
	var two = late._enemy(late.HUSK, late.pos + Vector2(300, 0))
	late._make_elite(two)
	want.call("later elites have two different powers", two.elite != "" and two.also != "" and two.elite != two.also)
	# A skeleton of the Gravebinder takes a hit, then he has to wait.
	var grave = Sim.new(1, 3, "binder", {}, [], "graveyard")
	grave.minions.clear()
	grave._raise("skeleton", grave.pos, 9.0)
	grave._raise("skeleton", grave.pos, 5.0)
	var life: float = grave.hp
	grave.hurt_player(10.0)
	want.call("a skeleton takes the hit", grave.hp == life and grave.minions[1].t == 0.0 and grave.minions[0].t > 0.0)
	grave.invuln = 0.0
	grave.hurt_player(10.0)
	want.call("but not the next one", grave.hp < life)
	print("ELITES checked")

## Levels of skills and supports, and the supports that change numbers of a whole build.
func _check_levels() -> void:
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: levels: ", what)
	var hit := func(rows: Dictionary, levels: Dictionary, loot := []) -> float:
		var sim = Sim.new(1, 5, "sniper", {"links": _links(rows), "passives": ["vigor", "stone"]}, [], "graveyard", {}, loot, levels)
		sim.cur = sim.lead
		return sim.power(1.0, ["skill", "fire"])
	var one: float = hit.call({"weapon": ["fireball", "wider"]}, {})
	want.call("level 11 deals a quarter more", is_equal_approx(hit.call({"weapon": ["fireball", "wider"]}, {"fireball": 11}), one * 1.25))
	want.call("a support gives numbers of its own", is_equal_approx(hit.call({"weapon": ["fireball", "wider"]}, {"wider": 11}), one * 1.05))
	want.call("Old Master adds four levels", is_equal_approx(hit.call({"weapon": ["fireball", "mentor"]}, {}), one * 1.1))
	want.call("an item adds levels to its piece", is_equal_approx(hit.call({"weapon": ["fireball", "wider"]}, {}, [{"level": 9, "lines": [["lvl_weapon", 2, 1.0], ["lvl_helmet", 2, 1.0]]}]), one * 1.025))
	var locks := func(rows: Dictionary, levels := {}) -> Array:
		return Sim.new(1, 5, "sage", {"links": _links(rows)}, [], "graveyard", {}, [], levels).auras.map(func(a): return [a.id, a.lock, a.lit])
	var base := {"weapon": ["fireball"], "shoes": ["dash"]}
	var plain: Array = locks.call(base.merged({"armor": ["v_fire", "heavy"], "helmet": ["v_haste"]}))
	var lamp: Array = locks.call(base.merged({"armor": ["v_fire", "lamplight"], "helmet": ["v_haste"]}))
	var high: Array = locks.call(base.merged({"armor": ["v_fire", "lamplight"], "helmet": ["v_haste"]}), {"lamplight": 20})
	want.call("Lamplight locks less, and less again with levels %s %s %s" % [plain, lamp, high], high[0][1] < lamp[0][1] and lamp[0][1] < plain[0][1] and lamp[1] == plain[1])
	var vow: Array = locks.call(base.merged({"armor": ["v_fire", "vow"], "helmet": ["v_haste"]}))
	want.call("Lone Vow is free and alone", vow[0][1] == 0.0 and vow[0][2] and not vow[1][2])
	# Held in Reserve: twice at once, then a rest.
	var sim = Sim.new(1, 5, "sage", {"links": _links({"weapon": ["fireball"], "shoes": ["dash", "reserve"]})}, [])
	var uses := [0, 0]
	for i in 60 * 3:
		if sim.state == "levelup":
			sim.pick(0)
		sim.hp = sim.max_hp
		if sim.use("dash"):
			uses[int(i > 60)] += 1
		sim.step(1.0 / 60.0, Vector2.ZERO)
	want.call("a reserve gives a second use at once %s" % [uses], uses[0] == 2)
	# XP: what lags behind learns faster, and a level never falls.
	var m = Main.new()
	m.saving = false
	m.xp = 0
	m.hero = "sage"
	m.builds = {"sage": m._checked("sage", {"links": _links({"weapon": ["fireball", "wider"], "shoes": ["blink"]}), "lead": "weapon"})}
	m.train(1000)
	want.call("a run raises what is worn", m.skill_level("fireball") == 3 and m.skill_level("blink") == 3 and m.skill_level("nova") == 1 and m.raised.size() == 3)
	m.skill_xp.fireball = 60000
	want.call("20 is the end", m.skill_level("fireball") == 20)
	var had: int = m.skill_xp.blink
	m.train(100)
	want.call("those behind learn up to six times as fast", m.skill_xp.blink == had + 600)
	want.call("levels are the same for the next hero", m.skill_levels().fireball == 20)
	m.free()
	print("LEVELS checked")

## Every modifier on a map item changes a fight, and a run with none stays identical.
func _check_map_mods() -> void:
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: map mods: ", what)
	for id in Data.MAP_MODS:
		var md: Dictionary = Data.MAP_MODS[id]
		want.call(id + " has text and find bonus", md.text != "" and md.find > 0.0)
	# Same seed without modifiers behaves identically.
	var a = Sim.new(1, 9, "reaver", {}, [], "graveyard")
	var b = Sim.new(1, 9, "reaver", {}, [], "graveyard", {}, [], {}, [])
	for i in 60:
		a.step(1.0 / 60.0, Vector2.RIGHT)
		b.step(1.0 / 60.0, Vector2.RIGHT)
	want.call("empty map_mods matches plain run", a.pos == b.pos and a.hp == b.hp and a.kills == b.kills)
	# Parched halves healing.
	var p0 = Sim.new(1, 3, "reaver", {}, [], "graveyard")
	var p1 = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["parched"])
	p0.hp = 50.0
	p1.hp = 50.0
	p0.heal(40.0)
	p1.heal(40.0)
	want.call("parched halves healing", is_equal_approx(p0.hp - 50.0, (p1.hp - 50.0) * 2.0))
	# Cruel raises incoming damage by 25%.
	var c0 = Sim.new(1, 3, "reaver", {}, [], "graveyard")
	var c1 = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["cruel"])
	c0.hurt_player(20.0)
	c1.hurt_player(20.0)
	want.call("cruel raises incoming damage", (c1.max_hp - c1.hp) > (c0.max_hp - c0.hp) * 1.2)
	# Armored lowers damage dealt to enemies by 20%.
	var ar0 = Sim.new(1, 3, "reaver", {}, [], "graveyard")
	var ar1 = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["armored"])
	var e0 = ar0._enemy(ar0.HUSK, ar0.pos + Vector2(80, 0))
	var e1 = ar1._enemy(ar1.HUSK, ar1.pos + Vector2(80, 0))
	e0.hp = 200.0
	e1.hp = 200.0
	ar0._hurt(e0, 50.0, Vector2.ZERO, true)
	ar1._hurt(e1, 50.0, Vector2.ZERO, true)
	want.call("armored lowers enemy damage taken", is_equal_approx(200.0 - e1.hp, 40.0) and is_equal_approx(200.0 - e0.hp, 50.0))
	# Empowered adds another elite power up to three.
	var em = Sim.new(11, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["empowered"])
	var em_e = em._enemy(em.HUSK, em.pos + Vector2(120, 0))
	em._make_elite(em_e)
	want.call("empowered adds a third power", em_e.elite != "" and em_e.also != "" and em_e.third != "" and em_e.third != em_e.elite and em_e.third != em_e.also)
	# Blighted drops foul water every 4th kill.
	var bl = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["blighted"])
	for i in 4:
		var be = bl._enemy(bl.HUSK, bl.pos + Vector2(80, 0))
		bl._hurt(be, 9999.0, Vector2.ZERO, true)
	want.call("blighted leaves foul water", bl.pools.size() >= 1)
	# Volatile dead spawns a red warning every 8th kill.
	var vo = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["volatile_dead"])
	for i in 8:
		var ve = vo._enemy(vo.HUSK, vo.pos + Vector2(80, 0))
		vo._hurt(ve, 9999.0, Vector2.ZERO, true)
	want.call("volatile_dead spawns a blast warning", vo.telegraphs.size() >= 1)
	# Swarming raises spawn progress faster.
	var sw0 = Sim.new(1, 3, "reaver", {}, [], "graveyard")
	var sw1 = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["swarming"])
	sw0._spawn(0.5)
	sw1._spawn(0.5)
	want.call("swarming spawns faster", sw1.spawn_acc > sw0.spawn_acc * 1.3)
	# Hasted moves enemies faster.
	var ha0 = Sim.new(1, 3, "reaver", {}, [], "graveyard")
	var ha1 = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["hasted"])
	var he0 = ha0._enemy(ha0.HUSK, ha0.pos + Vector2(200, 0))
	var he1 = ha1._enemy(ha1.HUSK, ha1.pos + Vector2(200, 0))
	ha0._enemies(0.1)
	ha1._enemies(0.1)
	want.call("hasted moves enemies faster", he1.pos.distance_to(ha1.pos) < he0.pos.distance_to(ha0.pos))
	# Wealthy raises miniboss HP by 40% and drops an extra item.
	var w0 = Sim.new(1, 3, "reaver", {}, [], "graveyard")
	var w1 = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["wealthy"])
	w0._chief_comes(Data.CHIEFS.graveyard[0], false, w0.pos + Vector2(200, 0))
	w1._chief_comes(Data.CHIEFS.graveyard[0], false, w1.pos + Vector2(200, 0))
	want.call("wealthy raises miniboss hp", is_equal_approx(w1.enemies[0].max_hp, w0.enemies[0].max_hp * 1.4))
	w1._chief_falls(w1.enemies[0])
	want.call("wealthy drops an extra item", w1.spoils.size() == 1)
	# Trial plus adds a trial gate.
	var tp0 = Sim.new(1, 3, "reaver", {}, [], "graveyard")
	var tp1 = Sim.new(1, 3, "reaver", {}, [], "graveyard", {}, [], {}, ["trial_plus"])
	want.call("trial_plus adds another trial gate", tp1.Trials.gates(0, 1, false, 1).size() > tp0.Trials.gates(0, 1, false, 0).size())
	# A worst-case 4-mod map run steps cleanly.
	var worst = Sim.new(1, 7, "reaver", {}, [], "graveyard", {}, [], {}, ["swarming", "parched", "cruel", "armored"])
	worst.main_on = true
	for i in 180:
		worst.step(1.0 / 60.0, Vector2.RIGHT)
	want.call("worst-case 4-mod map steps without error", worst.state in ["run", "levelup", "dead", "won"])
	# Reroll and find bonus helpers.
	var m = Main.new()
	m.audio = Silent.new()
	m.saving = false
	m.dust = 20
	m.maps_bag["m1"] = {"map": "graveyard", "level": 2, "kind": 4, "mods": ["swarming", "parched", "cruel", "armored"]}
	want.call("map_find sums modifier bonuses", is_equal_approx(Data.map_find(m.maps_bag.m1.mods), 1.15))
	want.call("find_chance applies map bonus", Main.find_chance("boss", "graveyard", 1, 1.0) > Main.find_chance("boss", "graveyard", 1, 0.0) * 1.9)
	want.call("reroll_map spends dust and stays valid", m.reroll_map("m1") and m.dust == 15 and Data.map_sound(m.maps_bag.m1))
	m.free()
	print("MAP MODS checked")

## The Atlas map tree validates connected paths, awards points per beaten map, and applies bonuses.
func _check_atlas_tree() -> void:
	var AtlasScript = preload("res://scripts/atlas.gd")
	var want := func(what: String, ok: bool) -> void:
		if not ok:
			printerr("SCRIPT ERROR: atlas tree: ", what)
	want.call("empty tree is valid", AtlasScript.valid([]))
	want.call("root alone is valid", AtlasScript.valid(["root"]))
	want.call("disconnected node is rejected", not AtlasScript.valid(["h1"]))
	want.call("connected branch is valid", AtlasScript.valid(["root", "h1", "h2", "h4"]))
	want.call("removing bridge invalidates branch", not AtlasScript.valid(["root", "h2"]))
	want.call("cardinal branch connects to root", AtlasScript.valid(["root", "c1", "c2"]))
	want.call("cardinal notable needs its small stone", not AtlasScript.valid(["root", "c2"]))
	var m = Main.new()
	m.audio = Silent.new()
	m.saving = false
	m.beaten = {"graveyard": 2, "abbey": 1, "crypt": 1}
	want.call("one point per beaten map", m.atlas_points() == 3)
	want.call("cannot take h1 before root", not m.toggle_atlas("h1"))
	want.call("can take root", m.toggle_atlas("root"))
	want.call("can take h1 after root", m.toggle_atlas("h1"))
	want.call("cannot remove root while h1 taken", not m.toggle_atlas("root"))
	want.call("can take l1", m.toggle_atlas("l1"))
	want.call("cannot exceed points", not m.toggle_atlas("s1"))
	var am: Dictionary = m.atlas_mods()
	want.call("atlas bonuses sum properly", is_equal_approx(am.get("find", 0.0), 0.2) and is_equal_approx(am.get("spawn", 0.0), 0.15))
	want.call("mod_bonus lifts map_find", Data.map_find(["parched"], {"mod_bonus": 0.25}) > Data.map_find(["parched"]))
	m.clear_atlas()
	want.call("clear_atlas empties tree", m.atlas_tree.is_empty())
	m.free()
	print("ATLAS TREE checked")

## Three ways to live beside the plain one: locked down to little HP, a soul shield, and Hollow Vessel.
## All wear nine items of the same rank, so only the way of living differs. Each way runs in its own process.
func _compare_lives(way: String) -> void:
	var low := ["0a", "0b", "0n", "0d", "0o1", "0o3", "0on", "0q"]
	var pale := ["4a", "4c", "4h", "4w1", "4w2", "4w3", "4v1", "4v2", "4vn"]
	var w: Array = {
		"plain-reaver": ["reaver", {}, [], []],
		"low-reaver": ["reaver", {"armor": ["v_phys", "bloodwick", "lastlight"], "helmet": ["h_frail"], "gloves": ["v_haste", "bloodwick"]}, low, ["lastblood", "locket"]],
		"plain-sage": ["sage", {}, [], []],
		"shield-sage": ["sage", {"armor": ["v_pale"], "gloves": ["v_fire", "thrift"]}, pale, ["pall", "reliquary"]],
		"hollow-sage": ["sage", {"armor": ["v_pale"], "gloves": ["v_stone"]}, pale + ["4z"], ["pall", "reliquary"]],
	}[way]
	var worn := {"weapon": "harvest" if w[0] == "reaver" else "bough", "helmet": "hood", "armor": "shroud", "gloves": "grip", "belt": "lantern", "shoes": "runaway", "ring": "signet", "earring": "molar", "necklace": "breath"}
	for id in w[3]:
		worn[Data.UNIQUES[id].slot] = id
	var h: Dictionary = Data.HEROES[w[0]]
	for map_level in [1, 5, 11]:
		var wins := 0
		var times := 0.0
		for n in range(1, 11):
			var b: Dictionary = h.build.duplicate(true)
			for place in w[1]:
				b.links[place] = w[1][place]
			b.tree = w[2].duplicate()
			while b.tree.size() < {1: 10, 5: 14, 11: 36}[map_level]:
				var open: Array = Passives.nodes.keys().filter(func(id): return Passives.nodes[id].kind != "keystone" and Passives.can_take(b.tree, h.sector, id))
				b.tree.append(open[dice.randi() % open.size()])
			var gear: Array = worn.values() if map_level > 1 else []
			var ranks := {}
			for id in gear:
				ranks[id] = 1 + map_level / 5
			var sim = Sim.new(map_level, n, w[0], b, gear, "graveyard", ranks)
			var steps := 0
			while sim.state in ["run", "levelup"] and steps < 60 * 720:
				Bot.play(sim, 1.0 / 60.0)
				steps += 1
			wins += int(sim.state == "won")
			times += sim.time / 10.0
		print("LIFE %-12s level %-2d won %d of 10, %.0f s on average" % [way, map_level, wins, times])

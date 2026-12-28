extends RefCounted
## Plays roughly like a cautious person so balance can be measured without a phone.

static func play(sim, dt: float) -> void:
	if sim.state == "levelup":
		sim.pick(sim.rng.randi_range(0, sim.choices.size() - 1))
		return
	var away := Vector2.ZERO
	var crowd := 0
	for e in sim.enemies:
		var d: Vector2 = sim.pos - e.pos
		var l := maxf(d.length(), 1.0)
		if l < 190.0:
			crowd += 1
			away += d / l * (190.0 - l) / 60.0
	for s in sim.shots:
		var d: Vector2 = sim.pos - s.pos
		if d.length() < 110.0:
			var side: Vector2 = s.v.normalized().orthogonal()
			away += side * signf(side.dot(d) + 0.01) * 2.5
	var danger := false
	for e in sim.enemies:
		var d: Vector2 = sim.pos - e.pos
		if e.lit and d.length() < sim.BOMB_R + 25.0:
			away += d.normalized() * 4.0
	for g in sim.telegraphs:
		var d: Vector2 = sim.pos - g.pos
		if g.wait <= 0.0 and d.length() < g.r + 30.0:
			away += (d.normalized() if d.length() > 1.0 else Vector2.RIGHT) * 5.0
			danger = danger or g.t < 0.35
	var home: Vector2 = -sim.pos / 900.0
	if sim.boss:
		var d: Vector2 = sim.pos - sim.boss.pos
		home = (sim.boss_center - sim.pos) / 400.0
		var keep: float = 150.0 if sim.atk.arc > 0.0 else 270.0
		home += d.normalized() * (keep - d.length()) / 50.0 + d.normalized().orthogonal() * 0.6
		if sim.boss.mode == "wind":
			var side: Vector2 = sim.boss.dir.orthogonal()
			away += side * signf(side.dot(d) + 0.01) * 6.0
			danger = danger or sim.boss.t < 0.25
	elif crowd < 4 and not sim.orbs.is_empty():
		var best = sim.orbs[0]
		for o in sim.orbs:
			if o.pos.distance_squared_to(sim.pos) < best.pos.distance_squared_to(sim.pos):
				best = o
		home += (best.pos - sim.pos).normalized()
	var move := (away + home).limit_length(1.0)
	if crowd > 9 or danger:
		sim.facing = move.normalized() if move.length() > 0.1 else sim.facing
		sim.use(sim.skills[0])
	if crowd > 4 or sim.boss:
		if not sim.skills[0] in ["dash", "roll", "blink", "leap"]:
			sim.use(sim.skills[0])
		sim.use(sim.skills[1])
		sim.use(sim.skills[2])
	sim.sounds.clear()
	sim.step(dt, move)

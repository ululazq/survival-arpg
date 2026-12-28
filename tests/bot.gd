extends RefCounted
## Plays roughly like a cautious person so balance can be measured without a phone.

static func _onward(sim) -> Vector2:
	var land = sim.land
	var n: int = land.index(sim.pos)
	if n < 0 or land.far[n] <= 0:
		return Vector2.ZERO
	for d in land.SIDES:
		var o: int = n + d.y * land.w + d.x
		if land.far[o] == land.far[n] - 1 and land._free(n, d):
			return (land.center(o) - sim.pos).normalized()
	return Vector2.ZERO

const Trials = preload("res://scripts/trials.gd")

static func play(sim, dt: float) -> void:
	if sim.state == "levelup":
		sim.pick(sim.rng.randi_range(0, sim.choices.size() - 1))
		return
	var away := Vector2.ZERO
	var crowd := 0
	for e in sim.enemies:
		if e.prop != "" or e.mourns:
			continue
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
	for p in sim.pools:
		var d: Vector2 = sim.pos - p.pos
		if d.length() < p.r + 25.0:
			away += (d.normalized() if d.length() > 1.0 else Vector2.RIGHT) * 3.0
	for e in sim.enemies:
		if e.wind > 0.0 and not e.chief.is_empty():
			var side: Vector2 = e.aim.orthogonal()
			away += side * signf(side.dot(sim.pos - e.pos) + 0.01) * 5.0
	# Walks on toward the boss while it is calm, stands and fights when it is not.
	var chief = sim.chief()
	var home := Vector2.ZERO
	# After five minutes it stops being careful, like anyone would.
	if sim.boss == null and (crowd < 7 or sim.time > 300.0) and (chief == null or chief.pos.distance_to(sim.pos) > 700.0):
		home = _onward(sim) * 0.9
		if sim.time > 300.0:
			# Breaks through the crowd.
			home *= 5.0
			away = away.limit_length(2.5)
	# Flicker Strike throws the hero back into the crowd. Whoever wants to get on stops it with its button now and then.
	if sim.main_id == "flicker" and sim.time > 200.0:
		sim.set_main(sim.boss != null or (chief != null and chief.pos.distance_to(sim.pos) < 500.0) or fmod(sim.time, 6.0) < 2.0)
	if sim.boss:
		var d: Vector2 = sim.pos - sim.boss.pos
		home = (sim.boss_center - sim.pos) / 400.0
		var keep: float = 150.0 if sim.atk.arc > 0.0 or sim.atk.range < 300.0 else 270.0
		home += d.normalized() * (keep - d.length()) / 50.0 + d.normalized().orthogonal() * 0.6
		if sim.boss.mode == "beams":
			# Walk around the Abbot ahead of the beam that follows.
			var gap: float = TAU / sim.boss.beams
			var behind: float = fposmod((d.angle() - sim.boss.beam_a) * sim.boss.turn, gap)
			home = d.normalized() * (120.0 - d.length()) / 60.0
			away -= d.normalized().orthogonal() * sim.boss.turn * (3.0 if behind < gap * 0.6 else -1.5)
		if sim.boss.mode == "drag":
			home = d.normalized() * 4.0
		var ring = null
		for w in sim.waves:
			var left: float = d.length() - w.r
			if left > -14.0 and left < 320.0 and (ring == null or left < d.length() - ring.r):
				ring = w
		if ring != null:
			# Walk along the ring to its gap, and dash if there is no time left.
			var off := angle_difference(d.angle(), ring.gap)
			if absf(off) > ring.half * 0.6:
				home = -d.normalized().orthogonal() * signf(off) * 4.0
				danger = danger or (ring.wait <= 0.0 and d.length() - ring.r < 34.0 and absf(off) > ring.half)
			else:
				home *= 0.3
		if sim.boss.mode == "wind":
			var side: Vector2 = sim.boss.dir.orthogonal()
			away += side * signf(side.dot(d) + 0.01) * 6.0
			danger = danger or sim.boss.t < 0.25
		var trial: Dictionary = sim.trial
		if not trial.is_empty() and trial.t > 0.0 and trial.kind != "bells":
			var goal: Vector2 = Trials.refuge(sim)
			home = Vector2.ZERO if goal == Vector2.INF else ((goal - sim.pos) / 25.0).limit_length(4.0)
			danger = danger and not trial.kind in ["still", "sanctuary", "lanes", "bands", "memory"]
			if trial.watch:
				home = Vector2.ZERO
				away = Vector2.ZERO
				danger = false
	elif crowd < 4 and not sim.orbs.is_empty():
		var best = sim.orbs[0]
		for o in sim.orbs:
			if o.pos.distance_squared_to(sim.pos) < best.pos.distance_squared_to(sim.pos):
				best = o
		home += (best.pos - sim.pos).normalized()
	if sim.boss == null and away.length() > 0.2 and sim.land.push(sim.pos + away.limit_length(1.0) * 60.0, sim.SIZE).distance_to(sim.pos) < 30.0:
		# With the back to a wall, slip along it.
		away += _onward(sim) * 3.0
	var move := (away + home).limit_length(1.0)
	if crowd > 9 or danger:
		sim.facing = move.normalized() if move.length() > 0.1 else sim.facing
		if not sim.skills.is_empty():
			sim.use(sim.skills[0])
	if crowd > 4 or sim.boss:
		for id in sim.skills.slice(1):
			sim.use(id)
	sim.sounds.clear()
	sim.step(dt, move)

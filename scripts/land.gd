extends RefCounted
## The ground plan of one run: where one can walk, what stands in the way, and how to get from the start to the boss.
## Rules only, nothing is drawn here. The hero starts at (0, 0). Every run gets its own plan from its seed.

const CELL := 80.0
const BOSS_CELLS := 8.2  # open circle around the boss, wider than his arena
const REACH := 20        # steps of the way to the hero that monsters know
const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var w := 0
var h := 0
var base := Vector2.ZERO       # place of the corner of cell (0, 0)
var open := PackedByteArray()  # 1 = floor
var rough := PackedByteArray() # 1 = a wall or an obstacle is close, so movement has to be checked
var seen := PackedByteArray()  # 1 = the hero has been near, for the small map
var seen_n := 0                # grows whenever something new is seen
var far := PackedInt32Array()  # steps to the boss
var longest := 1
var goal := Vector2.ZERO
var solids: Array = []         # [place, radius, prop, tall, size]
var over_void := false         # water, lava or an abyss: shots fly across, feet do not
var bucket := {}               # cell -> obstacles that reach into it
var route: Array = []          # cells from the start to the boss
var ends: Array = []           # places at the end of side ways
var lamps: Array = []          # lights beside the way to the boss
var packs: Array = []          # places where monsters wait
var cells := {}                # floor while the plan is made
var dice: RandomNumberGenerator

# The way to the hero, worked out in small portions so no frame has to wait for it.
var steps := PackedInt32Array()
var from := PackedInt32Array()
var ring: Array = []           # cells just out of sight, where new monsters come from
var next_steps := PackedInt32Array()
var next_from := PackedInt32Array()
var next_ring: Array = []
var queue := PackedInt32Array()
var head := 0
var flow_at := -1
var busy := false

func _init(plan: Dictionary, dice_: RandomNumberGenerator) -> void:
	dice = dice_
	var start := Vector2.ZERO
	match plan.shape:
		"winding": start = _winding(plan)
		"cave": start = _cave(plan)
		"halls": start = _halls(plan)
		"streets": start = _streets(plan)
		"spiral": start = _spiral(plan)
		"isles": start = _isles(plan)
		"fork": start = _fork(plan)
		"cross": start = _cross(plan)
		"rings": start = _rings(plan)
		_: start = _arena()
	_disc(start, 3.4)
	_disc(goal, BOSS_CELLS)
	_settle(start)
	over_void = plan.get("open", false)
	_place_lamps()
	_place_obstacles(plan)
	_place_packs()
	follow(Vector2.ZERO)
	while busy:
		_grow(4000)

# --- shapes, in cells --------------------------------------------------------

func _disc(c: Vector2, r: float) -> void:
	for x in range(floori(c.x - r), ceili(c.x + r) + 1):
		for y in range(floori(c.y - r), ceili(c.y + r) + 1):
			if Vector2(x, y).distance_to(c) <= r:
				cells[Vector2i(x, y)] = true

func _line(a: Vector2, b: Vector2, r: float) -> void:
	var n := maxi(1, ceili(a.distance_to(b)))
	for i in n + 1:
		_disc(a.lerp(b, float(i) / n), r)

func _rect(at: Vector2i, size: Vector2i, floor_ := true) -> void:
	for x in range(at.x, at.x + size.x):
		for y in range(at.y, at.y + size.y):
			if floor_:
				cells[Vector2i(x, y)] = true
			else:
				cells.erase(Vector2i(x, y))

func _side() -> float:
	return 1.0 if dice.randf() < 0.5 else -1.0

## One long road that swings from side to side, with a few dead ends.
func _winding(plan: Dictionary) -> Vector2:
	var p := Vector2.ZERO
	var turn := _side()
	for i in plan.get("parts", 7):
		var q := p + Vector2.from_angle(turn * dice.randf_range(0.35, 1.15)) * dice.randf_range(14.0, 19.0)
		var wide: float = plan.get("wide", 3.9) * dice.randf_range(0.85, 1.15)
		_line(p, q, wide)
		_disc(q, wide + dice.randf_range(0.8, 2.4))
		if i % 2 == 1:
			var out := q + (q - p).normalized().rotated(turn * dice.randf_range(0.9, 1.3)) * dice.randf_range(11.0, 14.0)
			_line(q, out, 2.4)
			_disc(out, 4.4)
			ends.append(out)
		p = q
		turn = -turn
	goal = p + Vector2(BOSS_CELLS + 4.0, 0)
	_line(p, goal, 2.4)
	return Vector2.ZERO

## Uneven chambers joined by narrow throats, some with a block of rock in the middle.
func _cave(plan: Dictionary) -> Vector2:
	var p := Vector2.ZERO
	var way := 0.0
	for i in plan.get("parts", 8):
		way = clampf(way + dice.randf_range(-1.2, 1.2), -1.25, 1.25)
		var q := p + Vector2.from_angle(way) * dice.randf_range(14.0, 17.5)
		_line(p, q, 2.4)
		for k in 3:
			_disc(q + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(1.5, 4.2), dice.randf_range(3.7, 5.6))
		if i % 2 == 0:
			for x in 2:
				cells.erase(Vector2i(q.round()) + Vector2i(x, 0))
				cells.erase(Vector2i(q.round()) + Vector2i(x, 1))
		elif i < plan.get("parts", 8) - 1:
			var out := q + Vector2.from_angle(way + _side() * 1.5) * dice.randf_range(12.0, 15.0)
			_line(q, out, 2.1)
			_disc(out, 4.2)
			ends.append(out)
		p = q
	goal = p + Vector2(BOSS_CELLS + 4.0, 0)
	_line(p, goal, 2.2)
	return Vector2.ZERO

## Rooms on a grid with doors between them. The way zigzags, and rooms off the way hold more.
func _halls(plan: Dictionary) -> Vector2:
	var cols: int = plan.get("cols", 4)
	var rows := 3
	var pitch := Vector2(20, 18)
	var y := dice.randi() % rows
	var way: Array = [Vector2i(0, y)]
	for x in cols:
		var to := dice.randi() % rows
		if x % 2 == 0 and to == y:
			to = (y + 1) % rows
		while y != to:
			y += signi(to - y)
			way.append(Vector2i(x, y))
		if x < cols - 1:
			way.append(Vector2i(x + 1, y))
	for i in way.size():
		_room(Vector2(way[i]) * pitch)
		if i > 0:
			_line(Vector2(way[i - 1]) * pitch, Vector2(way[i]) * pitch, 2.1)
	for x in cols:
		for r in rows:
			var room := Vector2i(x, r)
			if room in way or dice.randf() < 0.2:
				continue
			_room(Vector2(room) * pitch)
			var doors := [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)].filter(func(d): return room + d in way)
			if doors.is_empty():
				continue
			_line(Vector2(room) * pitch, Vector2(room + doors[dice.randi() % doors.size()]) * pitch, 1.8)
			ends.append(Vector2(room) * pitch)
	var last := Vector2(way[-1]) * pitch
	goal = last + Vector2(pitch.x + 3.0, 0)
	_line(last, goal, 1.8)
	return Vector2(way[0]) * pitch

func _room(c: Vector2) -> void:
	var size := Vector2i(dice.randi_range(12, 16), dice.randi_range(10, 14))
	_rect(Vector2i(c.round()) - size / 2, size)

## A wide field cut into lanes by blocks of buildings.
func _streets(plan: Dictionary) -> Vector2:
	var size := Vector2i(plan.get("long", 94), 42)
	_rect(Vector2i.ZERO, size)
	for x in range(8, size.x - 6, 11):
		for y in range(3, size.y - 4, 9):
			var at := Vector2i(x + dice.randi_range(-1, 2), y + dice.randi_range(-2, 2))
			if dice.randf() < 0.86:
				_rect(at, Vector2i(dice.randi_range(4, 7), dice.randi_range(3, 5)), false)
	# Bites out of the border, so the edge is never a straight line.
	for i in size.x / 3:
		var x := dice.randi_range(6, size.x - 6)
		var deep := dice.randi_range(1, 4)
		_rect(Vector2i(x, 0 if i % 2 == 0 else size.y - deep), Vector2i(dice.randi_range(4, 9), deep), false)
	for x in [0.25, 0.5, 0.74]:
		ends.append(Vector2(size.x * x, 2.0 if dice.randf() < 0.5 else size.y - 3.0))
		_line(ends[-1], Vector2(size.x * x, size.y * 0.5), 1.4)
	var start := Vector2(2, size.y * dice.randf_range(0.25, 0.75))
	goal = Vector2(size.x + BOSS_CELLS, size.y * dice.randf_range(0.3, 0.7))
	_line(goal, goal - Vector2(BOSS_CELLS + 5.0, 0), 2.4)
	return start

## A way that winds around the boss and ends at him in the middle.
func _spiral(plan: Dictionary) -> Vector2:
	var side := _side()
	var turns: float = plan.get("turns", 1.3)
	var n := 80
	var a0 := dice.randf() * TAU
	var last := Vector2.ZERO
	var first := Vector2.ZERO
	for i in n + 1:
		var k := float(i) / n
		var p := Vector2.from_angle(a0 + side * TAU * turns * k) * lerpf(43.0, 18.0, k)
		if i == 0:
			first = p
		else:
			_line(last, p, 3.4 + 0.9 * sin(k * 19.0))
		if i in [14, 30, 45]:
			var out := p * (1.0 + 10.0 / p.length())
			_line(p, out, 1.8)
			_disc(out, 3.4)
			ends.append(out)
		last = p
	goal = Vector2.ZERO
	_line(last, goal, 2.2)
	return first

## Islands joined by narrow bridges.
func _isles(plan: Dictionary) -> Vector2:
	var p := Vector2.ZERO
	var turn := _side()
	_disc(p, 5.0)
	for i in plan.get("parts", 7):
		var q := p + Vector2.from_angle(turn * dice.randf_range(0.2, 1.1)) * dice.randf_range(17.0, 21.0)
		_line(p, q, 1.6)
		_disc(q, dice.randf_range(5.6, 7.6))
		_disc(q + Vector2.from_angle(dice.randf() * TAU) * 3.8, 4.4)
		if i % 2 == 0:
			var out := q + (q - p).normalized().rotated(turn * 1.35) * 17.0
			_line(q, out, 1.5)
			_disc(out, 5.0)
			ends.append(out)
		p = q
		turn = -turn
	goal = p + Vector2(BOSS_CELLS + 6.0, 0)
	_line(p, goal, 1.5)
	return Vector2.ZERO

## Two roads leave the start and meet again before the boss.
func _fork(plan: Dictionary) -> Vector2:
	var wide: float = plan.get("wide", 3.4)
	var split := Vector2(12, 0)
	var meet := Vector2(88, dice.randf_range(-8.0, 8.0))
	_line(Vector2.ZERO, split, wide)
	_disc(split, 5.0)
	_disc(meet, 5.4)
	for side in [-1.0, 1.0]:
		var p := split
		for i in range(1, 7):
			var k := i / 7.0
			var q := split.lerp(meet, k) + Vector2(dice.randf_range(-2.0, 2.0), side * (sin(k * PI) * 21.0 + dice.randf_range(-2.5, 2.5)))
			_line(p, q, wide)
			if i % 2 == 0:
				_disc(q, wide + 2.0)
				var out := q + Vector2(dice.randf_range(-3.0, 3.0), side * 12.0)
				_line(q, out, 1.9)
				_disc(out, 4.0)
				ends.append(out)
			p = q
		_line(p, meet, wide)
	goal = meet + Vector2(BOSS_CELLS + 7.0, 0)
	_line(meet, goal, 2.2)
	return Vector2.ZERO

## A grand central hall with four wings: two hold side prizes, one starts, one leads to the boss.
func _cross(plan: Dictionary) -> Vector2:
	var hub := Vector2(36, 0)
	_disc(Vector2.ZERO, 4.6)
	_line(Vector2.ZERO, hub, 3.2)
	_disc(hub, 8.2)
	for side in [-1.0, 1.0]:
		var wing := hub + Vector2(dice.randf_range(-3.0, 3.0), side * dice.randf_range(24.0, 29.0))
		_line(hub, wing, 2.7)
		_disc(wing, 5.4)
		ends.append(wing)
	var mid := hub + Vector2(34.0, dice.randf_range(-5.0, 5.0))
	_line(hub, mid, 3.0)
	_disc(mid, 6.2)
	for side in [-1.0, 1.0]:
		var arm := mid + Vector2(dice.randf_range(2.0, 6.0), side * dice.randf_range(17.0, 21.0))
		_line(mid, arm, 2.2)
		_disc(arm, 4.4)
		ends.append(arm)
	goal = mid + Vector2(BOSS_CELLS + 20.0, 0)
	_line(mid, goal, 2.8)
	return Vector2.ZERO

## Concentric stone rings joined by bridges, leading from the outer rim to the boss beyond.
func _rings(plan: Dictionary) -> Vector2:
	var mid := Vector2(38, dice.randf_range(-3.0, 3.0))
	var outer := dice.randf_range(20.0, 24.0)
	var inner := dice.randf_range(10.5, 13.5)
	_disc(Vector2.ZERO, 4.8)
	for r in [outer, inner]:
		var steps := 16 if r > 15.0 else 12
		for i in steps:
			var a := TAU * i / steps
			var b := TAU * (i + 1) / steps
			_line(mid + Vector2.from_angle(a) * r, mid + Vector2.from_angle(b) * r, 2.5 if r > 15.0 else 2.2)
	var turn := dice.randf_range(-0.25, 0.25)
	for a in [0.0, PI * 0.5 + turn, PI, PI * 1.5 - turn]:
		_line(mid + Vector2.from_angle(a) * outer, mid + Vector2.from_angle(a) * inner, 2.0)
	for side in [-1.0, 1.0]:
		var alcove := mid + Vector2(dice.randf_range(-5.0, 5.0), side * (outer + dice.randf_range(9.5, 12.5)))
		_line(mid + Vector2(0, side * outer), alcove, 1.9)
		_disc(alcove, 4.4)
		ends.append(alcove)
	_line(Vector2.ZERO, mid + Vector2(-outer, 0), 2.5)
	goal = mid + Vector2(outer + BOSS_CELLS + 10.0, 0)
	_line(mid + Vector2(outer, 0), goal, 2.5)
	return Vector2.ZERO

## Only a short approach, for maps that are nothing but a duel.
func _arena() -> Vector2:
	goal = Vector2(15, 0)
	_line(Vector2.ZERO, goal, 2.2)
	return Vector2.ZERO

# --- from the drawing to a map -----------------------------------------------

func _settle(start: Vector2) -> void:
	var low := Vector2i(9999, 9999)
	var top := Vector2i(-9999, -9999)
	for c in cells:
		low = low.min(c)
		top = top.max(c)
	low -= Vector2i(2, 2)
	top += Vector2i(2, 2)
	w = top.x - low.x + 1
	h = top.y - low.y + 1
	for list in [open, rough, seen]:
		list.resize(w * h)
	base = Vector2(low) * CELL - start.round() * CELL - Vector2(CELL, CELL) * 0.5
	goal = (goal.round() - start.round()) * CELL
	ends = ends.map(func(e): return (e.round() - start.round()) * CELL)
	# Only floor that can be reached from the start counts.
	var first := Vector2i(start.round())
	var found := {first: true}
	var line: Array = [first]
	var i := 0
	while i < line.size():
		var c: Vector2i = line[i]
		i += 1
		open[(c.y - low.y) * w + c.x - low.x] = 1
		for k in 4:
			var o: Vector2i = c + SIDES[k]
			if cells.has(o) and not found.has(o):
				found[o] = true
				line.append(o)
	cells.clear()
	for n in w * h:
		if open[n] == 1:
			for d in SIDES:
				if open[n + d.y * w + d.x] == 0:
					rough[n] = 1
					break
	far = _spread(index(goal))
	longest = maxi(1, far[index(Vector2.ZERO)])
	var at := index(Vector2.ZERO)
	while far[at] > 0:
		route.append(at)
		for d in SIDES:
			var o: int = at + d.y * w + d.x
			if far[o] == far[at] - 1 and _free(at, d):
				at = o
				break
	route.append(at)

## No cutting across the corner of a wall.
func _free(at: int, d: Vector2i) -> bool:
	return d.x == 0 or d.y == 0 or (open[at + d.x] == 1 and open[at + d.y * w] == 1)

## Steps from one cell to every other one, -1 for walls.
func _spread(at: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(w * h)
	out.fill(-1)
	out[at] = 0
	var line := PackedInt32Array([at])
	var i := 0
	while i < line.size():
		var c := line[i]
		i += 1
		for d in SIDES:
			var o: int = c + d.y * w + d.x
			if open[o] == 1 and out[o] < 0 and _free(c, d):
				out[o] = out[c] + 1
				line.append(o)
	return out

## A light every few steps along the way, so the road to the boss can be seen from afar.
func _place_lamps() -> void:
	for i in range(3, route.size() - 9, 6):
		var side := 1 if i % 12 == 3 else -1
		var best := -1
		var out := Vector2.ZERO
		for k in 8:
			var d: Vector2i = SIDES[k * side]
			var n: int = route[i]
			for far_ in 5:
				var o: int = n + d.y * w + d.x
				if open[o] == 0:
					if best < 0 and k < 4:
						best = n
						out = Vector2(d)
					break
				n = o
		if best >= 0:
			var at := center(best) + out * (CELL * 0.5 - 14.0)
			if lamps.all(func(l): return l.distance_to(at) > 200.0) and at.length() > 90.0:
				lamps.append(at)
				add_solid(at, 11.0, "lamp", false)

## Obstacles never touch each other or a wall, so there is always a way around.
func _place_obstacles(plan: Dictionary) -> void:
	var rows: Array = plan.get("solids", [])
	if rows.is_empty():
		return
	var density: float = plan.get("density", 0.16)
	var taken := {}
	for n in w * h:
		if open[n] == 0:
			continue
		var p := center(n)
		if p.length() < CELL * 3.6 or p.distance_to(goal) < CELL * (BOSS_CELLS + 0.4) or ends.any(func(e): return e.distance_to(p) < CELL * 1.6):
			continue
		var c := Vector2i(n % w, n / w)
		if SIDES.any(func(d): return open[n + d.y * w + d.x] == 0 or taken.has(c + d)):
			continue
		var pillar: bool = plan.get("pillars", false) and c.x % 3 == 0 and c.y % 3 == 0
		if not pillar and dice.randf() > density:
			continue
		var row: Array = rows[0] if pillar else rows[dice.randi() % rows.size()]
		taken[c] = true
		var at := p + (Vector2.ZERO if pillar else Vector2(dice.randf_range(-14, 14), dice.randf_range(-14, 14)))
		add_solid(at, row[1], row[0], row[2], row[3] if row.size() > 3 else 1.0)

func add_solid(at: Vector2, r: float, prop: String, tall: bool, size := 1.0) -> void:
	var s := [at, r, prop, tall, size]
	solids.append(s)
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			var n := index(at + Vector2(x, y) * CELL)
			if n >= 0 and open[n] == 1:
				rough[n] = 1
				if bucket.has(n):
					bucket[n].append(s)
				else:
					bucket[n] = [s]

func _place_packs() -> void:
	var order := range(w * h).filter(func(n): return open[n] == 1)
	for i in range(order.size() - 1, 0, -1):
		var k := dice.randi() % (i + 1)
		var x = order[i]
		order[i] = order[k]
		order[k] = x
	for n in order:
		var p := center(n)
		if p.length() < 700.0 or p.distance_to(goal) < CELL * (BOSS_CELLS + 4.0) or packs.any(func(o): return o.distance_to(p) < 620.0):
			continue
		packs.append(p)

# --- questions the rules ask -------------------------------------------------

func index(p: Vector2) -> int:
	var x := floori((p.x - base.x) / CELL)
	var y := floori((p.y - base.y) / CELL)
	return y * w + x if x > 0 and y > 0 and x < w - 1 and y < h - 1 else -1

func center(n: int) -> Vector2:
	return base + Vector2(n % w + 0.5, n / w + 0.5) * CELL

func is_floor(p: Vector2) -> bool:
	var n := index(p)
	return n >= 0 and open[n] == 1

## Part of the way that is done, from 0 at the start to 1 at the boss.
func progress(p: Vector2) -> float:
	var n := index(p)
	return clampf(1.0 - float(far[n]) / longest, 0.0, 1.0) if n >= 0 and far[n] >= 0 else 0.0

## Place on the way to the boss, k from 0 to 1.
func on_route(k: float) -> Vector2:
	return center(route[clampi(int(k * route.size()), 0, route.size() - 1)])

## Moves something of radius r out of walls and obstacles. This is all the collision there is.
func push(p: Vector2, r: float, over_low := false) -> Vector2:
	var n := index(p)
	if n < 0 or open[n] == 0:
		return near_floor(p)
	if rough[n] == 0:
		return p
	var list = bucket.get(n)
	if list != null:
		for s in list:
			if over_low and not s[3]:
				continue
			var d: Vector2 = p - s[0]
			var gap: float = s[1] + r
			var l := d.length_squared()
			if l < gap * gap:
				p = s[0] + (d / sqrt(l) if l > 0.01 else Vector2.DOWN) * gap
	var x := n % w
	var y := n / w
	for d in SIDES:
		if open[n + d.y * w + d.x] == 1:
			continue
		var corner := base + Vector2(x + d.x, y + d.y) * CELL
		var c := Vector2(clampf(p.x, corner.x, corner.x + CELL), clampf(p.y, corner.y, corner.y + CELL))
		var out := p - c
		var l := out.length_squared()
		if l < r * r and l > 0.0001:
			p = c + out / sqrt(l) * r
	return p

func near_floor(p: Vector2) -> Vector2:
	var x := clampi(floori((p.x - base.x) / CELL), 1, w - 2)
	var y := clampi(floori((p.y - base.y) / CELL), 1, h - 2)
	for r in range(0, maxi(w, h)):
		var best := Vector2.INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r or x + dx < 1 or y + dy < 1 or x + dx > w - 2 or y + dy > h - 2:
					continue
				if open[(y + dy) * w + x + dx] == 1:
					var c := center((y + dy) * w + x + dx)
					if best == Vector2.INF or c.distance_squared_to(p) < best.distance_squared_to(p):
						best = c
		if best != Vector2.INF:
			return best
	return Vector2.ZERO

## True where a projectile stops.
func stops(p: Vector2) -> bool:
	var n := index(p)
	if n < 0:
		return true
	if open[n] == 0:
		return not over_void
	if rough[n] == 0:
		return false
	var list = bucket.get(n)
	if list != null:
		for s in list:
			if s[3] and p.distance_squared_to(s[0]) < s[1] * s[1]:
				return true
	return false

## No wall between two places. Obstacles do not count, one can shoot past them.
func sees(a: Vector2, b: Vector2) -> bool:
	if over_void:
		return true
	var n := ceili(a.distance_to(b) / 36.0)
	for i in range(1, n):
		var c := index(a.lerp(b, float(i) / n))
		if c < 0 or open[c] == 0:
			return false
	return true

# --- the way to the hero -----------------------------------------------------

## Call every step. Starts over when the hero enters another cell.
func follow(p: Vector2) -> void:
	var n := index(p)
	if n >= 0 and n != flow_at and not busy:
		flow_at = n
		busy = true
		next_steps.resize(w * h)
		next_steps.fill(-1)
		next_from.resize(w * h)
		next_ring = []
		next_steps[n] = 0
		next_from[n] = n
		queue = PackedInt32Array([n])
		head = 0
		_see(n)
	if busy:
		_grow(130)

func _grow(count: int) -> void:
	while count > 0 and head < queue.size():
		count -= 1
		var c := queue[head]
		head += 1
		var s := next_steps[c]
		if s >= 9 and s <= 14:
			next_ring.append(c)
		if s >= REACH:
			continue
		for d in SIDES:
			var o: int = c + d.y * w + d.x
			if open[o] == 1 and next_steps[o] < 0 and _free(c, d):
				next_steps[o] = s + 1
				next_from[o] = c
				queue.append(o)
	if head >= queue.size():
		busy = false
		steps = next_steps
		from = next_from
		ring = next_ring
		next_steps = PackedInt32Array()
		next_from = PackedInt32Array()

func _see(n: int) -> void:
	var x := n % w
	var y := n / w
	for dx in range(-7, 8):
		for dy in range(-5, 6):
			var a := x + dx
			var b := y + dy
			if a >= 0 and b >= 0 and a < w and b < h and seen[b * w + a] == 0:
				seen[b * w + a] = 1
				seen_n += 1

## Direction for a monster at p that wants to reach the hero.
func way(p: Vector2, hero: Vector2) -> Vector2:
	var straight := (hero - p).normalized()
	var n := index(p)
	if n < 0 or steps[n] < 0 or steps[n] <= 1:
		return straight
	var there := from[from[n]]
	var dir := (center(there) - p).normalized()
	var x := absi(n % w - flow_at % w)
	var y := absi(n / w - flow_at / w)
	return (dir + straight).normalized() if maxi(x, y) == steps[n] else dir

## A place out of sight that monsters can come from, more often ahead of the hero than behind.
func outside(luck: RandomNumberGenerator) -> Vector2:
	if ring.is_empty():
		return Vector2.INF
	var a: int = ring[luck.randi() % ring.size()]
	var b: int = ring[luck.randi() % ring.size()]
	var n := a if far[a] < far[b] else b
	return center(n) + Vector2(luck.randf_range(-30, 30), luck.randf_range(-30, 30))

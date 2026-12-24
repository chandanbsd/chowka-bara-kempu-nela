class_name ShellSim
extends RefCounted
## Works out how a handful of shells tumbles across the floor.
##
## Each shell is a flattened ellipsoid, which bounces, rocks and rolls much as
## a cowrie does. An ellipsoid looks the same upside down, so the whole tumble
## can be worked out first and each shell then turned over, if need be, to land
## the way the throw says. Nothing about the motion gives the result away.

const LENGTH := 0.72
const HALF := Vector3(0.360, 0.162, 0.262)
const STEP := 1.0 / 240.0
const FRAME_STEPS := 4
const FRAME := STEP * FRAME_STEPS
const GRAVITY := 34.0
const BALLS: Array[Vector3] = [Vector3(0.19, 0, 0), Vector3(-0.19, 0, 0), Vector3(0, 0, 0.10), Vector3(0, 0, -0.10)]
const BALL_RADIUS := 0.162

## positions[shell][frame], spins[shell][frame]
var positions: Array[PackedVector3Array] = []
var spins: Array = []
## Things to hear: {time, shell, force, kind} where kind is "floor" or "shell".
var knocks: Array[Dictionary] = []
var duration := 0.0

var _p: Array[Vector3] = []
var _v: Array[Vector3] = []
var _q: Array[Quaternion] = []
var _w: Array[Vector3] = []
var _inverse_inertia := Vector3.ZERO


## Tries a few tumbles and keeps the first where every shell ends up lying
## flat, clear of the others and inside the throwing area.
static func throw(starts: Array[Transform3D], area: Rect2, rng: RandomNumberGenerator) -> ShellSim:
	var sim: ShellSim
	# With more shells, fewer tumbles end well.
	for attempt in 8 if starts.size() < 5 else 14:
		sim = ShellSim.new()
		if sim._run(starts, area, rng):
			return sim
	return sim


func pose(shell: int, time: float) -> Transform3D:
	var last := positions[shell].size() - 1
	var at := clampf(time / FRAME, 0.0, last)
	var i := mini(int(at), last - 1)
	var blend := at - i
	return Transform3D(
		Basis((spins[shell][i] as Quaternion).slerp(spins[shell][i + 1], blend)),
		positions[shell][i].lerp(positions[shell][i + 1], blend))


## True if the dome (rather than the mouth) would end up on top, unflipped.
func lands_dome_up(shell: int) -> bool:
	return ((spins[shell][-1] as Quaternion) * Vector3.UP).y > 0.0


func _run(starts: Array[Transform3D], area: Rect2, rng: RandomNumberGenerator) -> bool:
	var count := starts.size()
	var sq := HALF * HALF
	_inverse_inertia = Vector3(5.0 / (sq.y + sq.z), 5.0 / (sq.x + sq.z), 5.0 / (sq.x + sq.y))
	var middle := area.get_center()
	for i in count:
		_p.append(starts[i].origin)
		_q.append(starts[i].basis.get_rotation_quaternion())
		var target := Vector3(
			middle.x + rng.randf_range(-0.30, 0.30) * area.size.x, 0,
			middle.y + rng.randf_range(-0.30, 0.30) * area.size.y)
		var away := target - starts[i].origin
		_v.append(Vector3(away.x * 1.9, rng.randf_range(0.4, 2.6), away.z * 1.9))
		_w.append(Vector3(rng.randf_range(-15, 15), rng.randf_range(-7, 7), rng.randf_range(-15, 15)))
		positions.append(PackedVector3Array())
		spins.append([])
	var calm := 0
	var steps := 0
	while steps < 900 and calm < 26:
		if steps % FRAME_STEPS == 0:
			_record()
		var restless := false
		for i in count:
			_v[i].y -= GRAVITY * STEP
			_p[i] += _v[i] * STEP
			var spin := _w[i] * STEP
			var turn := spin.length()
			if turn > 1e-9:
				_q[i] = (Quaternion(spin / turn, turn) * _q[i]).normalized()
			_hit_floor(i, steps)
			_stay_inside(i, area)
		for i in count:
			for j in range(i + 1, count):
				_hit_each_other(i, j, steps)
		for i in count:
			var flat := absf((_q[i] * Vector3.UP).y)
			if _v[i].length_squared() > 0.030 or _w[i].length_squared() > 0.55 or flat < 0.985 or _p[i].y > HALF.y * 1.25:
				restless = true
		calm = 0 if restless else calm + 1
		steps += 1
	_record()
	_lay_flat()
	duration = (positions[0].size() - 1) * FRAME
	for i in count:
		var end := positions[i][-1]
		if _p[i].y > HALF.y * 1.4 or not area.grow(-0.15).has_point(Vector2(end.x, end.z)):
			return false
		if absf((_q[i] * Vector3.UP).y) < 0.9:
			return false
		for j in i:
			if Vector2(end.x - positions[j][-1].x, end.z - positions[j][-1].z).length() < 0.60:
				return false
	return true


func _record() -> void:
	for i in _p.size():
		positions[i].append(_p[i])
		spins[i].append(_q[i])


## Eases out whatever tiny tilt is left at the end.
func _lay_flat() -> void:
	const EASE := 16
	for i in _p.size():
		var up := _q[i] * Vector3.UP
		var want := Vector3.UP if up.y > 0 else Vector3.DOWN
		var level := (Quaternion(up, want) * _q[i]).normalized()
		var rest := Vector3(_p[i].x, HALF.y, _p[i].z)
		for k in range(1, EASE + 1):
			var t := smoothstep(0.0, 1.0, float(k) / EASE)
			positions[i].append(_p[i].lerp(rest, t))
			spins[i].append(_q[i].slerp(level, t))


func _spin_response(q: Quaternion, torque: Vector3) -> Vector3:
	return q * (_inverse_inertia * (q.inverse() * torque))


func _push(i: int, arm: Vector3, impulse: Vector3) -> void:
	_v[i] += impulse
	_w[i] += _spin_response(_q[i], arm.cross(impulse))


func _hit_floor(i: int, step: int) -> void:
	if _p[i].y > HALF.x:
		return
	var d := _q[i].inverse() * Vector3.DOWN
	var scaled := HALF * d
	var arm := _q[i] * (HALF * scaled / scaled.length())
	var depth := -(_p[i].y + arm.y)
	if depth <= 0.0:
		return
	_p[i].y += depth * 0.85
	var speed := _v[i] + _w[i].cross(arm)
	if speed.y < 0.0:
		var bounce := 0.46 if speed.y < -1.1 else 0.0
		var give := 1.0 + _spin_response(_q[i], arm.cross(Vector3.UP)).cross(arm).y
		var normal := -(1.0 + bounce) * speed.y / give
		_push(i, arm, Vector3.UP * normal)
		if -speed.y > 0.7:
			knocks.append({"time": step * STEP, "shell": i, "force": -speed.y, "kind": "floor"})
		speed = _v[i] + _w[i].cross(arm)
		var slide := Vector3(speed.x, 0, speed.z)
		var fast := slide.length()
		if fast > 1e-5:
			var along := slide / fast
			var give_side := 1.0 + _spin_response(_q[i], arm.cross(along)).cross(arm).dot(along)
			_push(i, arm, -along * minf(fast / give_side, normal * 0.32))
	_w[i] *= 1.0 - 4.6 * STEP
	_v[i].x *= 1.0 - 2.2 * STEP
	_v[i].z *= 1.0 - 2.2 * STEP


## A soft nudge at the edges keeps shells off the board and in view.
func _stay_inside(i: int, area: Rect2) -> void:
	for axis in [0, 2]:
		var low := area.position[axis / 2] + 0.45
		var high := area.end[axis / 2] - 0.45
		if _p[i][axis] < low:
			_v[i][axis] += (low - _p[i][axis]) * 60.0 * STEP
		elif _p[i][axis] > high:
			_v[i][axis] += (high - _p[i][axis]) * 60.0 * STEP


func _hit_each_other(i: int, j: int, step: int) -> void:
	if _p[i].distance_squared_to(_p[j]) > 0.56:
		return
	for a in BALLS:
		var arm_a := _q[i] * a
		for b in BALLS:
			var arm_b := _q[j] * b
			var gap := (_p[i] + arm_a) - (_p[j] + arm_b)
			var distance := gap.length()
			if distance >= BALL_RADIUS * 2.0 or distance < 1e-6:
				continue
			var n := gap / distance
			var overlap := BALL_RADIUS * 2.0 - distance
			_p[i] += n * overlap * 0.3
			_p[j] -= n * overlap * 0.3
			var ra := arm_a - n * BALL_RADIUS
			var rb := arm_b + n * BALL_RADIUS
			var closing := (_v[i] + _w[i].cross(ra) - _v[j] - _w[j].cross(rb)).dot(n)
			if closing < 0.0:
				var give := 2.0 + _spin_response(_q[i], ra.cross(n)).cross(ra).dot(n) + _spin_response(_q[j], rb.cross(n)).cross(rb).dot(n)
				var impulse := -(1.45 if closing < -0.6 else 1.0) * closing / give
				_push(i, ra, n * impulse)
				_push(j, rb, -n * impulse)
				if closing < -0.7:
					knocks.append({"time": step * STEP, "shell": i, "force": -closing, "kind": "shell"})

class_name Shells
extends Node3D
## The cowries: lying on the floor, shaken in the hand, or tumbling.

signal landed

enum Mode { RESTING, HELD, FLYING }

const SPEED := 1.12

var sounds: Sounds
var mode := Mode.RESTING
var area := Rect2(3.2, -1.5, 3.2, 3.2)
var rng := RandomNumberGenerator.new()
var _shells: Array[MeshInstance3D] = []
var _sim: ShellSim
var _flip: Array[bool] = []
var _time := 0.0
var _heard := 0
var _rattle := 0.0
## How far the floor patch has moved since the throw, if the phone was turned.
var _shift := Vector3.ZERO


func _ready() -> void:
	rng.randomize()
	set_count(4)


func set_count(count: int) -> void:
	if count == _shells.size():
		return
	var in_the_air := mode == Mode.FLYING
	for shell in _shells:
		shell.queue_free()
	_shells.clear()
	for i in count:
		var shell := MeshInstance3D.new()
		shell.mesh = Materials.mesh("cowrie")
		shell.material_override = Materials.cowrie(i)
		shell.scale = Vector3.ONE * ShellSim.LENGTH
		add_child(shell)
		_shells.append(shell)
	lie_down()
	if in_the_air:
		# Whoever was watching these fall need not wait any longer.
		landed.emit()


## Moves the shells to a new patch of floor, for when the window changes shape.
func set_area(to: Rect2) -> void:
	if to == area:
		return
	var shift := to.get_center() - area.get_center()
	area = to
	if mode == Mode.RESTING:
		for shell in _shells:
			shell.position += Vector3(shift.x, 0, shift.y)
	elif mode == Mode.FLYING:
		_shift += Vector3(shift.x, 0, shift.y)


func lie_down() -> void:
	mode = Mode.RESTING
	var c := area.get_center()
	var apart := 1.0 if _shells.size() < 5 else 1.5
	for i in _shells.size():
		var turn := TAU * i / _shells.size() + 0.6
		_place(i, Transform3D(
			Basis.from_euler(Vector3(0.0 if i % 2 == 0 else PI, turn * 1.7, 0)),
			Vector3(c.x + cos(turn) * 0.62 * apart, ShellSim.HALF.y, c.y + sin(turn) * 0.55 * apart)))


func covers(point: Vector3) -> bool:
	return area.grow(0.35).has_point(Vector2(point.x, point.z))


func grab() -> void:
	if mode == Mode.RESTING:
		mode = Mode.HELD
		_time = 0.0
		_rattle = 0.0


## Lets go so that exactly `mouths_up` shells land with the mouth showing.
func let_go(mouths_up: int) -> void:
	var starts: Array[Transform3D] = []
	for shell in _shells:
		starts.append(Transform3D(shell.transform.basis.orthonormalized(), shell.position))
	_sim = ShellSim.throw(starts, area, rng)
	var order := range(_shells.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: int = order[i]
		order[i] = order[j]
		order[j] = swap
	_flip.resize(_shells.size())
	for k in order.size():
		var want_dome := k >= mouths_up
		_flip[order[k]] = _sim.lands_dome_up(order[k]) != want_dome
	_time = 0.0
	_shift = Vector3.ZERO
	_heard = 0
	mode = Mode.FLYING


## How many mouths are showing. Read back from the scene, to check the throw.
func mouths_showing() -> int:
	var up := 0
	for shell in _shells:
		up += int(shell.transform.basis.y.y < 0.0)
	return up


func _process(delta: float) -> void:
	match mode:
		Mode.HELD:
			_shake(delta)
		Mode.FLYING:
			_fly(delta)


func _shake(delta: float) -> void:
	_time += delta
	var c := area.get_center()
	var hand := Vector3(c.x, 1.25, c.y + 0.35)
	hand += Vector3(sin(_time * 17.0) * 0.16, sin(_time * 23.0) * 0.09, cos(_time * 14.0) * 0.07)
	var apart := 1.0 if _shells.size() < 5 else 1.25
	for i in _shells.size():
		var turn := TAU * i / _shells.size()
		var wander := Vector3(sin(_time * 19.0 + i * 2.1), cos(_time * 27.0 + i * 1.3), sin(_time * 22.0 + i * 4.0)) * 0.07
		var want := hand + Vector3(cos(turn) * 0.27 * apart, 0.13 * (i % 2), sin(turn) * 0.24 * apart) + wander
		var shell := _shells[i]
		var spin := Quaternion.from_euler(Vector3(_time * 5.0 + i, _time * 3.1 + i * 2.0, sin(_time * 9.0 + i) * 1.2))
		var ease_in := 1.0 - exp(-delta * (9.0 + _time * 20.0))
		_place(i, Transform3D(
			Basis(shell.transform.basis.get_rotation_quaternion().slerp(spin, ease_in)),
			shell.position.lerp(want, ease_in)))
	_rattle -= delta
	if _rattle <= 0.0 and _time > 0.12:
		_rattle = randf_range(0.035, 0.085)
		sounds.knock("shell", randf_range(1.2, 3.6))


func _fly(delta: float) -> void:
	_time += delta * SPEED
	while _heard < _sim.knocks.size() and _sim.knocks[_heard].time <= _time:
		sounds.knock(_sim.knocks[_heard].kind, _sim.knocks[_heard].force)
		_heard += 1
	var turn := smoothstep(0.0, 0.30, _time) * PI
	for i in _shells.size():
		var pose := _sim.pose(i, _time)
		if _flip[i]:
			pose.basis *= Basis(Vector3.RIGHT, turn)
		pose.origin += _shift
		_place(i, pose)
	if _time >= _sim.duration:
		mode = Mode.RESTING
		landed.emit()


func _place(i: int, pose: Transform3D) -> void:
	pose.basis = pose.basis.orthonormalized().scaled_local(Vector3.ONE * ShellSim.LENGTH)
	_shells[i].transform = pose

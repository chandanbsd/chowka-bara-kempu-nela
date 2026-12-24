class_name BoardView
extends Node3D
## The pieces on the board, and the marks that show what can be done. Inside,
## a square is always 1 wide. The bigger board makes the whole view smaller.

const LIFT := [0.085, 0.047, 0.036, 0.105]
const HOP := 0.165

var state: GameState
var sounds: Sounds
## Which seat's side of the board is nearest the camera.
var view_seat := 0
## Extra words after a seat's name, such as "you" or "away".
var notes := ["", "", "", ""]
## Colours of the marks and names, which change with the place.
var ink := Color(Look.CHALK, 0.72)
var accent := Look.TURMERIC
var goal := Look.CREAM
var _pieces: Array = [[], [], [], []]
var _names: Array[ChalkText] = []
var _marks: Array[MeshInstance3D] = []
var _trail: Array[MeshInstance3D] = []
## Goes up when the pieces are set out afresh, so that a walk still under way
## leaves the new ones alone.
var _setting := 0


func _ready() -> void:
	for seat in 4:
		var text := ChalkText.new()
		add_child(text)
		_names.append(text)


func show_game(game: GameState) -> void:
	state = game
	_setting += 1
	scale = Vector3.ONE * Room.square_width(state.config.board_size)
	for seat in 4:
		for piece in _pieces[seat]:
			piece.queue_free()
		_pieces[seat] = []
		for i in state.positions[seat].size():
			var piece := MeshInstance3D.new()
			piece.mesh = Materials.piece_mesh(seat, i)
			piece.material_override = Materials.piece(seat, i)
			piece.rotation.y = seat * 1.1 + i * 1.7
			add_child(piece)
			_pieces[seat].append(piece)
	_settle_all(false)
	clear_marks()
	refresh_names()


func clear() -> void:
	_setting += 1
	clear_marks()
	for seat in 4:
		_names[seat].visible = false
		for piece in _pieces[seat]:
			piece.queue_free()
		_pieces[seat] = []
	state = null


func hide_names() -> void:
	for text in _names:
		text.visible = false


func refresh_names() -> void:
	if state == null:
		return
	for seat in 4:
		var text := _names[seat]
		text.visible = seat in state.seats
		if not text.visible:
			continue
		var words := Words.say("seat_%d" % seat)
		if notes[seat] != "":
			words += "  •  " + notes[seat]
		if state.kadi[seat] and state.config.kadi_required:
			words += "  •  " + Words.say("kadi_mark")
		var active := seat == state.turn and state.phase != GameState.Phase.OVER
		text.write(words, accent if active else ink)
		text.scale = Vector3.ONE * lerpf(1.0, 1.0 / scale.x, 0.75)
		text.position = _name_place(seat)
		text.rotation.y = [0.0, PI / 2, 0.0, -PI / 2][_side(seat)]


func at(cell: Vector2i) -> Vector3:
	var from_centre := cell - state.path.centre
	for i in view_seat:
		from_centre = Vector2i(-from_centre.y, from_centre.x)
	return Vector3(from_centre.x, 0, from_centre.y)


## The nearest movable piece to a point on the floor, or -1.
func piece_near(spot: Vector3, choices: Array) -> int:
	var point := to_local(spot)
	var best := -1
	var reach := 0.44
	for piece in choices:
		var node: Node3D = _pieces[state.turn][piece]
		var d := Vector2(node.position.x - point.x, node.position.z - point.z).length()
		if d < reach:
			reach = d
			best = piece
	return best


func mark_choices(choices: Array) -> void:
	clear_marks()
	for piece in choices:
		var node: Node3D = _pieces[state.turn][piece]
		var mark := _mark(0, 0.62 * maxf(node.scale.x, 0.8), accent)
		mark.position = Vector3(node.position.x, 0.007, node.position.z)
		_marks.append(mark)


## Rings round whole squares, to point them out.
func point_out(cells: Array) -> void:
	clear_marks()
	for cell in cells:
		var mark := _mark(0, 1.16, accent)
		mark.position = at(cell) + Vector3.UP * 0.007
		_marks.append(mark)


func show_trail(route: Array, seat: int, piece: int) -> void:
	clear_trail()
	var from: Vector3 = _pieces[seat][piece].position
	var before := Vector3(from.x, 0, from.z)
	for i in route.size():
		var here := at(route[i])
		for k in range(1, 3):
			var dot := _mark(1, 0.19, Color(accent, 0.85))
			dot.position = before.lerp(here, k / 3.0) + Vector3.UP * 0.008
			_trail.append(dot)
		before = here
	var end := _mark(0, 0.86, goal)
	end.position = before + Vector3.UP * 0.008
	_trail.append(end)


## Where a piece is in the room.
func piece_position(seat: int, piece: int) -> Vector3:
	return to_global(_pieces[seat][piece].position)


func clear_trail() -> void:
	for mark in _trail:
		mark.queue_free()
	_trail.clear()


func clear_marks() -> void:
	clear_trail()
	for mark in _marks:
		mark.queue_free()
	_marks.clear()


## Walks pieces square by square, the way a hand does it.
func walk(event: Dictionary) -> void:
	clear_marks()
	var movers: Array = event.pieces
	var route: Array = event.route
	var seat: int = event.seat
	var setting := _setting
	for step in route.size():
		var tween := create_tween().set_parallel()
		for k in movers.size():
			var node: MeshInstance3D = _pieces[seat][movers[k]]
			var spread := Vector3((k - (movers.size() - 1) * 0.5) * 0.40, LIFT[seat], 0)
			_hop(tween, seat, movers[k], at(route[step]) + spread, HOP, 0.34)
			tween.tween_property(node, "scale", Vector3.ONE, HOP)
		await tween.finished
		if setting != _setting:
			return
		sounds.tap(seat, 0.75 if step == route.size() - 1 else 0.45)
	_settle_all(true)
	await get_tree().create_timer(0.16).timeout


## A captured piece is flicked off its square and tumbles back home.
func send_home(seat: int, piece: int) -> void:
	var node: MeshInstance3D = _pieces[seat][piece]
	var slot := _slots()[[seat, piece]] as Array
	sounds.tap(seat, 1.0)
	var tween := create_tween().set_parallel()
	var setting := _setting
	_hop(tween, seat, piece, slot[0], 0.62, 1.7)
	tween.tween_property(node, "rotation:x", node.rotation.x + TAU * 2.0, 0.62)
	tween.tween_property(node, "scale", Vector3.ONE * slot[1], 0.62)
	await tween.finished
	if setting != _setting:
		return
	node.rotation.x = 0.0
	sounds.tap(seat, 0.8)
	_settle_all(true)


func _hop(tween: Tween, seat: int, piece: int, to: Vector3, time: float, height: float) -> void:
	var from: Vector3 = _pieces[seat][piece].position
	var setting := _setting
	tween.tween_method(func(t: float) -> void:
		if setting != _setting:
			return
		var p := from.lerp(to, t)
		p.y += height * 4.0 * t * (1.0 - t)
		_pieces[seat][piece].position = p, 0.0, 1.0, time)


## Takes every piece to where the game has it, slowly enough to follow.
func slide() -> void:
	_settle_all(true, 0.8)


func _settle_all(animated: bool, time := 0.15) -> void:
	var slots := _slots()
	for key in slots:
		var node: MeshInstance3D = _pieces[key[0]][key[1]]
		var to: Vector3 = slots[key][0]
		var size: Vector3 = Vector3.ONE * slots[key][1]
		if not animated:
			node.position = to
			node.scale = size
		elif node.position.distance_to(to) > 0.01 or not node.scale.is_equal_approx(size):
			var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
			tween.tween_property(node, "position", to, time)
			tween.tween_property(node, "scale", size, time)


## Shares out the room on each square. Returns {[seat, piece]: [position, size]}.
func _slots() -> Dictionary:
	var groups := {}
	var slots := {}
	for seat in state.seats:
		var waiting := 0
		for piece in state.positions[seat].size():
			var index: int = state.positions[seat][piece]
			if index == GameState.WAITING:
				var side := _outward(seat).cross(Vector3.UP)
				var home := at(state.path.homes[seat]) + _outward(seat) * 0.34
				slots[[seat, piece]] = [home + side * (waiting - (state.positions[seat].size() - 1) * 0.5) * 0.23 + Vector3.UP * LIFT[seat] * 0.62, 0.62]
				waiting += 1
				continue
			var cell := state.path.cell_at(seat, index)
			if not groups.has(cell):
				groups[cell] = []
			groups[cell].append([seat, piece])
	for cell in groups:
		var group: Array = groups[cell]
		var places := _arrange(group.size())
		for i in group.size():
			var seat: int = group[i][0]
			var size: float = places[1]
			var spot: Vector2 = places[0][i]
			slots[group[i]] = [at(cell) + Vector3(spot.x, LIFT[seat] * size, spot.y), size]
	return slots


func _arrange(count: int) -> Array:
	match count:
		1: return [[Vector2.ZERO], 1.0]
		2: return [[Vector2(-0.21, 0.03), Vector2(0.21, -0.03)], 1.0]
		3: return [[Vector2(-0.21, 0.17), Vector2(0.21, 0.17), Vector2(0, -0.21)], 1.0]
	var across := ceili(sqrt(count))
	var gap := 0.88 / across
	var rows := ceili(float(count) / across)
	var spots := []
	for i in count:
		spots.append(Vector2((i % across - (across - 1) * 0.5) * gap, (i / across - (rows - 1) * 0.5) * gap))
	return [spots, minf(1.0, gap / 0.44)]


func _outward(seat: int) -> Vector3:
	return [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)][_side(seat)]


## Just beyond a seat's edge of the board, where its name is written.
func name_spot(seat: int) -> Vector3:
	return to_global(_name_place(seat))


func _name_place(seat: int) -> Vector3:
	return _outward(seat) * (state.config.board_size / 2.0 + 0.36 / scale.x)


func _side(seat: int) -> int:
	return posmod(seat - view_seat, 4)


func _mark(kind: int, size: float, tint: Color) -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	mark.mesh = PlaneMesh.new()
	mark.mesh.size = Vector2(size, size)
	mark.material_override = Materials.shader("chalk_mark", {"kind": kind, "tint": Materials.mark_tint(tint)})
	add_child(mark)
	return mark

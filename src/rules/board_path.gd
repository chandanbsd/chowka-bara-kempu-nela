class_name BoardPath
extends RefCounted
## The route each player walks over the board.
##
## Cells are Vector2i(column, row) with row 0 at the far edge. Seat 0 sits at
## the near edge, and seats continue anticlockwise: right, far, left.
## Rings alternate direction: the outer ring runs anticlockwise, the next one
## clockwise, and so on until the centre.

var size: int
var outer_length: int
var last_index: int
## routes[seat][index] is the cell a piece stands on after `index` steps.
var routes: Array = []
var homes: Array[Vector2i] = []
var centre: Vector2i


func _init(board_size: int = 5) -> void:
	assert(board_size % 2 == 1 and board_size >= 5)
	size = board_size
	centre = Vector2i(size / 2, size / 2)
	outer_length = 4 * (size - 1)
	var base := _base_route()
	last_index = base.size() - 1
	for seat in 4:
		var route: Array[Vector2i] = []
		for cell in base:
			route.append(_rotate(cell, seat))
		routes.append(route)
		homes.append(route[0])


func cell_at(seat: int, index: int) -> Vector2i:
	return routes[seat][index]


func is_safe(cell: Vector2i) -> bool:
	return cell == centre or cell in homes


func _base_route() -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	var start := Vector2i(size / 2, size - 1)
	for ring in size / 2:
		var cells := _ring_anticlockwise(ring)
		if ring % 2 == 1:
			cells.reverse()
		var offset := cells.find(start)
		for i in cells.size():
			route.append(cells[(offset + i) % cells.size()])
		start = route[-1] + Vector2i.UP
	route.append(centre)
	return route


func _ring_anticlockwise(ring: int) -> Array[Vector2i]:
	var low := ring
	var high := size - 1 - ring
	var cells: Array[Vector2i] = []
	for x in range(low, high):
		cells.append(Vector2i(x, high))
	for y in range(high, low, -1):
		cells.append(Vector2i(high, y))
	for x in range(high, low, -1):
		cells.append(Vector2i(x, low))
	for y in range(low, high):
		cells.append(Vector2i(low, y))
	return cells


func _rotate(cell: Vector2i, seat: int) -> Vector2i:
	var d := cell - centre
	for i in seat:
		d = Vector2i(d.y, -d.x)
	return centre + d

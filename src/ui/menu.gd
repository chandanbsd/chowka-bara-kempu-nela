class_name Menu
extends CanvasLayer
## Title, players, house rules, pause and winner screens.

signal start_requested
signal continue_requested
signal resume_requested
signal leave_requested
signal settings_changed
signal room_requested
signal join_requested(code: String)
signal rejoin_requested(code: String, token: String)
signal start_now_requested
signal again_requested
signal room_left

const SEAT_CHOICES := ["person", "computer_0", "computer_1", "computer_2", "nobody"]

var settings: Settings
var can_continue := false
var room: OnlineRoom
## What went wrong online, as a key in Words.
var trouble := ""
var _mode := "alone"
var _typed := ""
var _connecting := false
var _root := MarginContainer.new()
var _screen := "title"
var _winner := -1


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Look.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		_root.add_theme_constant_override("margin_" + side, 30)
	add_child(_root)
	get_viewport().size_changed.connect(refresh)


func set_safe_margins(margins: Vector4) -> void:
	_root.offset_left = margins.x
	_root.offset_top = margins.y
	_root.offset_right = -margins.z
	_root.offset_bottom = -margins.w


func open(screen: String, winner := -1) -> void:
	_screen = screen
	_winner = winner
	_connecting = false
	if screen != "online":
		trouble = ""
	visible = true
	refresh()


func close() -> void:
	visible = false
	for child in _root.get_children():
		child.queue_free()


func is_open() -> bool:
	return visible


func go_back() -> void:
	match _screen:
		"players": open("online" if _mode == "online" else "title")
		"online": open("title")
		"rules": open("players")
		"pause": resume_requested.emit()


func refresh() -> void:
	if not visible:
		return
	for child in _root.get_children():
		_root.remove_child(child)
		child.queue_free()
	match _screen:
		"title": _title()
		"players": _players()
		"rules": _rules()
		"online": _online()
		"lobby": _lobby()
		"pause": _pause()
		"winner": _win()


func _tall() -> bool:
	var size := _root.get_viewport_rect().size
	return size.y > size.x


func _title() -> void:
	_scrim()
	var column := _column(6)
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if _tall() else Control.SIZE_SHRINK_BEGIN
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER if not _tall() else Control.SIZE_FILL
	if not _tall():
		_root.add_theme_constant_override("margin_left", 70)
	if _tall():
		var above := Control.new()
		above.custom_minimum_size.y = _root.get_viewport_rect().size.y * 0.035
		column.add_child(above)
	var align := HORIZONTAL_ALIGNMENT_CENTER if _tall() else HORIZONTAL_ALIGNMENT_LEFT
	var name := _label(column, Words.say("title"), (104 if Words.language == "en" else 124) if _tall() else 124, align)
	name.add_theme_font_override("font", Look.title_font())
	name.add_theme_color_override("font_shadow_color", Color(0.05, 0.01, 0.0, 0.45))
	name.add_theme_constant_override("shadow_offset_x", 0)
	name.add_theme_constant_override("shadow_offset_y", 5)
	var line := _label(column, Words.say("subtitle"), 40, align)
	line.add_theme_font_override("font", Look.title_font())
	line.add_theme_color_override("font_color", Look.TURMERIC)
	var gap := Control.new()
	gap.custom_minimum_size.y = 26
	if _tall():
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(gap)
	var buttons := _column(14, column)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if _tall() else Control.SIZE_SHRINK_BEGIN
	buttons.custom_minimum_size.x = 300
	if can_continue:
		Look.primary(_button(buttons, Words.say("continue"), continue_requested.emit))
	var alone := _button(buttons, Words.say("play_alone"), _choose_players.bind("alone"))
	if not can_continue:
		Look.primary(alone)
	_button(buttons, Words.say("play_together"), _choose_players.bind("together"))
	_button(buttons, Words.say("play_online"), open.bind("online"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	buttons.add_child(row)
	_language_button(row).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sound_button(row).size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Opens the seats ready for the kind of game picked, keeping any earlier
## choice that already fits.
func _choose_players(mode: String) -> void:
	_mode = mode
	var people := settings.seats.count(0)
	if mode == "alone" and (people != 1 or settings.active_seats().size() < 2):
		settings.seats.assign([0, 4, 2, 4])
	elif mode == "together" and people < 2:
		settings.seats.assign([0, 4, 0, 4])
	open("players")


func _players() -> void:
	var seats := settings.online_seats if _mode == "online" else settings.seats
	var column := _panel(580)
	_heading(column, Words.say("players"))
	var note := _label(column, Words.say("tap_to_change"), 19, HORIZONTAL_ALIGNMENT_CENTER)
	note.modulate.a = 0.75
	for seat in 4:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		column.add_child(row)
		row.add_child(PieceIcon.new(seat))
		var name := _label(row, Words.say("seat_%d" % seat), 23)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if _mode == "online" and seat == 0:
			var me := _label(row, Words.say("you"), 23, HORIZONTAL_ALIGNMENT_CENTER)
			me.custom_minimum_size = Vector2(312, 54)
			me.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			continue
		var kind: String = SEAT_CHOICES[seats[seat]]
		if _mode == "online" and kind == "person":
			kind = "friend"
		var change := func(step: int) -> void:
			seats[seat] = posmod(seats[seat] + step, SEAT_CHOICES.size())
			settings_changed.emit()
			refresh()
		_arrow(row, -1, change)
		var choice := _button(row, Words.say(kind), change.bind(1))
		choice.custom_minimum_size.x = 208
		choice.modulate.a = 0.6 if kind == "nobody" else 1.0
		_arrow(row, 1, change)
	var foot := _foot(column)
	_button(foot, Words.say("back"), go_back)
	_button(foot, Words.say("rules"), open.bind("rules"))
	var ready := seats.count(4) <= 2
	var start: Button
	if _mode == "online":
		ready = seats.count(0) >= 2
		start = _button(column, Words.say("make_room"), func() -> void:
			_wait_online()
			room_requested.emit())
	else:
		start = _button(column, Words.say("start"), start_requested.emit)
	Look.primary(start)
	start.disabled = not ready
	start.modulate.a = 1.0 if ready else 0.45


func _arrow(row: Node, step: int, change: Callable) -> void:
	var arrow := _button(row, "", change.bind(step))
	arrow.custom_minimum_size.x = 44
	arrow.draw.connect(func() -> void:
		var c := arrow.size / 2
		arrow.draw_polyline(PackedVector2Array([c + Vector2(-4 * step, -9), c + Vector2(5 * step, 0), c + Vector2(-4 * step, 9)]), Look.CREAM, 3.0, true))


func _wait_online() -> void:
	open("online")
	_connecting = true
	refresh()


func _online() -> void:
	var column := _panel(560)
	_heading(column, Words.say("play_online"))
	var about := _label(column, Words.say("online_about"), 20, HORIZONTAL_ALIGNMENT_CENTER)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if trouble != "" or _connecting:
		var news := _label(column, Words.say("connecting" if _connecting else trouble), 21, HORIZONTAL_ALIGNMENT_CENTER)
		news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		news.add_theme_color_override("font_color", Look.TURMERIC)
	if _connecting:
		_button(column, Words.say("back"), func() -> void:
			room_left.emit()
			open("online"))
		return
	Look.primary(_button(column, Words.say("make_room"), func() -> void:
		_mode = "online"
		open("players")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var field := LineEdit.new()
	field.placeholder_text = Words.say("enter_code")
	field.text = _typed
	field.max_length = 6
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size.y = 58
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	field.add_theme_font_size_override("font_size", 26)
	field.add_theme_stylebox_override("normal", Look.box(Color(Look.CREAM, 0.10), 16, Color(Look.CREAM, 0.38)))
	field.add_theme_stylebox_override("focus", Look.box(Color.TRANSPARENT, 16, Look.TURMERIC))
	field.add_theme_color_override("font_color", Look.CREAM)
	field.add_theme_color_override("font_placeholder_color", Color(Look.CREAM, 0.55))
	row.add_child(field)
	var go := func() -> void:
		if _typed.length() == 6:
			_wait_online()
			join_requested.emit(_typed)
	var join := _button(row, Words.say("join"), go)
	join.custom_minimum_size.x = 120
	var check := func(text: String) -> void:
		_typed = text.to_upper().strip_edges()
		if field.text != _typed:
			field.text = _typed
			field.caret_column = _typed.length()
		join.disabled = _typed.length() != 6
		join.modulate.a = 0.45 if join.disabled else 1.0
	field.text_changed.connect(check)
	field.text_submitted.connect(func(_text: String) -> void: go.call())
	check.call(_typed)
	if not settings.rooms.is_empty():
		_label(column, Words.say("your_rooms"), 20).modulate.a = 0.75
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		column.add_child(grid)
		for mine in settings.rooms:
			var button := _button(grid, mine.code, func() -> void:
				_wait_online()
				rejoin_requested.emit(mine.code, mine.token))
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(column, Words.say("back"), open.bind("title"))


## The waiting room: the code to pass on, and who has arrived.
func _lobby() -> void:
	if room == null:
		return
	var column := _panel(580)
	column.add_theme_constant_override("separation", 8)
	_label(column, Words.say("room_code"), 21, HORIZONTAL_ALIGNMENT_CENTER)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 22)
	column.add_child(top)
	var code := _label(top, " ".join(room.code.split("")), 50)
	code.add_theme_font_override("font", Look.font(800))
	code.add_theme_color_override("font_color", Look.TURMERIC)
	var copy := _button(top, Words.say("copy"), Callable())
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(room.code)
		copy.text = Words.say("copied"))
	var free := false
	for seat in 4:
		var who: Dictionary = room.seats[seat]
		if who.kind == 4:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		column.add_child(row)
		row.add_child(PieceIcon.new(seat, 46))
		var name := _label(row, Words.say("seat_%d" % seat), 23)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var news := "seat_free"
		if seat == room.seat:
			news = "you"
		elif who.kind != 0:
			news = "computer_%d" % (who.kind - 1)
		elif who.taken:
			news = "seat_here" if who.here else "away"
		free = free or news == "seat_free"
		var status := _label(row, Words.say(news), 21)
		status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status.modulate.a = 0.6 if news == "seat_free" else 1.0
	var note := _label(column, Words.say("starts_when_full"), 19, HORIZONTAL_ALIGNMENT_CENTER)
	note.modulate.a = 0.75
	var foot := _foot(column)
	_button(foot, Words.say("leave"), room_left.emit)
	if free and room.seat == room.owner_seat:
		_button(foot, Words.say("start_now"), start_now_requested.emit)


func _rules() -> void:
	var column := _panel(620)
	_heading(column, Words.say("rules"))
	for rule in ["kadi_required", "exact_finish", "three_bonus_forfeit", "entry_needs_bonus", "pairs"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		column.add_child(row)
		var text := _label(row, Words.say("rule_" + rule), 21)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var on: bool = settings.rules.get(rule)
		var toggle := _button(row, Words.say("yes" if on else "no"), func() -> void:
			settings.rules.set(rule, not on)
			settings_changed.emit()
			refresh())
		toggle.custom_minimum_size.x = 104
		if on:
			toggle.add_theme_stylebox_override("normal", Look.box(Color(Look.TURMERIC, 0.28), 16, Look.TURMERIC))
	Look.primary(_button(column, Words.say("back"), open.bind("players")))


func _pause() -> void:
	var column := _panel(420)
	_heading(column, Words.say("title"))
	Look.primary(_button(column, Words.say("resume"), resume_requested.emit))
	var row := _foot(column)
	_language_button(row)
	_sound_button(row)
	if room:
		_button(column, Words.say("leave_for_now"), leave_requested.emit)
		var kept := _label(column, Words.say("come_back"), 18, HORIZONTAL_ALIGNMENT_CENTER)
		kept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kept.modulate.a = 0.75
	else:
		_button(column, Words.say("leave"), leave_requested.emit)


func _win() -> void:
	var column := _panel(420)
	column.get_parent().size_flags_vertical = Control.SIZE_SHRINK_END
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	row.add_child(PieceIcon.new(_winner, 76))
	var line := _label(row, Words.say("win", Words.say("seat_%d" % _winner)), 38)
	line.add_theme_font_override("font", Look.font(800))
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var asked := room != null and room.seat in room.again
	var again := _button(column, Words.say("asked_again" if asked else "play_again"), again_requested.emit if room else start_requested.emit)
	Look.primary(again)
	again.disabled = asked
	_button(column, Words.say("leave"), leave_requested.emit)


func _panel(width: float) -> VBoxContainer:
	_root.add_theme_constant_override("margin_left", 30)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size.x = minf(width, _root.get_viewport_rect().size.x - 60)
	_root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	return column


## Darkens the picture behind the title so the words stay readable.
func _scrim() -> void:
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.45, 1.0]
	fade.colors = [Color(0.07, 0.015, 0.008, 0.78), Color(0.07, 0.015, 0.008, 0.48), Color(0.07, 0.015, 0.008, 0.0)]
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill_to = Vector2(0, 0.62) if _tall() else Vector2(0.62, 0)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.top_level = true
	rect.size = _root.get_viewport_rect().size
	rect.z_index = -1
	_root.add_child(rect)


func _column(gap: int, parent: Node = _root) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column


func _foot(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	row.child_entered_tree.connect(func(node: Node) -> void: node.size_flags_horizontal = Control.SIZE_EXPAND_FILL)
	return row


func _heading(parent: Node, words: String) -> void:
	var label := _label(parent, words, 34, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_font_override("font", Look.title_font())


func _label(parent: Node, words: String, size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label


func _button(parent: Node, words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 54
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


func _language_button(parent: Node) -> Button:
	return _button(parent, Words.say("other_language"), func() -> void:
		Words.language = "en" if Words.language == "kn" else "kn"
		settings.language = Words.language
		settings_changed.emit()
		refresh())


func _sound_button(parent: Node) -> Button:
	return _button(parent, Words.say("sound_on" if settings.sound else "sound_off"), func() -> void:
		settings.sound = not settings.sound
		settings_changed.emit()
		refresh())

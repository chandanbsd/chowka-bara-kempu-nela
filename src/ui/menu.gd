class_name Menu
extends CanvasLayer
## Title, players, house rules, pause and winner screens.

signal start_requested
signal lesson_requested
signal continue_requested
signal resume_requested
signal leave_requested
signal settings_changed
## The board size for the next game.
signal board_changed
signal room_requested
signal join_requested(code: String)
signal rejoin_requested(code: String, token: String)
signal host_requested(old_one: bool)
signal nearby_join_requested(code: String)
signal start_now_requested
signal again_requested
signal room_left

const HOME_PAGE := "https://github.com/chandanbsd/chowka-bara-kempu-nela"
const PRIVACY_PAGE := HOME_PAGE + "/blob/main/PRIVACY.md"
const SEAT_CHOICES := ["person", "computer_0", "computer_1", "computer_2", "nobody"]

var settings: Settings
var can_continue := false
var room: OnlineRoom
## What went wrong online, as a key in Words.
var trouble := ""
## "alone", "together", "online" or "wifi".
var _mode := "alone"
var _typed := ""
var _connecting := false
## The box for a friend's code, while it is on screen.
var _field: LineEdit
var _margins := Vector4.ZERO
var _root := MarginContainer.new()
var _screen := "title"
## Where the pages about the game were opened from.
var _help_from := "title"
## Where the choice of place was opened from.
var _place_from := "title"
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
	_margins = margins
	_root.offset_left = margins.x
	_root.offset_right = -margins.z
	_lift(0.0)


func _lift(by: float) -> void:
	_root.offset_top = _margins.y - by
	_root.offset_bottom = -_margins.w - by


## Keeps the box being typed in above the phone's keyboard.
func _process(_delta: float) -> void:
	var lift := 0.0
	if is_instance_valid(_field) and _field.is_inside_tree() and _field.has_focus():
		var view := _root.get_viewport_rect().size.y
		var keyboard := DisplayServer.virtual_keyboard_get_height() * view / get_window().size.y
		if keyboard > 0.0:
			var bottom := _field.get_global_rect().end.y + _margins.y - _root.offset_top
			lift = maxf(0.0, bottom + 18.0 - (view - keyboard))
	if not is_equal_approx(_margins.y - _root.offset_top, lift):
		_lift(lift)


func open(screen: String, winner := -1) -> void:
	_screen = screen
	_winner = winner
	_connecting = false
	if screen not in ["online", "wifi"]:
		trouble = ""
	else:
		_mode = screen
	visible = true
	refresh()


func close() -> void:
	visible = false
	for child in _root.get_children():
		child.queue_free()


func is_open() -> bool:
	return visible


func is_first_screen() -> bool:
	return _screen == "title"


func go_back() -> void:
	match _screen:
		"help": open(_help_from)
		"place": open(_place_from)
		"about": open("help")
		"licences": open("about")
		"winner", "learnt": leave_requested.emit()
		"players": open(_mode if _with_friends() else "title")
		"online", "wifi":
			if _connecting:
				_stop_waiting()
			else:
				open("title")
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
		"help": _help()
		"place": _place()
		"about": _about()
		"licences": _licences()
		"online", "wifi": _online()
		"lobby": _lobby()
		"pause": _pause()
		"winner": _win()
		"learnt": _learnt()


## Playing with friends on other devices, wherever the room is.
func _with_friends() -> bool:
	return _mode in ["online", "wifi"]


func _tall() -> bool:
	var size := _root.get_viewport_rect().size
	return size.y > size.x


func _title() -> void:
	_scrim()
	var column := _column(6)
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if _tall() else Control.SIZE_SHRINK_BEGIN
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER if not _tall() else Control.SIZE_FILL
	_root.add_theme_constant_override("margin_left", 30 if _tall() else 70)
	if _tall():
		var above := Control.new()
		above.custom_minimum_size.y = _root.get_viewport_rect().size.y * 0.035
		column.add_child(above)
	var align := HORIZONTAL_ALIGNMENT_CENTER if _tall() else HORIZONTAL_ALIGNMENT_LEFT
	var size := 124
	if _tall():
		# As large as the screen's width allows.
		var room_for := _root.get_viewport_rect().size.x - 76
		size = mini(size, int(100 * room_for / Look.title_font().get_string_size(Words.say("title"), align, -1, 100).x))
	var name := _label(column, Words.say("title"), size, align)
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
	var ways := GridContainer.new()
	var view := _root.get_viewport_rect().size
	var wide_enough := view.x > view.y * 0.62  # not a phone held upright
	ways.columns = 2 if wide_enough else 1
	ways.add_theme_constant_override("h_separation", 14)
	ways.add_theme_constant_override("v_separation", 14)
	buttons.add_child(ways)
	var alone := _button(ways, Words.say("play_alone"), _choose_players.bind("alone"))
	if not can_continue:
		Look.primary(alone)
	_button(ways, Words.say("play_together"), _choose_players.bind("together"))
	_button(ways, Words.say("play_wifi"), open.bind("wifi"))
	_button(ways, Words.say("play_online"), open.bind("online"))
	if not wide_enough:
		_help_button(ways)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	buttons.add_child(row)
	_language_button(row)
	_sound_button(row)
	_place_button(row)
	if wide_enough:
		_help_button(row)
	for button in ways.get_children() + row.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if wide_enough:
			button.custom_minimum_size.x = 270 if button.get_parent() == ways else 0
		if _tall() and not button.has_theme_stylebox_override("normal"):
			# The shells lie behind these.
			button.add_theme_stylebox_override("normal", Look.box(Color(0.13, 0.03, 0.02, 0.80), 16, Color(Look.CREAM, 0.42)))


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
	var seats := settings.online_seats if _with_friends() else settings.seats
	var column := _panel(580)
	_heading(column, Words.say("players"))
	var big := settings.rules.board_size == 7
	var note := _label(column, Words.say("board_about_7" if big else "tap_to_change"), 19, HORIZONTAL_ALIGNMENT_CENTER)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if big:
		note.add_theme_color_override("font_color", Look.TURMERIC)
	else:
		note.modulate.a = 0.75
	# As wide as the longest choice, so that the rows line up.
	var widest := 0.0
	for kind in SEAT_CHOICES:
		widest = maxf(widest, Look.font(600).get_string_size(Words.say(kind), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 46)
	for seat in 4:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		column.add_child(row)
		row.add_child(PieceIcon.new(seat))
		var name := _label(row, Words.say("seat_%d" % seat), 23)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if _with_friends() and seat == 0:
			var me := _label(row, Words.say("you"), 23, HORIZONTAL_ALIGNMENT_CENTER)
			me.custom_minimum_size = Vector2(widest + 2 * arrow_width() + 16, Look.button_height)
			me.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			continue
		var kind: String = SEAT_CHOICES[seats[seat]]
		if _with_friends() and kind == "person":
			kind = "friend"
		var change := func(step: int) -> void:
			seats[seat] = posmod(seats[seat] + step, SEAT_CHOICES.size())
			settings_changed.emit()
			refresh()
		_arrow(row, -1, change)
		var choice := _button(row, Words.say(kind), change.bind(1))
		choice.custom_minimum_size.x = widest
		choice.modulate.a = 0.6 if kind == "nobody" else 1.0
		_arrow(row, 1, change)
	var foot := _foot(column)
	_button(foot, Words.say("back"), go_back)
	_button(foot, Words.say("board_7" if big else "board_5"), func() -> void:
		settings.rules.board_size = 5 if big else 7
		settings_changed.emit()
		board_changed.emit()
		refresh())
	_button(foot, Words.say("rules"), open.bind("rules"))
	var ready := seats.count(4) <= 2
	var start: Button
	if _with_friends():
		ready = seats.count(0) >= 2
		start = _button(column, Words.say("make_room"), func() -> void:
			_wait_online()
			if _mode == "wifi":
				host_requested.emit(false)
			else:
				room_requested.emit())
	else:
		start = _button(column, Words.say("start"), start_requested.emit)
	Look.primary(start)
	start.disabled = not ready
	start.modulate.a = 1.0 if ready else 0.45


func arrow_width() -> float:
	return minf(Look.button_height - 10.0, 56.0)


func _arrow(row: Node, step: int, change: Callable) -> void:
	var arrow := _button(row, "", change.bind(step))
	arrow.custom_minimum_size.x = arrow_width()
	arrow.draw.connect(func() -> void:
		var c := arrow.size / 2
		arrow.draw_polyline(PackedVector2Array([c + Vector2(-4 * step, -9), c + Vector2(5 * step, 0), c + Vector2(-4 * step, 9)]), Look.CREAM, 3.0, true))


func _wait_online() -> void:
	open(_mode)
	_connecting = true
	refresh()


## Gives up on a room that has not answered yet.
func _stop_waiting() -> void:
	var back_to := _mode
	room_left.emit()
	open(back_to)


func _online() -> void:
	var column := _panel(560)
	_heading(column, Words.say("play_" + _mode))
	var about := _label(column, Words.say(_mode + "_about"), 20, HORIZONTAL_ALIGNMENT_CENTER)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if trouble != "" or _connecting:
		var news := _label(column, Words.say("connecting" if _connecting else trouble), 21, HORIZONTAL_ALIGNMENT_CENTER)
		news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		news.add_theme_color_override("font_color", Look.TURMERIC)
	if _connecting:
		_button(column, Words.say("back"), _stop_waiting)
		return
	Look.primary(_button(column, Words.say("make_room"), open.bind("players")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var field := LineEdit.new()
	field.placeholder_text = Words.say("enter_code")
	field.text = _typed
	field.max_length = 6
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size.y = Look.button_height + 4
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	field.add_theme_font_size_override("font_size", 26)
	field.add_theme_stylebox_override("normal", Look.box(Color(Look.CREAM, 0.10), 16, Color(Look.CREAM, 0.38)))
	field.add_theme_stylebox_override("focus", Look.box(Color.TRANSPARENT, 16, Look.TURMERIC))
	field.add_theme_color_override("font_color", Look.CREAM)
	field.add_theme_color_override("font_placeholder_color", Color(Look.CREAM, 0.55))
	row.add_child(field)
	_field = field
	var go := func() -> void:
		if _typed.length() == 6:
			_wait_online()
			if _mode == "wifi":
				nearby_join_requested.emit(_typed)
			else:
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
	if _mode == "wifi":
		if not WifiRoom.load_saved().is_empty():
			_button(column, Words.say("reopen"), func() -> void:
				_wait_online()
				host_requested.emit(true))
	elif not settings.rooms.is_empty():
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
	_label(column, Words.say("wifi_code" if room.nearby else "room_code"), 21, HORIZONTAL_ALIGNMENT_CENTER)
	_code(column)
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
	var note := _label(column, Words.say("starts_when_full") + ("\n" + Words.say("wifi_keep_open") if room.own_codes else ""), 19, HORIZONTAL_ALIGNMENT_CENTER)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.modulate.a = 0.75
	var foot := _foot(column)
	_button(foot, Words.say("leave"), room_left.emit)
	if free and room.seat == room.owner_seat:
		_button(foot, Words.say("start_now"), start_now_requested.emit)


## The code to pass on, and a way to try another when the device is on several
## networks, since only one of the codes leads friends here.
func _code(column: Node) -> void:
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
	if room.own_codes.size() > 1:
		_button(column, Words.say("another_code"), func() -> void:
			room.code = room.own_codes[(room.own_codes.find(room.code) + 1) % room.own_codes.size()]
			refresh())


func _rules() -> void:
	var column := _panel(620)
	_heading(column, Words.say("rules"))
	for rule in ["kadi_required", "exact_finish", "three_bonus_forfeit", "entry_needs_bonus", "pairs"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		column.add_child(row)
		var words: String = "rule_" + rule
		if settings.rules.board_size == 7 and Words.TEXT.has(words + "_7"):
			words += "_7"
		var text := _label(row, Words.say(words), 21)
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
	var column := _panel(420 if _tall() else 580)
	_heading(column, Words.say("title"))
	Look.primary(_button(column, Words.say("resume"), resume_requested.emit))
	var row := _foot(column)
	_language_button(row)
	_sound_button(row)
	if _tall():
		row = _foot(column)
	_place_button(row)
	_help_button(row)
	if room and room.own_codes:
		# It may have changed since the game began, and friends need it to return.
		_label(column, Words.say("wifi_code"), 19, HORIZONTAL_ALIGNMENT_CENTER).modulate.a = 0.75
		_code(column)
	if room:
		_button(column, Words.say("leave_for_now"), leave_requested.emit)
		var kept := _label(column, Words.say("come_back_host" if room.own_codes else "come_back_wifi" if room.nearby else "come_back"), 18, HORIZONTAL_ALIGNMENT_CENTER)
		kept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kept.modulate.a = 0.75
	else:
		_button(column, Words.say("leave"), leave_requested.emit)


func _help_button(parent: Node) -> Button:
	return _button(parent, Words.say("help"), func() -> void:
		_help_from = _screen
		open("help"))


func _help() -> void:
	var column := _panel(940 if not _tall() else 600)
	if not _tall():
		column.add_theme_constant_override("separation", 7)
	_heading(column, Words.say("help"))
	for i in 6:
		var line := _label(column, Words.say("help_%d" % i), 20 if i < 5 else 18)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var last := _label(column, Words.say("help_rules"), 18)
	last.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	last.modulate.a = 0.75
	var foot := _foot(column)
	_button(foot, Words.say("about"), open.bind("about"))
	if _help_from == "title":
		_button(foot, Words.say("back"), go_back)
		Look.primary(_button(foot, Words.say("learn"), lesson_requested.emit))
	else:
		Look.primary(_button(foot, Words.say("back"), go_back))


func _place_button(parent: Node) -> Button:
	return _button(parent, Words.say("place"), func() -> void:
		_place_from = _screen
		open("place"))


## Somewhere else to play. The place itself changes behind this as you look
## through them, so the panel keeps out of the way.
func _place() -> void:
	var column := _panel(560)
	column.get_parent().size_flags_vertical = Control.SIZE_SHRINK_END
	column.add_theme_constant_override("separation", 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var change := func(step: int) -> void:
		settings.place = Place.ALL[posmod(Place.ALL.find(settings.place) + step, Place.ALL.size())]
		settings_changed.emit()
		refresh()
	_arrow(row, -1, change)
	var name := _label(row, Words.say("place_" + settings.place), 34, HORIZONTAL_ALIGNMENT_CENTER)
	name.add_theme_font_override("font", Look.title_font())
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_arrow(row, 1, change)
	var about := _label(column, Words.say("about_" + settings.place), 20, HORIZONTAL_ALIGNMENT_CENTER)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if room:
		var note := _label(column, Words.say("place_friends"), 18, HORIZONTAL_ALIGNMENT_CENTER)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.modulate.a = 0.75
	Look.primary(_button(column, Words.say("done"), go_back))


func _about() -> void:
	var column := _panel(560)
	_heading(column, Words.say("title") + ": " + Words.say("subtitle"))
	var version := _label(column, Words.say("version", ProjectSettings.get_setting("application/config/version")), 18, HORIZONTAL_ALIGNMENT_CENTER)
	version.modulate.a = 0.75
	var promise := _label(column, Words.say("promise"), 21, HORIZONTAL_ALIGNMENT_CENTER)
	promise.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(column, Words.say("privacy"), OS.shell_open.bind(PRIVACY_PAGE))
	_button(column, Words.say("home_page"), OS.shell_open.bind(HOME_PAGE))
	_button(column, Words.say("licences"), open.bind("licences"))
	Look.primary(_button(column, Words.say("back"), go_back))


## The makers of the engine and the fonts ask for these to be shown.
func _licences() -> void:
	var column := _panel(720 if not _tall() else 600)
	_heading(column, Words.say("licences"))
	var text := RichTextLabel.new()
	text.custom_minimum_size.y = _root.get_viewport_rect().size.y * 0.55
	text.selection_enabled = false
	text.add_theme_font_size_override("normal_font_size", 15)
	text.add_theme_color_override("default_color", Look.CREAM)
	var all := "GODOT ENGINE\n\n" + Engine.get_license_text()
	for font in ["BalooTamma2", "TiroKannada"]:
		all += "\n\n" + font.to_upper() + "\n\n" + FileAccess.get_file_as_string("res://assets/fonts/%s-OFL.txt" % font)
	all += "\n\nPARTS OF GODOT ENGINE BY OTHERS\n"
	for part in Engine.get_copyright_info():
		all += "\n" + part.name
		for piece in part.parts:
			all += "\n    © " + "\n    © ".join(piece.copyright) + "\n    " + piece.license
	var texts := Engine.get_license_info()
	for name in texts:
		all += "\n\n" + str(name).to_upper() + "\n\n" + texts[name]
	text.text = all
	column.add_child(text)
	Look.primary(_button(column, Words.say("back"), go_back))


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
	var words := "asked_again" if asked else "play_again"
	if asked:
		var missing := range(4).filter(func(i: int) -> bool:
			return room.seats[i].kind == 0 and not room.seats[i].stand_in and i not in room.again)
		if not missing.is_empty() and not missing.any(func(i: int) -> bool: return room.seats[i].here):
			asked = false
			words = "without_away"
	var again := _button(column, Words.say(words), again_requested.emit if room else start_requested.emit)
	Look.primary(again)
	again.disabled = asked
	_button(column, Words.say("leave"), leave_requested.emit)


## The end of the lesson.
func _learnt() -> void:
	var column := _panel(480)
	column.get_parent().size_flags_vertical = Control.SIZE_SHRINK_END
	_heading(column, Words.say("learnt"))
	var note := _label(column, Words.say("help_rules"), 20, HORIZONTAL_ALIGNMENT_CENTER)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Look.primary(_button(column, Words.say("play_alone"), func() -> void:
		leave_requested.emit()
		_choose_players("alone")))
	var foot := _foot(column)
	_button(foot, Words.say("learn_again"), lesson_requested.emit)
	_button(foot, Words.say("back"), leave_requested.emit)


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
	button.custom_minimum_size.y = Look.button_height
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

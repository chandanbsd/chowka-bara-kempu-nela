class_name Hud
extends CanvasLayer
## What you see over the board during a game.

signal value_chosen(value: int)
signal pair_toggled(together: bool)
signal menu_pressed
signal phrase_chosen(phrase: int)
signal stand_in_pressed
## Next was pressed on the guide, or the lesson is over.
signal coach_next

var _root := Control.new()
var _hint := Label.new()
var _chips := HBoxContainer.new()
var _shout := Label.new()
var _menu := Button.new()
var _talk := Button.new()
var _phrases := GridContainer.new()
var _stand_in := Button.new()
## The guide, during a lesson.
var _coach := PanelContainer.new()
var _coach_column := VBoxContainer.new()
var _coach_said := {}
var _shout_tween: Tween
## Middle of the called-out words, in screen units. Kept clear of the board.
var shout_at := Vector2.ZERO


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Look.theme()
	add_child(_root)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -22
	bottom.offset_top = -22
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 10)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bottom)
	_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_chips.add_theme_constant_override("separation", 12)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(_chips)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hint.add_theme_font_size_override("font_size", 23)
	_hint.add_theme_stylebox_override("normal", Look.box(Color(Look.DARK, 0.66), 20, Color.TRANSPARENT, Vector2(24, 7)))
	bottom.add_child(_hint)

	_shout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shout.add_theme_font_override("font", Look.font(800))
	_shout.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.01, 0.85))
	_shout.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	_shout.add_theme_constant_override("shadow_offset_y", 6)
	_shout.modulate.a = 0.0
	_root.add_child(_shout)

	_menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_menu.position = Vector2(18, 18)
	_menu.custom_minimum_size = Vector2(54, 54)
	for state in ["normal", "hover", "pressed"]:
		_menu.add_theme_stylebox_override(state, Look.box(Color(Look.DARK, 0.6 if state == "normal" else 0.9), 27, Color.TRANSPARENT, Vector2(6, 6)))
	_menu.draw.connect(func() -> void:
		var c := _menu.size / 2
		for i in [-1, 0, 1]:
			_menu.draw_line(c + Vector2(-10, i * 8), c + Vector2(10, i * 8), Look.CREAM, 3.0, true))
	_menu.pressed.connect(menu_pressed.emit)
	_menu.focus_mode = Control.FOCUS_NONE
	_root.add_child(_menu)
	_build_talk()
	_stand_in.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stand_in.focus_mode = Control.FOCUS_NONE
	_stand_in.pressed.connect(stand_in_pressed.emit)
	_stand_in.visible = false
	bottom.add_child(_stand_in)
	bottom.move_child(_stand_in, 0)
	_coach.add_theme_stylebox_override("panel", Look.box(Color(Look.DARK, 0.90), 20, Color(Look.TURMERIC, 0.55), Vector2(20, 14)))
	_coach_column.add_theme_constant_override("separation", 8)
	_coach.add_child(_coach_column)
	_coach.visible = false
	_root.add_child(_coach)
	_root.resized.connect(refresh_coach)
	hint("")


## A few things to call out to the others, in place of open chat.
func _build_talk() -> void:
	_talk.position = Vector2(84, 18)
	_talk.custom_minimum_size = Vector2(54, 54)
	_talk.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		_talk.add_theme_stylebox_override(state, _menu.get_theme_stylebox(state))
	_talk.draw.connect(func() -> void:
		var c := _talk.size / 2
		_talk.draw_style_box(Look.box(Look.CREAM, 7, Color.TRANSPARENT, Vector2.ZERO), Rect2(c + Vector2(-12, -10), Vector2(24, 16)))
		_talk.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 5), c + Vector2(1, 5), c + Vector2(-7, 12)]), Look.CREAM))
	_talk.pressed.connect(func() -> void: _phrases.visible = not _phrases.visible)
	_talk.visible = false
	_root.add_child(_talk)
	_phrases.columns = 2
	_phrases.position = Vector2(18, 84)
	_phrases.visible = false
	_phrases.add_theme_constant_override("h_separation", 8)
	_phrases.add_theme_constant_override("v_separation", 8)
	_root.add_child(_phrases)


func set_online(online: bool) -> void:
	_talk.visible = online
	_phrases.visible = false
	_stand_in.visible = false
	for child in _phrases.get_children():
		child.queue_free()
	if not online:
		return
	for i in 6:
		var button := Button.new()
		button.text = Words.say("phrase_%d" % i)
		button.custom_minimum_size = Vector2(140, Look.button_height - 4)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void:
			_phrases.visible = false
			phrase_chosen.emit(i))
		_phrases.add_child(button)


func offer_stand_in(show: bool) -> void:
	_stand_in.text = Words.say("stand_in")
	_stand_in.visible = show


## What a lesson has to say, on its `step` of `steps`. With `wait`, there is a
## button to go on.
func coach(step: int, steps: int, key: String, wait: bool) -> void:
	_coach_said = {"step": step, "steps": steps, "key": key, "wait": wait}
	refresh_coach()
	_coach.modulate.a = 0.0
	create_tween().tween_property(_coach, "modulate:a", 1.0, 0.25)


func hide_coach() -> void:
	_coach_said = {}
	_coach.visible = false
	coach_next.emit()


func refresh_coach() -> void:
	_coach.visible = not _coach_said.is_empty()
	if not _coach.visible:
		return
	for child in _coach_column.get_children():
		_coach_column.remove_child(child)
		child.queue_free()
	var tall := _root.size.y > _root.size.x
	var said := _coach_said.duplicate()
	# Above the shells, out of the way of the board and the round button.
	var left := 26.0 + _menu.size.x
	var width := _root.size.x - left - 14.0 if tall else minf(420.0, _root.size.x * 0.36)
	var dots := Control.new()
	dots.custom_minimum_size.y = 9
	dots.draw.connect(func() -> void:
		for i: int in said.steps:
			dots.draw_circle(Vector2(5 + i * 17, 5), 4.5 if i + 1 == said.step else 3.5, Look.TURMERIC if i < said.step else Color(Look.CREAM, 0.30), true, -1.0, true))
	_coach_column.add_child(dots)
	var text := Label.new()
	text.text = Words.say(said.key)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 20 if tall else 21)
	text.add_theme_constant_override("line_spacing", -3)
	# Without this it would work out its height as if it had no width at all.
	text.custom_minimum_size.x = width - 40.0
	_coach_column.add_child(text)
	if said.wait:
		var next := Look.primary(Button.new())
		next.text = Words.say("next")
		next.add_theme_font_size_override("font_size", 23)
		next.custom_minimum_size.y = Look.button_height - 6
		next.focus_mode = Control.FOCUS_NONE
		next.size_flags_horizontal = Control.SIZE_SHRINK_END
		next.pressed.connect(func() -> void:
			# Gone at once: the pieces may take a moment to move on.
			_coach_said.wait = false
			refresh_coach()
			coach_next.emit())
		_coach_column.add_child(next)
	_coach.custom_minimum_size.x = width
	_coach.reset_size()
	_coach.reset_size.call_deferred()
	_coach.position = Vector2(left if tall else _root.size.x - width - 18.0, 14.0 if tall else 18.0)


## A phrase from one player, floating by their side of the board.
func bubble(words: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font", Look.font(700))
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Look.OXIDE)
	label.add_theme_stylebox_override("normal", Look.box(Look.CREAM, 20, Color.TRANSPARENT, Vector2(20, 7)))
	_root.add_child(label)
	label.reset_size()
	label.position = (at - label.size / 2).clamp(Vector2(12, 84), _root.size - label.size - Vector2(12, 12))
	label.pivot_offset = label.size / 2
	label.scale = Vector2.ONE * 0.5
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(2.2)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)


func hint(words: String) -> void:
	_hint.text = words
	_hint.visible = words != ""


## Shows the throws still in hand. Only `usable` ones can be pressed.
func show_values(values: Array, usable: Array, chosen: int, pair_choice := false, together := false) -> void:
	for chip in _chips.get_children():
		chip.queue_free()
	for value: int in values:
		var chip := Button.new()
		chip.text = Words.number(value)
		chip.custom_minimum_size = Vector2.ONE * maxf(62.0, Look.button_height)
		chip.focus_mode = Control.FOCUS_NONE
		chip.add_theme_font_override("font", Look.font(800))
		chip.add_theme_font_size_override("font_size", 32)
		var on := value == chosen
		var can := value in usable
		for state in ["normal", "hover", "pressed", "disabled"]:
			var fill := Look.TURMERIC if on else Color(Look.CREAM, 0.94)
			chip.add_theme_stylebox_override(state, Look.box(fill if can else Color(Look.CREAM, 0.55), 31, Color.TRANSPARENT, Vector2(4, 2)))
		for name in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			chip.add_theme_color_override(name, Look.OXIDE)
		chip.disabled = not can
		chip.pressed.connect(value_chosen.emit.bind(value))
		_chips.add_child(chip)
	if pair_choice:
		var pair := Button.new()
		pair.text = Words.say("together")
		pair.toggle_mode = true
		pair.button_pressed = together
		pair.focus_mode = Control.FOCUS_NONE
		if together:
			pair.add_theme_stylebox_override("normal", Look.box(Color(Look.TURMERIC, 0.35), 16, Look.TURMERIC))
			pair.add_theme_stylebox_override("pressed", Look.box(Color(Look.TURMERIC, 0.35), 16, Look.TURMERIC))
		pair.toggled.connect(pair_toggled.emit)
		_chips.add_child(pair)


## A word called out across the room.
func shout(words: String, size := 92, tint := Look.CREAM, hold := 0.55, in_middle := false) -> void:
	if _shout_tween:
		_shout_tween.kill()
	_shout.text = words
	_shout.add_theme_font_size_override("font_size", size)
	_shout.add_theme_constant_override("outline_size", maxi(10, size / 6))
	_shout.add_theme_color_override("font_color", tint)
	_shout.reset_size()
	var room := _root.size - _shout.size - Vector2(24, 24)
	var middle := _root.size / 2 if in_middle else shout_at
	_shout.position = (middle - _shout.size / 2).clamp(Vector2(24, 24), room.max(Vector2(24, 24)))
	_shout.pivot_offset = _shout.size / 2
	_shout.scale = Vector2.ONE * 0.6
	_shout.modulate.a = 0.0
	_shout_tween = create_tween()
	_shout_tween.set_parallel()
	_shout_tween.tween_property(_shout, "modulate:a", 1.0, 0.10)
	_shout_tween.tween_property(_shout, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shout_tween.chain().tween_interval(hold)
	_shout_tween.chain().tween_property(_shout, "modulate:a", 0.0, 0.30)


## The round buttons, as large as a finger needs.
func fit_fingers() -> void:
	var size := Look.button_height
	for button: Button in [_menu, _talk]:
		button.custom_minimum_size = Vector2(size, size)
		button.reset_size()
		for state in ["normal", "hover", "pressed"]:
			(button.get_theme_stylebox(state) as StyleBoxFlat).set_corner_radius_all(int(size / 2))
	_talk.position.x = 30 + size
	_phrases.position.y = 30 + size


func set_safe_margins(margins: Vector4) -> void:
	_root.offset_left = margins.x
	_root.offset_top = margins.y
	_root.offset_right = -margins.z
	_root.offset_bottom = -margins.w

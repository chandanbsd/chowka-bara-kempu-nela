class_name Look
extends RefCounted
## Colours, fonts and styles shared by every screen.

const CREAM := Color(0.97, 0.925, 0.82)
const OXIDE := Color(0.36, 0.085, 0.055)
const DARK := Color(0.105, 0.032, 0.022, 0.88)
const TURMERIC := Color(1.0, 0.78, 0.28)
const CHALK := Color(0.95, 0.93, 0.87)

## How tall buttons are, in the menu's own units. Phones get taller ones, since
## a finger needs about 44 points.
static var button_height := 54.0

static var _fonts := {}


static func font(weight: int) -> Font:
	if not _fonts.has(weight):
		var made := FontVariation.new()
		made.base_font = load("res://assets/fonts/BalooTamma2.ttf")
		made.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = made
	return _fonts[weight]


static func title_font() -> Font:
	return load("res://assets/fonts/TiroKannada-Regular.ttf")


static func box(fill: Color, radius := 16, border := Color.TRANSPARENT, pad := Vector2(22, 10)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.corner_detail = 10
	if border.a > 0.0:
		style.set_border_width_all(2)
		style.border_color = border
	style.content_margin_left = pad.x
	style.content_margin_right = pad.x
	style.content_margin_top = pad.y
	style.content_margin_bottom = pad.y
	return style


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(600)
	t.default_font_size = 22
	t.set_color("font_color", "Label", CREAM)
	t.set_stylebox("panel", "PanelContainer", box(DARK, 22, Color(CREAM, 0.16), Vector2(26, 22)))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := box(Color(0.20, 0.075, 0.05, 0.62), 16, Color(CREAM, 0.38))
		if state == "hover":
			style.bg_color = Color(0.30, 0.13, 0.09, 0.80)
		elif state == "pressed":
			style.bg_color = Color(0.42, 0.20, 0.13, 0.90)
		elif state == "focus":
			style = box(Color.TRANSPARENT, 16, TURMERIC)
		t.set_stylebox(state, "Button", style)
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(name, "Button", CREAM)
	return t


## The one main action on a screen.
static func primary(button: Button) -> Button:
	for state in ["normal", "hover", "pressed"]:
		var fill := {"normal": CREAM, "hover": Color(1, 0.97, 0.90), "pressed": TURMERIC}[state] as Color
		button.add_theme_stylebox_override(state, box(fill, 18, Color.TRANSPARENT, Vector2(34, 12)))
	for name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(name, OXIDE)
	button.add_theme_font_override("font", font(700))
	button.add_theme_font_size_override("font_size", 27)
	return button

class_name ChalkText
extends Node3D
## Words chalked on the floor.

const PIXELS := Vector2i(1000, 200)
const SIZE := 104

var _label := Label.new()
var _viewport := SubViewport.new()
var _material: ShaderMaterial


func _init() -> void:
	_viewport.size = PIXELS
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	_label.size = PIXELS
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", Look.font(700))
	_label.add_theme_font_size_override("font_size", SIZE)
	_viewport.add_child(_label)
	var quad := MeshInstance3D.new()
	quad.mesh = PlaneMesh.new()
	quad.mesh.size = Vector2(PIXELS) * 0.0029
	quad.position.y = 0.006
	_material = Materials.shader("chalk_mark", {"kind": 2})
	quad.material_override = _material
	add_child(quad)


func _ready() -> void:
	_material.set_shader_parameter("text", _viewport.get_texture())


func write(words: String, tint: Color) -> void:
	_material.set_shader_parameter("tint", Materials.mark_tint(tint))
	if words != _label.text:
		_label.text = words
		# Long ones are written smaller, so that they fit.
		var wide := Look.font(700).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		_label.add_theme_font_size_override("font_size", int(SIZE * minf(1.0, (PIXELS.x - 24) / wide)))
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

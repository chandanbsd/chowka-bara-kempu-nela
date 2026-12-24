class_name Materials
extends RefCounted
## Shared looks. Each kind of piece belongs to one seat.

static var noise: Texture2D = preload("res://assets/textures/noise_pack.png")
static var _meshes := {}
## Godot's simplest graphics bleach bright colours, so marks start out darker.
static var mark_shade := 1.0

const KINDS := ["tamarind", "bangle", "button", "pebble"]


static func mesh(name: String) -> Mesh:
	if not _meshes.has(name):
		_meshes[name] = load("res://assets/meshes/%s.res" % name)
	return _meshes[name]


static func shader(name: String, params := {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/%s.gdshader" % name)
	material.set_shader_parameter("noise_pack", noise)
	for key in params:
		material.set_shader_parameter(key, params[key])
	return material


## The colour to draw a mark or a name with, to have it look like `tint`.
static func mark_tint(tint: Color) -> Color:
	return Color(tint.r * mark_shade, tint.g * mark_shade, tint.b * mark_shade, tint.a)


static func cowrie(variant: int) -> ShaderMaterial:
	return shader("cowrie", {"tint": fposmod(variant * 0.37 + 0.2, 1.0), "offset": Vector2(variant * 0.31, variant * 0.17)})


static func piece_mesh(seat: int, variant: int) -> Mesh:
	var kind: String = KINDS[seat]
	return mesh(kind if kind == "button" else "%s_%d" % [kind, variant % 4])


static func piece(seat: int, variant: int) -> Material:
	var shift := Vector2(variant * 0.23, variant * 0.41)
	match KINDS[seat]:
		"tamarind":
			return shader("tamarind", {"offset": shift})
		"bangle":
			return shader("bangle")
		"pebble":
			return shader("pebble", {"offset": shift})
	var button := StandardMaterial3D.new()
	button.albedo_color = Color(0.09, 0.29, 0.60)
	button.roughness = 0.28
	button.metallic_specular = 0.6
	button.clearcoat_enabled = true
	button.clearcoat = 0.6
	button.clearcoat_roughness = 0.1
	button.rim_enabled = true
	button.rim = 0.25
	return button


static func metal(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 1.0
	material.roughness = roughness
	return material

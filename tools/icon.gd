extends SceneTree
## Renders the app icon from the game's own shell, floor and light, in the
## shapes and layers the platforms ask for, into icons/:
##   godot --path . --script tools/icon.gd
## On a Mac, also makes icons/macos.icns.

const SIZE := 2048
const OUT := "res://icons/"

var full: Image
var front: Image
var back: Image


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	full = await _render(true, true)
	back = await _render(false, true)
	front = await _render(true, false)
	full.convert(Image.FORMAT_RGB8)
	back.convert(Image.FORMAT_RGB8)

	_save(full, 1024, "icon.png")
	# Apple's dark and tinted looks: the shell alone, on black the system replaces.
	_save(front, 1024, "ios_dark.png")
	var grey := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	grey.fill(Color.BLACK)
	grey.blend_rect(front, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	grey.adjust_bcs(1.0, 1.0, 0.0)
	grey.convert(Image.FORMAT_RGB8)
	_save(grey, 1024, "ios_tinted.png")

	# Android crops its layers to any shape, and only the middle two thirds is
	# sure to be seen.
	_save(back, 432, "android_back.png")
	_save(_inset(front, 0.74), 432, "android_front.png")
	var shape := _inset(front, 0.74)
	for y in SIZE:
		for x in SIZE:
			var c := shape.get_pixel(x, y)
			shape.set_pixel(x, y, Color(1, 1, 1, c.a * smoothstep(0.10, 0.42, c.get_luminance() / maxf(c.a, 0.01))))
	_save(shape, 432, "android_mono.png")
	_save(full, 192, "android_192.png")
	_save(full, 512, "play_512.png")

	# Shown while the game starts: the shell alone, on the start-up colour.
	_save(_inset(front, 0.5), 1024, "splash.png")

	# Desktops show the picture as it is, so it brings its own rounded corners.
	var tile := _rounded(full, 0.225)
	_save(tile, 512, "linux.png")
	_ico(tile, OUT + "windows.ico")
	var mac := _inset(tile, 824.0 / 1024.0)
	_save(mac, 1024, "macos.png")
	if OS.get_name() == "macOS":
		var folder := OS.get_temp_dir().path_join("kempu_%d.iconset" % OS.get_process_id())
		DirAccess.make_dir_absolute(folder)
		for points in [16, 32, 128, 256, 512]:
			for scale in [1, 2]:
				_sized(mac, points * scale).save_png(folder.path_join("icon_%dx%d%s.png" % [points, points, "@2x" if scale == 2 else ""]))
		OS.execute("iconutil", ["-c", "icns", folder, "-o", ProjectSettings.globalize_path(OUT + "macos.icns")])
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	quit()


func _sized(image: Image, size: int) -> Image:
	var small: Image = image.duplicate()
	small.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return small


func _save(image: Image, size: int, name: String) -> void:
	_sized(image, size).save_png(OUT + name)


## The picture made smaller, with empty space around it.
func _inset(image: Image, part: float) -> Image:
	var small := _sized(image, int(SIZE * part))
	small.convert(Image.FORMAT_RGBA8)
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var gap := (SIZE - small.get_width()) / 2
	out.blit_rect(small, Rect2i(Vector2i.ZERO, small.get_size()), Vector2i(gap, gap))
	return out


func _rounded(image: Image, radius: float) -> Image:
	var out: Image = image.duplicate()
	out.convert(Image.FORMAT_RGBA8)
	var r := SIZE * radius
	var half := SIZE / 2.0
	for y in SIZE:
		for x in SIZE:
			var d := Vector2(absf(x + 0.5 - half) - half + r, absf(y + 0.5 - half) - half + r)
			if d.x > 0.0 and d.y > 0.0:
				# A squarer corner than a plain circle, like Apple's.
				var far := pow(pow(d.x, 2.4) + pow(d.y, 2.4), 1.0 / 2.4) - r
				if far > -1.0:
					var c := out.get_pixel(x, y)
					c.a *= clampf(-far, 0.0, 1.0)
					out.set_pixel(x, y, c)
	return out


## Windows wants several sizes in one file.
func _ico(image: Image, path: String) -> void:
	var sizes := [16, 24, 32, 48, 64, 128, 256]
	var pictures: Array[PackedByteArray] = []
	for size in sizes:
		pictures.append(_sized(image, size).save_png_to_buffer())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_16(0)
	file.store_16(1)
	file.store_16(sizes.size())
	var at := 6 + 16 * sizes.size()
	for i in sizes.size():
		file.store_8(sizes[i] % 256)
		file.store_8(sizes[i] % 256)
		file.store_16(0)
		file.store_16(1)
		file.store_16(32)
		file.store_32(pictures[i].size())
		file.store_32(at)
		at += pictures[i].size()
	for picture in pictures:
		file.store_buffer(picture)


func _render(with_shell: bool, with_floor: bool) -> Image:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.transparent_bg = not with_floor
	view.positional_shadow_atlas_size = 4096
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var room := Room.new()
	view.add_child(room)
	room.sun.directional_shadow_max_distance = 6.0
	room.sun.shadow_blur = 1.6
	room.environment.glow_enabled = false
	# A little more light in the shade than in the game: icons are small.
	room.environment.ambient_light_energy *= 1.25
	if not with_floor:
		room.environment.background_mode = Environment.BG_CLEAR_COLOR
		room.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		room.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		room.environment.volumetric_fog_enabled = false
		for part in room.place.get_children():
			if part is MeshInstance3D or part is GPUParticles3D or part is CPUParticles3D:
				part.visible = false
	if with_shell:
		var shell := MeshInstance3D.new()
		shell.mesh = Materials.mesh("cowrie")
		shell.material_override = Materials.cowrie(0)
		shell.rotation = Vector3(PI, deg_to_rad(-38), 0)
		shell.scale = Vector3.ONE * 1.12
		shell.position = Vector3(-0.02, 0.23, 0.045)
		view.add_child(shell)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 26
	camera.look_at_from_position(Vector3(0, 3.35, 1.15), Vector3(0, 0.12, 0.03))
	camera.current = true
	for i in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	await process_frame
	return image

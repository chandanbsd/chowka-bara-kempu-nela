extends SceneTree
## Saves a picture of a scene. Used while tuning the look:
##   godot --path . --script tools/shot.gd -- <scene or script> <out.png> [frames] [key=value ...]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var source: Resource = load(args[0])
	var node: Node = source.instantiate() if source is PackedScene else source.new()
	var frames := int(args[2]) if args.size() > 2 else 30
	for extra in args.slice(3):
		var pair := extra.split("=")
		if pair[0] in node:
			node.set(pair[0], str_to_var(pair[1]))
	root.add_child(node)
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	quit()

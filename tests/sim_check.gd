extends SceneTree
## Statistics over many shell throws. godot --headless --path . --script tests/sim_check.gd

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var area := Rect2(3.2, -1.5, 3.2, 3.2)
	var total := 0.0
	var slowest := 0
	var longest := 0.0
	var bad := 0
	var domes := 0
	var knocks := 0
	var n := 120
	for k in n:
		var starts: Array[Transform3D] = []
		for i in 4:
			starts.append(Transform3D(Basis(Quaternion.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))), Vector3(4.6 + (i % 2) * 0.5, 1.5 + (i / 2) * 0.4, 1.2 + (i / 2) * 0.3)))
		var t := Time.get_ticks_usec()
		var sim := ShellSim.throw(starts, area, rng)
		var took := Time.get_ticks_usec() - t
		slowest = maxi(slowest, took)
		total += sim.duration
		longest = maxf(longest, sim.duration)
		knocks += sim.knocks.size()
		for i in 4:
			domes += int(sim.lands_dome_up(i))
			var end := sim.positions[i][-1]
			for j in i:
				if end.distance_to(sim.positions[j][-1]) < 0.60:
					bad += 1
			if not area.has_point(Vector2(end.x, end.z)) or absf(end.y - ShellSim.HALF.y) > 0.01:
				bad += 1
			for f in sim.positions[i].size() - 1:
				if sim.positions[i][f].distance_to(sim.positions[i][f + 1]) > 0.35 or not sim.positions[i][f].is_finite():
					bad += 1
	print("throws %d, average %.2f s, longest %.2f s, slowest to compute %.0f ms, knocks per throw %.1f, dome up %.0f%%, problems %d" % [n, total / n, longest, slowest / 1000.0, float(knocks) / n, 100.0 * domes / (n * 4), bad])
	quit()

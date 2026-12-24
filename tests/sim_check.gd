extends SceneTree
## Statistics over many shell throws, with four shells and with six, in the
## throwing areas of a wide window and of a phone held upright.
##   godot --headless --path . --script tests/sim_check.gd

var bad := 0


func _initialize() -> void:
	for count in [4, 6]:
		var beside := Rect2(3.35, -1.55, 3.2, 3.3) if count == 4 else Rect2(3.56, -1.75, 3.6, 3.7)
		for area in [beside, Rect2(-2.2, 3.60, 4.4, 3.2)]:
			_check(count, area)
	quit(1 if bad else 0)


func _check(count: int, area: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var c := area.get_center()
	var total := 0.0
	var slowest := 0
	var longest := 0.0
	var domes := 0
	var knocks := 0
	var here := 0
	var n := 120
	for k in n:
		var starts: Array[Transform3D] = []
		for i in count:
			var turn := TAU * i / count
			starts.append(Transform3D(
				Basis(Quaternion.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))),
				Vector3(c.x + cos(turn) * 0.3, 1.25 + 0.13 * (i % 2), c.y + 0.35 + sin(turn) * 0.28)))
		var t := Time.get_ticks_usec()
		var sim := ShellSim.throw(starts, area, rng)
		slowest = maxi(slowest, Time.get_ticks_usec() - t)
		total += sim.duration
		longest = maxf(longest, sim.duration)
		knocks += sim.knocks.size()
		for i in count:
			domes += int(sim.lands_dome_up(i))
			var end := sim.positions[i][-1]
			for j in i:
				if end.distance_to(sim.positions[j][-1]) < 0.60:
					here += 1
			if not area.has_point(Vector2(end.x, end.z)) or absf(end.y - ShellSim.HALF.y) > 0.01:
				here += 1
			for f in sim.positions[i].size() - 1:
				if sim.positions[i][f].distance_to(sim.positions[i][f + 1]) > 0.35 or not sim.positions[i][f].is_finite():
					here += 1
	bad += here
	print("%d shells, %.1f x %.1f: %d throws, average %.2f s, longest %.2f s, slowest to compute %.0f ms, knocks per throw %.1f, dome up %.0f%%, problems %d" % [
		count, area.size.x, area.size.y, n, total / n, longest, slowest / 1000.0, float(knocks) / n, 100.0 * domes / (n * count), here])

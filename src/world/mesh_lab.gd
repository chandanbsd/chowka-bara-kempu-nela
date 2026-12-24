class_name MeshLab
extends RefCounted
## Sculpts the game's objects from formulas. Used by tools/bake.gd, which saves
## the results into assets/meshes so the game only has to load them.

const TAU_F := 6.28318530718


## Builds a smooth grid surface from shape.call(u, v) -> Vector3, both 0..1.
## `paint` may return a Color for each point.
static func surface(nu: int, nv: int, shape: Callable, closed_v := true, flip := false, paint := Callable()) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var row := nv + 1
	for i in nu + 1:
		for j in row:
			var u := float(i) / nu
			var v := float(j) / nv
			points.append(shape.call(u, v))
			uvs.append(Vector2(u, v))
			if paint.is_valid():
				colors.append(paint.call(u, v))
	var centre := Vector3.ZERO
	for p in points:
		centre += p
	centre /= points.size()
	for i in nu + 1:
		for j in row:
			var up := points[mini(i + 1, nu) * row + j] - points[maxi(i - 1, 0) * row + j]
			var jp := j + 1
			var jm := j - 1
			if closed_v:
				jp = 1 if j == nv else j + 1
				jm = nv - 1 if j == 0 else j - 1
			else:
				jp = mini(jp, nv)
				jm = maxi(jm, 0)
			var side := points[i * row + jp] - points[i * row + jm]
			var n := side.cross(up)
			if n.length_squared() < 1e-14:
				n = (points[i * row + j] - centre) * (-1.0 if flip else 1.0)
			normals.append(n.normalized() * (-1.0 if flip else 1.0))
	for i in nu:
		for j in nv:
			var a := i * row + j
			var b := a + row
			if flip:
				indices.append_array([a, a + 1, b, a + 1, b + 1, b])
			else:
				indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Spins a profile of (radius, height) points around the Y axis.
static func lathe(profile: PackedVector2Array, segments := 96, smooth_steps := 8) -> ArrayMesh:
	var curve := PackedVector2Array()
	for i in profile.size() - 1:
		var p0 := profile[maxi(i - 1, 0)]
		var p1 := profile[i]
		var p2 := profile[i + 1]
		var p3 := profile[mini(i + 2, profile.size() - 1)]
		for k in smooth_steps:
			curve.append(p1.cubic_interpolate(p2, p0, p3, float(k) / smooth_steps))
	curve.append(profile[-1])
	var last := curve.size() - 1
	return surface(last, segments, func(u: float, v: float) -> Vector3:
		var c := curve[roundi(u * last)]
		return Vector3(cos(v * TAU_F) * maxf(c.x, 0.0), c.y, -sin(v * TAU_F) * maxf(c.x, 0.0)))


## A money cowrie one unit long. X is the long axis, the dome faces +Y and the
## toothed mouth faces -Y. Centred so it rests at the same height either way up.
## Vertex colour: r = depth inside the mouth, g = lip and teeth.
static func cowrie(nu := 150, nv := 240) -> ArrayMesh:
	return surface(nu, nv,
		func(u: float, v: float) -> Vector3: return _cowrie_point(u, v)[0],
		true, true,
		func(u: float, v: float) -> Color: return _cowrie_point(u, v)[1])


const COWRIE_TOP := 0.285
const COWRIE_BASE := 0.165
const COWRIE_WIDTH := 0.345


static func _cowrie_point(u: float, v: float) -> Array:
	var theta := PI * clampf(u, 0.0, 1.0)
	var x := -cos(theta)
	var s := sin(theta)
	var w := v * 2.0 - 1.0
	var side := signf(w)
	var a := absf(w)
	# Fuller at one end, with the knobbly shoulders money cowries have.
	var half := COWRIE_WIDTH * pow(s, 0.82) * (1.0 + 0.13 * x)
	half += 0.030 * exp(-pow((x - 0.50) / 0.20, 2.0)) * pow(s, 0.5)
	half += 0.012 * exp(-pow((x + 0.55) / 0.22, 2.0)) * pow(s, 0.5)
	var top := COWRIE_TOP * pow(s, 0.9) * (1.0 + 0.10 * x)
	var base := COWRIE_BASE * pow(s, 0.55)
	var z := 0.0
	var y := 0.0
	var mouth := 0.0
	var lip := 0.0
	if a < 0.62:
		var t := a / 0.62
		t = 0.5 * t + 0.5 * t * t
		var across := sin(t * PI * 0.5)
		z = half * across * side
		y = -base * pow(maxf(1.0 - pow(across, 2.7), 0.0), 1.0 / 2.7)
		# The mouth: a narrow, slightly curved slit with teeth on both lips.
		var slit := 0.030 * sin(x * 1.9 + 0.35) + 0.008
		var open := 0.017 + 0.011 * smoothstep(0.1, 1.0, x) + 0.004 * smoothstep(-0.3, -1.0, x)
		var d := absf(z - slit)
		mouth = 1.0 - smoothstep(open * 0.55, open * 1.75, d)
		var dip := 0.030 * exp(-pow(d / 0.085, 2.0))
		var reach := 0.120 if z > slit else 0.100
		lip = smoothstep(open * 0.7, open * 1.6, d) * (1.0 - smoothstep(reach * 0.45, reach, d))
		lip *= smoothstep(0.0, 0.32, s)
		var teeth := cos(x * 41.0 + side * 0.6)
		teeth = signf(teeth) * pow(absf(teeth), 0.75)
		y += mouth * 0.125 * smoothstep(0.0, 0.35, s) + dip * s - lip * teeth * 0.0085
	else:
		var phi := (a - 0.62) / 0.38 * PI * 0.5
		z = half * pow(maxf(cos(phi), 0.0), 0.94) * side
		y = top * pow(maxf(sin(phi), 0.0), 0.94)
	y += (COWRIE_BASE - COWRIE_TOP) * 0.5
	return [Vector3(x * 0.5, y, z), Color(mouth, lip, 0.0)]


## Tamarind seed: a squarish, flattened, glossy lozenge.
static func tamarind(variant: int) -> ArrayMesh:
	var n := _noise(100 + variant, 0.55)
	return surface(56, 84, func(u: float, v: float) -> Vector3:
		var th := PI * u
		var ph := TAU_F * v
		var e := 0.78
		var ring := pow(sin(th), 0.9)
		var p := Vector3(_spow(cos(ph), e) * ring, _spow(cos(th), 0.95), -_spow(sin(ph), e) * ring)
		var wobble := 1.0 + 0.14 * n.get_noise_3dv(p) + 0.05 * sin(ph + variant * 1.7)
		return Vector3(p.x * 0.192 * wobble, p.y * 0.085, p.z * 0.160 * wobble), true, true)


## River pebble.
static func pebble(variant: int) -> ArrayMesh:
	var n := _noise(200 + variant, 0.5)
	return surface(56, 84, func(u: float, v: float) -> Vector3:
		var th := PI * u
		var ph := TAU_F * v
		var p := Vector3(cos(ph) * sin(th), cos(th), -sin(ph) * sin(th))
		var wobble := 1.0 + 0.22 * n.get_noise_3dv(p)
		return Vector3(p.x * 0.182, p.y * 0.110, p.z * 0.155) * wobble, true, true)


## A broken piece of glass bangle: a smooth arc with snapped ends.
static func bangle(variant: int) -> ArrayMesh:
	var arc := 2.25 + 0.30 * sin(variant * 2.1)
	var radius := 0.178
	var slant := [Vector2(0.10, 0.05), Vector2(-0.08, 0.09), Vector2(0.06, -0.11), Vector2(-0.10, -0.06)][variant % 4] as Vector2
	return surface(128, 48, func(u: float, v: float) -> Vector3:
		var ph := TAU_F * v
		var body := clampf((u - 0.03) / 0.94, 0.0, 1.0)
		# The end faces are nearly flat, with a tiny rounded lip.
		var tube := 1.0
		if u < 0.03:
			tube = pow(u / 0.03, 0.7)
		elif u > 0.97:
			tube = pow((1.0 - u) / 0.03, 0.7)
		var ang := (body - 0.5) * arc
		# Each end broke at its own slant.
		var near_end := 1.0 - smoothstep(0.0, 0.16, minf(body, 1.0 - body))
		var lean := slant if body < 0.5 else Vector2(-slant.y, slant.x)
		ang += near_end * tube * (cos(ph) * lean.x + sin(ph) * lean.y)
		var out := _spow(cos(ph), 0.72) * 0.040 * tube
		var up := _spow(sin(ph), 0.72) * 0.047 * tube
		var ring := radius + out
		return Vector3(sin(ang) * ring, up, cos(ang) * ring - radius * 0.62), true, true)


## Four-holed shirt button.
static func button() -> ArrayMesh:
	var holes: Array[Vector2] = []
	for i in 4:
		holes.append(Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * 0.046)
	return surface(150, 144, func(u: float, v: float) -> Vector3:
		var ph := TAU_F * v
		var r := 0.0
		var y := 0.0
		if u < 0.62:
			r = u / 0.62 * 0.150
			# Dished middle rising to a rounded rim.
			y = 0.020 + 0.020 * smoothstep(0.085, 0.125, r) - 0.006 * (1.0 - smoothstep(0.0, 0.085, r))
			var at := Vector2(cos(ph), sin(ph)) * r
			for h in holes:
				y -= 0.052 * (1.0 - smoothstep(0.0135, 0.0205, at.distance_to(h)))
		elif u < 0.86:
			var a := (u - 0.62) / 0.24 * PI
			r = 0.150 + 0.020 * sin(a)
			y = 0.040 * (0.5 + 0.5 * cos(a)) * 2.0 - 0.040
			y = lerpf(0.040, -0.036, (1.0 - cos(a)) * 0.5)
		else:
			r = (1.0 - u) / 0.14 * 0.150
			y = -0.036
		return Vector3(cos(ph) * r, y, -sin(ph) * r), true, true)


static func _spow(value: float, power: float) -> float:
	return signf(value) * pow(absf(value), power)


static func _noise(noise_seed: int, frequency: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = noise_seed
	n.frequency = frequency
	n.fractal_octaves = 1
	return n

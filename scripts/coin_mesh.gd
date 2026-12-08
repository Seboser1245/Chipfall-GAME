class_name CoinMesh
extends RefCounted
## Builds a beveled casino chip procedurally, with UVs so the face texture can
## be applied. The most numerous object in the game should not depend on an
## imported model, and a smooth-shaded puck reads far better at this density
## than a decimated scan.

static func build(radius: float = 0.109, thickness: float = 0.023, segments: int = 14) -> ArrayMesh:
	var half := thickness * 0.5
	var bevel := minf(thickness * 0.4, radius * 0.12)
	var flat := radius - bevel

	# Profile in the (radius, height) plane: top face -> chamfer -> rim ->
	# chamfer -> bottom face. Revolved around Y.
	var profile := PackedVector2Array([
		Vector2(0.0, half),
		Vector2(flat, half),
		Vector2(radius, half - bevel),
		Vector2(radius, -half + bevel),
		Vector2(flat, -half),
		Vector2(0.0, -half),
	])

	var normals: Array[Vector2] = []
	for i in profile.size():
		var n := Vector2.ZERO
		if i > 0:
			var d := profile[i] - profile[i - 1]
			n += Vector2(-d.y, d.x).normalized()
		if i < profile.size() - 1:
			var d2 := profile[i + 1] - profile[i]
			n += Vector2(-d2.y, d2.x).normalized()
		normals.append(n.normalized())

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in profile.size() - 1:
		var p0 := profile[i]
		var p1 := profile[i + 1]
		var planar := i == 0 or i == 4
		for s in segments:
			var a0 := TAU * float(s) / float(segments)
			var a1 := TAU * float(s + 1) / float(segments)
			var c0 := cos(a0)
			var s0 := sin(a0)
			var c1 := cos(a1)
			var s1 := sin(a1)

			var A := Vector3(p0.x * c0, p0.y, p0.x * s0)
			var B := Vector3(p0.x * c1, p0.y, p0.x * s1)
			var C := Vector3(p1.x * c1, p1.y, p1.x * s1)
			var D := Vector3(p1.x * c0, p1.y, p1.x * s0)

			var nA := Vector3(normals[i].x * c0, normals[i].y, normals[i].x * s0)
			var nB := Vector3(normals[i].x * c1, normals[i].y, normals[i].x * s1)
			var nC := Vector3(normals[i + 1].x * c1, normals[i + 1].y, normals[i + 1].x * s1)
			var nD := Vector3(normals[i + 1].x * c0, normals[i + 1].y, normals[i + 1].x * s0)

			# top cap maps the full face; the bottom cap is mirrored; the rim and
			# chamfers sample the dark border of the same texture.
			var uvA: Vector2
			var uvB: Vector2
			var uvC: Vector2
			var uvD: Vector2
			if planar:
				var sign_y := -1.0 if i == 4 else 1.0
				uvA = _uv_planar(A, radius, sign_y)
				uvB = _uv_planar(B, radius, sign_y)
				uvC = _uv_planar(C, radius, sign_y)
				uvD = _uv_planar(D, radius, sign_y)
			else:
				uvA = Vector2(a0 / TAU, 0.035)
				uvB = Vector2(a1 / TAU, 0.035)
				uvC = Vector2(a1 / TAU, 0.035)
				uvD = Vector2(a0 / TAU, 0.035)

			if p0.x <= 0.0001:
				_vert(st, A, nA, uvA)
				_vert(st, D, nD, uvD)
				_vert(st, C, nC, uvC)
			elif p1.x <= 0.0001:
				_vert(st, A, nA, uvA)
				_vert(st, D, nD, uvD)
				_vert(st, B, nB, uvB)
			else:
				_vert(st, A, nA, uvA)
				_vert(st, C, nC, uvC)
				_vert(st, B, nB, uvB)
				_vert(st, A, nA, uvA)
				_vert(st, D, nD, uvD)
				_vert(st, C, nC, uvC)

	return st.commit()


static func _uv_planar(p: Vector3, radius: float, sign_y: float) -> Vector2:
	return Vector2(
		0.5 + (p.x / (2.0 * radius)),
		0.5 + sign_y * (p.z / (2.0 * radius)))


static func _vert(st: SurfaceTool, pos: Vector3, nrm: Vector3, uv: Vector2) -> void:
	st.set_normal(nrm)
	st.set_uv(uv)
	st.add_vertex(pos)

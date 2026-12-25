extends RefCounted

# Index the finished terrain once. Both ledge measurements and blast decals
# need neighboring faces across material and sector boundaries.
const CELL := 6.0
var points: PackedVector3Array
var cells := {}


func _init(mesh: Mesh, transform: Transform3D) -> void:
	points = transform * mesh.get_faces()
	for i in range(0, points.size(), 3):
		var low := Vector3i((points[i].min(points[i+1]).min(points[i+2]) / CELL).floor())
		var high := Vector3i((points[i].max(points[i+1]).max(points[i+2]) / CELL).floor())
		for x in range(low.x, high.x+1):
			for y in range(low.y, high.y+1):
				for z in range(low.z, high.z+1):
					var key := Vector3i(x,y,z)
					if not cells.has(key):
						cells[key] = []
					cells[key].append(i)


func nearby(point: Vector3, radius: float) -> Dictionary:
	var low := Vector3i(((point - Vector3.ONE * radius) / CELL).floor())
	var high := Vector3i(((point + Vector3.ONE * radius) / CELL).floor())
	var result := {}
	for x in range(low.x, high.x+1):
		for y in range(low.y, high.y+1):
			for z in range(low.z, high.z+1):
				for i in cells.get(Vector3i(x,y,z), []):
					result[i] = true
	return result


# Slice the walkway across a horizontal axis. Join only touching, walkable
# paved segments (abs(n.y) >= 0.85, matching paved_ledges and excluding the
# sculpted wall-to-floor bevel!) at the pickup's elevation.
func ramp_span(pos: Vector3, across: Vector3) -> Vector2:
	if across.length() < 0.025:
		return Vector2(INF, -INF)
	across = across.normalized()
	var along := across.cross(Vector3.UP)
	var spans: Array[Vector2] = []
	for i in nearby(pos, 14.0):
		var a := points[i] - pos
		var b := points[i+1] - pos
		var c := points[i+2] - pos
		var n := (b-a).cross(c-a).normalized()
		if absf(n.y) < 0.85:
			continue
		var ends := PackedFloat32Array()
		var tri := [a,b,c]
		for j in 3:
			var start: Vector3 = tri[j]
			var end: Vector3 = tri[(j+1)%3]
			var d := start.dot(along)
			var e := end.dot(along)
			if absf(d) < 0.0001:
				ends.append(start.dot(across))
			if d * e < 0:
				ends.append(start.lerp(end, d / (d-e)).dot(across))
		if ends.size() < 2:
			continue
		ends.sort()
		var span := Vector2(ends[0], ends[-1])
		var closest := clampf(0.0, span.x, span.y)
		if absf(n.dot(a - across * closest) / n.y) <= 0.48:
			spans.append(span)
	if spans.is_empty():
		return Vector2(INF, -INF)
	spans.sort()
	# Merge overlapping/adjacent triangle chords into contiguous walkway intervals,
	# then pick the interval containing (or closest within 0.65m of) the pickup!
	var merged: Array[Vector2] = []
	var cur := spans[0]
	for k in range(1, spans.size()):
		var sp := spans[k]
		if sp.x <= cur.y + 0.16:
			cur.y = maxf(cur.y, sp.y)
		else:
			merged.append(cur)
			cur = sp
	merged.append(cur)
	var best := Vector2(INF, -INF)
	var best_gap := INF
	for seg in merged:
		var gap := 0.0
		if 0.0 < seg.x:
			gap = seg.x
		elif 0.0 > seg.y:
			gap = -seg.y
		if gap <= 0.65 and gap < best_gap:
			best_gap = gap
			best = seg
	return best


func ramp_center(pos: Vector3, across: Vector3) -> Vector3:
	if across.length() < 0.025:
		return Vector3.INF
	var dir := Vector3(across.x, 0.0, across.z)
	if dir.length() < 0.025:
		return Vector3.INF
	dir = dir.normalized()
	var span := ramp_span(pos, dir)
	var width := span.y - span.x
	if not is_finite(span.x) or width < 1.3 or width > 13.0:
		return Vector3.INF
	var shift := (span.x + span.y) * 0.5
	if absf(shift) < 0.18:
		return pos
	return pos + dir * shift


# Find the narrowest cross-walkway chord at `pos` across 12 azimuth angles so curved
# ramps and organic rock noise on floor normals never misalign the cross axis!
func narrowest_center(pos: Vector3, preferred_across: Vector3 = Vector3.ZERO) -> Vector3:
	var best_dir := Vector3.ZERO
	var best_span := Vector2(INF, -INF)
	var best_score := INF
	var pref := Vector3(preferred_across.x, 0.0, preferred_across.z)
	var has_pref: bool = pref.length() >= 0.1
	if has_pref:
		pref = pref.normalized()
	for i in 12:
		var angle: float = float(i) * PI / 12.0
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var span: Vector2 = ramp_span(pos, dir)
		var width: float = span.y - span.x
		if not is_finite(span.x) or width < 1.3 or width > 11.5:
			continue
		# Require that perpendicular to `dir` (along the walkway) is wider than the cross width
		# (or at least 4.5m along a curving ramp) so open courtyards aren't shifted!
		var along_dir := Vector3(-dir.z, 0.0, dir.x)
		var along_span: Vector2 = ramp_span(pos, along_dir)
		var length: float = along_span.y - along_span.x
		if not is_finite(along_span.x) or (length < width * 1.25 and length < 4.5):
			continue
		var align_bonus: float = absf(dir.dot(pref)) if has_pref else 1.0
		var score: float = width / maxf(0.45, align_bonus)
		if score < best_score:
			best_score = score
			best_dir = dir
			best_span = span
	if best_dir == Vector3.ZERO:
		return Vector3.INF
	var shift: float = (best_span.x + best_span.y) * 0.5
	if absf(shift) < 0.18:
		return pos
	return pos + best_dir * shift


# Synchronously sample the real walkable ground Y at `xz` near `ref_y` so sloped pool banks
# can drape seamlessly down from the actual sculpted canyon floor & rolling hills into the water.
func sample_floor_y(xz: Vector2, ref_y: float, max_above: float = 1.65) -> float:
	var best_y: float = -INF
	var probe := Vector3(xz.x, ref_y + 0.4, xz.y)
	for i in nearby(probe, 3.2):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var c: Vector3 = points[i + 2]
		var n: Vector3 = (b - a).cross(c - a)
		if n.length_squared() < 1e-6:
			continue
		n = n.normalized()
		if absf(n.y) < 0.60:
			continue
		var v0 := Vector2(b.x - a.x, b.z - a.z)
		var v1 := Vector2(c.x - a.x, c.z - a.z)
		var v2 := Vector2(xz.x - a.x, xz.y - a.z)
		var denom: float = v0.x * v1.y - v1.x * v0.y
		if absf(denom) < 1e-6:
			continue
		var inv_d: float = 1.0 / denom
		var u: float = (v2.x * v1.y - v1.x * v2.y) * inv_d
		var v: float = (v0.x * v2.y - v2.x * v0.y) * inv_d
		if u < -0.02 or v < -0.02 or (u + v) > 1.02:
			continue
		var y: float = a.y + u * (b.y - a.y) + v * (c.y - a.y)
		if y >= ref_y - 0.10 and y <= ref_y + max_above and y > best_y:
			best_y = y
	return best_y



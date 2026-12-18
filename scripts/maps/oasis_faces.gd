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


# Slice the slope across its grade. Join only touching, walkable segments
# at the pickup's elevation, never the floor below or a deck overhead.
func ramp_center(pos: Vector3, across: Vector3) -> Vector3:
	if across.length() < 0.025:
		return Vector3.INF
	across = across.normalized()
	var along := across.cross(Vector3.UP)
	var spans: Array[Vector2] = []
	for i in nearby(pos, 12.0):
		var a := points[i] - pos
		var b := points[i+1] - pos
		var c := points[i+2] - pos
		var n := (b-a).cross(c-a).normalized()
		if absf(n.y) < 0.8:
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
		var closest := clampf(0, span.x, span.y)
		if absf(n.dot(a - across * closest) / n.y) <= 0.32:
			spans.append(span)
	spans.sort()
	var left := INF
	var right := -INF
	for span in spans:
		if span.x > right + 0.08:
			if left <= 0.05 and right >= -0.05:
				break
			left = span.x
		right = maxf(right, span.y)
	if left > 0.05 or right < -0.05 or right-left < 1.4 or right-left > 12:
		return Vector3.INF
	var shift := (left+right) * 0.5
	if absf(shift) < 0.20:
		return pos
	return pos + across * shift

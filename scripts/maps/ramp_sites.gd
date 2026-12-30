extends RefCounted

# Work on the original OBJ before the rock pass rounds the recess edges.
# Group contiguous, coplanar slopes. Measure in ramp coordinates so
# neither the map origin nor the compass direction matters.
static func find(groups: Dictionary, vertices: Array[Vector3], space: PhysicsDirectSpaceState3D = null) -> Array:
	var original := _m10(groups,vertices)
	if not original.is_empty():
		return original
	var slopes := []
	var neighbors := {}
	var switches := []
	var landings := []
	for key: String in groups:
		var material := key.to_lower()
		var metal := false
		var button := false
		for tag in ["met","deck","grt","cat","bridg","grate","fstud","mach","haz","pipe","rust","fgril"]:
			metal = metal or material.contains(tag)
		for tag in ["btn","sw_","switch","swt","dor","door","base4","t_8","tclin","trim","ceil","cyl"]:
			button = button or material.contains(tag)
		for tri in groups[key]:
			var a := vertices[tri[0]]
			var b := vertices[tri[2]]
			var c := vertices[tri[4]]
			var normal := (c-a).cross(b-a).normalized()
			if metal and absf(normal.y) > 0.999:
				landings.append([a,b,c])
			if (button or metal) and absf(normal.y) < 0.05 and not normal.is_zero_approx():
				# Either triangle of the rectangular inset spans its full bounds.
				var lo := a.min(b).min(c)
				var hi := a.max(b).max(c)
				var size := hi-lo
				var w := size.slide(Vector3.UP).length()
				if size.y >= 0.35 and size.y <= 2.6 and absf(w/size.y-1.0) < 0.35:
					switches.append([(hi+lo)*0.5,normal.slide(Vector3.UP).normalized(),button])
			if absf(normal.y) > 0.55 and absf(normal.y) < 0.999:
				for point in [a,b,c]:
					if not neighbors.has(point):
						neighbors[point] = []
					neighbors[point].append(slopes.size())
				slopes.append([normal if normal.y > 0 else -normal,[a,b,c],metal])
	var best := []
	var score := -INF
	var visited := {}
	for i in slopes.size():
		if visited.has(i):
			continue
		visited[i] = true
		var seed: Array = slopes[i]
		var n: Vector3 = seed[0]
		var points: Array = seed[1]
		var industrial: bool = seed[2]
		var index := 0
		while index < points.size():
			var p: Vector3 = points[index]
			index += 1
			for j in neighbors[p]:
				if not visited.has(j) and industrial == slopes[j][2] and n.dot(slopes[j][0]) > 0.9999:
					visited[j] = true
					points.append_array(slopes[j][1])
		var down := Vector3(n.x,0,n.z).normalized()
		var side := down.cross(Vector3.UP)
		var start := INF
		var end := -INF
		var left := INF
		var right := -INF
		for p: Vector3 in points:
			start = minf(start,down.dot(p))
			end = maxf(end,down.dot(p))
			left = minf(left,side.dot(p))
			right = maxf(right,side.dot(p))
		var length := end-start
		var width := right-left
		if length < 4 or width < 1.5 or width > 12:
			continue
		var grade := down + Vector3.DOWN * down.dot(n)/n.y
		var top: Vector3 = points[0]
		top += grade * (start-down.dot(top)) + side * ((left+right)*0.5-side.dot(top))
		var wall := _upper_switch(switches,landings,top)
		if wall.is_empty():
			continue
		var ports := _openings(vertices,top,grade,side,width,length)
		if ports.size() != 6 and industrial and space:
			ports = _scan_recesses(space,top,grade,side,width,length)
		if ports.size() != 6:
			continue
		var rank := (30.0 if industrial else 0.0) - float(wall[2])
		if rank > score:
			score = rank
			var center: Vector3 = wall[0]
			var facing: Vector3 = wall[1]
			if space:
				# A sculpted lip can project past the source square. Seat the
				# plate on the finished collision surface, facing the landing.
				var hit := _ray(space,center+facing*0.85,center-facing*0.2)
				if not hit.is_empty() and hit.collider is StaticBody3D:
					center = hit.position
			best = ["ramp_grid",center+facing*0.085,facing,ports]
	return best


static func _upper_switch(switches: Array, landings: Array, top: Vector3) -> Array:
	var best := []
	var cost := INF
	for face in switches:
		var center: Vector3 = face[0]
		if center.distance_to(top) > 20 or center.y < top.y - 0.2:
			continue
		# The upper passage can run across the ramp, one floor above it.
		# Determine the exposed side from the actual level deck, not the slope.
		for floor_tri in landings:
			var height: float = center.y - floor_tri[0].y
			if height < 0.55 or height > 2.7:
				continue
			for sign_value in [1.0,-1.0]:
				var normal: Vector3 = face[1]*sign_value
				var probe := center + normal * 0.85
				var a: Vector3 = floor_tri[0]
				var b: Vector3 = floor_tri[1]
				var c: Vector3 = floor_tri[2]
				if not Geometry2D.is_point_in_polygon(Vector2(probe.x,probe.z),PackedVector2Array([
						Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)])):
					continue
				var distance := center.distance_to(top) + absf(height-1.55) + (0.0 if face[2] else 12.0)
				if distance < cost:
					cost = distance
					best = [center,normal,cost]
	return best


# Find the four corners of each rectangular mouth. The back of a recess
# can be sky or an invisible adjoin, so use the original vertex list.
static func _openings(vertices: Array[Vector3], top: Vector3, grade: Vector3, side: Vector3, width: float, length: float) -> PackedVector3Array:
	var down := grade.slide(Vector3.UP)
	var corners := {}
	for p in vertices:
		var rel := p-top
		var t := rel.dot(down)
		var x := rel.dot(side)
		var h := rel.y-grade.y*t
		if absf(absf(x)-width*0.5) > 0.65 or t < -0.3 or t > length+0.3 or h < -0.3 or h > 3.8:
			continue
		corners[Vector3i((Vector3(x,rel.y,t)*50).round())] = Vector3(x,rel.y,t)
	var mouths := []
	for a: Vector3 in corners.values():
		for b: Vector3 in corners.values():
			var size := b-a
			if absf(size.x) > 0.035 or size.y < 0.35 or size.y > 3.4 or size.z < 0.3 or size.z > 3.6:
				continue
			if not corners.has(Vector3i((Vector3(a.x,a.y,b.z)*50).round())) or not corners.has(Vector3i((Vector3(a.x,b.y,a.z)*50).round())):
				continue
			var mid := (a+b)*0.5
			var height := mid.y-grade.y*mid.z
			if height > 0.25 and height < 2.5:
				mouths.append(mid)
	mouths.sort_custom(func(a: Vector3,b: Vector3): return a.z < b.z)
	var result := PackedVector3Array()
	var last := -INF
	for mouth: Vector3 in mouths:
		if mouth.z-last < 0.55:
			continue
		for other: Vector3 in mouths:
			if mouth.x*other.x >= 0 or absf(mouth.y-other.y) > 0.16 or absf(mouth.z-other.z) > 0.16:
				continue
			for end: Vector3 in [mouth,other]:
				result.append(top + side*end.x + Vector3.UP*end.y + down*end.z)
			last = mouth.z
			break
	return result


static func _ray(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start,end)
	var excluded: Array[RID] = []
	for player in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("players"):
		excluded.append(player.get_rid())
	query.exclude = excluded
	return space.intersect_ray(query)


# A split or slanted opening can lack four matching OBJ corners. Scan for
# paired gaps in the finished walls instead of guessing percentages.
static func _scan_recesses(space: PhysicsDirectSpaceState3D, top: Vector3, grade: Vector3, side: Vector3, width: float, length: float) -> PackedVector3Array:
	var count := clampi(ceili(length/0.12),24,320)
	var half := width*0.5
	for h: float in [1.0,1.35,0.7]:
		var ports := PackedVector3Array()
		var start := -1
		for i in count+1:
			var middle := top + grade*(length*i/count) + Vector3.UP*h
			var open := i < count
			for sign_value in [-1,1]:
				var hit := _ray(space,middle,middle+side*(half+0.22)*sign_value)
				if not hit.is_empty():
					open = false
					break
			if open and start < 0:
				start = i
			elif not open and start >= 0:
				var span := length*(i-start)/count
				if span > 0.3 and span < 3.6:
					var center := top + grade*(length*(start+i-1)/(2*count)) + Vector3.UP*h
					ports.append(center - side*half)
					ports.append(center + side*half)
				start = -1
		if ports.size() == 6:
			return ports
	return PackedVector3Array()


# m10 has a unique inset switch and two different recess materials. The
# grille widens downhill. Each mouth's corners line up vertically with
# two vertices on the grille, even on the angled side.
static func _m10(groups: Dictionary, vertices: Array[Vector3]) -> Array:
	var parts := {}
	for key: String in groups:
		var tag := key.to_lower().get_file().get_basename()
		if tag not in ["00t_8","00tclin","13fgril","00_base4","00wglyf2"]:
			continue
		var points := {}
		for tri in groups[key]:
			for i in [0,2,4]:
				points[vertices[tri[i]]] = true
		parts[tag] = points.keys()
	if parts.size() != 5 or parts["00t_8"].size() != 4:
		return []
	var face := _bounds(parts["00t_8"]).get_center()
	var rim := _bounds(parts["00tclin"])
	var facing := face.direction_to(rim.get_center()).slide(Vector3.UP).normalized()
	if facing.is_zero_approx():
		return []
	var panel := rim.get_center() + facing*(rim.size.dot(facing.abs())*0.5 + 0.065)
	var levels := {}
	for tag in ["00_base4","00wglyf2"]:
		var columns := {}
		for corner: Vector3 in parts[tag]:
			for deck: Vector3 in parts["13fgril"]:
				if (corner-deck).slide(Vector3.UP).length() < 0.01:
					if not columns.has(deck):
						columns[deck] = []
					columns[deck].append(corner)
					break
		if columns.size() != 6:
			return []
		for deck: Vector3 in columns:
			var center := _bounds(columns[deck]).get_center()
			var level := roundi(center.y*100)
			if not levels.has(level):
				levels[level] = {}
			if not levels[level].has(tag):
				levels[level][tag] = []
			levels[level][tag].append([center,deck])
	if levels.size() != 3:
		return []
	var heights := levels.keys()
	heights.sort()
	heights.reverse()
	var ports := PackedVector3Array()
	var path := PackedVector3Array()
	for h in heights:
		for tag in ["00_base4","00wglyf2"]:
			var pair: Array = levels[h].get(tag,[])
			if pair.size() != 2:
				return []
			ports.append((pair[0][0]+pair[1][0])*0.5)
			path.append((pair[0][1]+pair[1][1])*0.5 + Vector3.UP*1.1)
	return ["ramp_grid",panel,facing,ports,path]


static func _bounds(points: Array) -> AABB:
	var bounds := AABB(points[0],Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	return bounds

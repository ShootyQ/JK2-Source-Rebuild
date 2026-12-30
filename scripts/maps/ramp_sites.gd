extends RefCounted

# Work on the original OBJ before the rock pass rounds the recess edges.
# Group contiguous, coplanar slopes. Measure in ramp coordinates so
# neither the map origin nor the compass direction matters.
static func find(groups: Dictionary, vertices: Array[Vector3]) -> Array:
	var slopes := []
	var neighbors := {}
	var switches: Array[Vector3] = []
	for key: String in groups:
		var material := key.to_lower()
		var metal := false
		var button := false
		for tag in ["met","deck","grt","cat","bridg","grate","fstud","mach","haz","pipe","rust","fgril"]:
			metal = metal or material.contains(tag)
		for tag in ["btn","sw_","switch","swt","dor","door"]:
			button = button or material.contains(tag)
		for tri in groups[key]:
			var a := vertices[tri[0]]
			var b := vertices[tri[2]]
			var c := vertices[tri[4]]
			var normal := (c-a).cross(b-a).normalized()
			if button and absf(normal.y) < 0.1:
				switches.append((a+b+c)/3.0)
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
		# Original switch textures are only a hint. An unrelated square of
		# masonry must never decide where the usable control goes.
		var near_switch := false
		for candidate in switches:
			if candidate.distance_to(top) < 10.0:
				near_switch = true
				break
		# A port leaves matching vertices on both walls, above the deck.
		var edges := [[],[]]
		for p in vertices:
			var offset := p-top
			var t := offset.dot(down)
			var x := offset.dot(side)
			var h := offset.y-grade.y*t
			if absf(absf(x)-width*0.5) < 0.22 and t >= 0 and t <= length and h > 0.08 and h < 2.9:
				edges[int(x>0)].append(t)
		var cuts: Array[float] = []
		edges[0].sort()
		for t: float in edges[0]:
			if not cuts.is_empty() and t-cuts[-1] < 0.05:
				continue
			for u: float in edges[1]:
				if absf(t-u) < 0.1:
					cuts.append(t)
					break
		var centers := PackedFloat32Array()
		for t in cuts:
			if centers.is_empty() or t-centers[-1] > minf(1.4,length/6):
				centers.append(t)
			else:
				centers[-1] = (centers[-1]+t)*0.5
		if not industrial and centers.size() != 3:
			continue
		var rank := minf(length,30) + (40 if centers.size() == 3 else 0)
		rank += (30 if industrial else 0) + (15 if near_switch else 0)
		if rank <= score:
			continue
		score = rank
		if centers.size() != 3:
			centers = PackedFloat32Array([length*0.2,length*0.5,length*0.8])
		var ports := PackedVector3Array()
		for t in centers:
			var middle := top + grade*t + Vector3.UP*0.95
			for sign_value in [-1,1]:
				ports.append(middle + side * (width*0.5-0.07)*float(sign_value))
		# Stand just inside the left deck edge looking downhill. Keep the
		# post out of the wall and the first live crossing.
		var base := top + grade*0.22 - side*maxf(0.0,width*0.5-0.55)
		best = ["ramp_grid",base + Vector3.UP*1.35,(side-down).normalized(),ports]
	return best

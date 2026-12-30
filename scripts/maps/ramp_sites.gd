extends RefCounted

# Work on the original OBJ before the rock pass rounds the recess edges.
# Group contiguous, coplanar metal slopes. Measure in ramp coordinates so
# neither the map origin nor the compass direction matters.
static func find(groups: Dictionary, vertices: Array[Vector3]) -> Array:
	var slopes := []
	var panels := []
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
			if absf(normal.y) < 0.1 and normal.length_squared() > 0.9:
				var low := a.min(b).min(c)
				var high := a.max(b).max(c)
				var size := high-low
				var aspect := size.slide(Vector3.UP).length()/maxf(0.01,size.y)
				if size.y >= 0.4 and size.length() < 3.8 and (button or (aspect > 0.65 and aspect < 1.45)):
					panels.append([(low+high)*0.5,normal.slide(Vector3.UP).normalized(),button])
			if metal and absf(normal.y) > 0.64 and absf(normal.y) < 0.999:
				slopes.append([normal if normal.y > 0 else -normal,[a,b,c]])
	var best := []
	var score := -INF
	while not slopes.is_empty():
		var seed: Array = slopes.pop_back()
		var n: Vector3 = seed[0]
		var points: Array = seed[1]
		var index := 0
		while index < points.size():
			var p: Vector3 = points[index]
			index += 1
			for j in range(slopes.size()-1,-1,-1):
				if n.dot(slopes[j][0]) > 0.9999 and p in slopes[j][1]:
					points.append_array(slopes.pop_at(j)[1])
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
		var panel := Vector3.ZERO
		var facing := Vector3.ZERO
		var distance := INF
		for candidate in panels:
			var offset: Vector3 = candidate[0]-top
			var cost := offset.length() + (0.0 if candidate[2] else 16.0)
			if offset.y > 0.25 and offset.y < 3.5 and offset.dot(down) < 2.0 and offset.length() < 14 and cost < distance:
				panel = candidate[0]
				facing = candidate[1]
				if facing.dot(offset) > 0:
					facing = -facing
				distance = cost
		if facing.is_zero_approx():
			continue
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
		var rank := length - distance + (40 if centers.size() == 3 else 0)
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
		best = ["ramp_grid",panel,facing,ports]
	return best

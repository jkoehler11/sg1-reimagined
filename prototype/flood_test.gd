extends Node
## Which ground can be reached from the start without a gate: SG1_FLOOD=x,y,z,radius;... (the map's own units) are places nobody passes; SG1_TO=x,y,z what is asked about.
var main: Node3D


func _process(_d: float) -> void:
	if not main.begun:
		return
	set_process(false)
	var nav: NavigationMesh = main.region.navigation_mesh
	var v := nav.get_vertices()
	var shut := []
	for t in OS.get_environment("SG1_FLOOD").split(";", false):
		var w := t.split_floats(",")
		shut.append([Vector3(w[0], w[2], w[1]) * 0.01, w[3] * 0.01])
	var by_edge := {}
	var middle: Array[Vector3] = []
	for i in nav.get_polygon_count():
		var p := nav.get_polygon(i)
		var m := Vector3.ZERO
		for q in p:
			m += v[q] / p.size()
		middle.append(m)
		for k in p.size():
			var a := v[p[k]].snapped(Vector3.ONE * 0.05)
			var b := v[p[(k + 1) % p.size()]].snapped(Vector3.ONE * 0.05)
			var key := [a, b] if a < b else [b, a]
			if not by_edge.has(key):
				by_edge[key] = []
			by_edge[key].append(i)
	var next := {}
	for key in by_edge:
		var mid: Vector3 = (key[0] + key[1]) / 2.0
		if shut.any(func(s): return s[0].distance_to(mid) < s[1]):
			continue
		for a in by_edge[key]:
			for b in by_edge[key]:
				if a != b:
					next.get_or_add(a, []).append(b)
	var parts := {}
	var sizes := []
	for i in middle.size():
		if parts.has(i):
			continue
		var todo := [i]
		parts[i] = sizes.size()
		var n := 0
		while todo:
			var k: int = todo.pop_back()
			n += 1
			for o in next.get(k, []):
				if not parts.has(o):
					parts[o] = sizes.size()
					todo.append(o)
		sizes.append(n)
	var near := func(at: Vector3) -> int:
		var best := 0
		for i in middle.size():
			if middle[i].distance_to(at) < middle[best].distance_to(at):
				best = i
		return best
	var asked := {"start": main.player.global_position}
	for t in OS.get_environment("SG1_TO").split(";", false):
		var w := t.split_floats(",")
		asked[t] = Vector3(w[0], w[2], w[1]) * 0.01
	for k in asked:
		var i: int = near.call(asked[k])
		print("flood %s: ground %s, part %d of %d pieces" % [k, (middle[i] * 100).round(), parts[i], sizes[parts[i]]])
	var from: int = parts[near.call(asked[OS.get_environment("SG1_FROM")] if OS.has_environment("SG1_FROM") else main.player.global_position)]
	var other: int = parts[near.call(asked.values()[-1])]
	var seen := {}                                             # what is close to the ground one comes from
	for j in middle.size():
		if parts[j] == from:
			for i in middle.size():
				if parts[i] != from and sizes[parts[i]] > 12 and middle[i].distance_squared_to(middle[j]) < 40.0:
					var d := middle[i].distance_to(middle[j])
					if not seen.has(parts[i]) or seen[parts[i]][0] > d:
						seen[parts[i]] = [d, (middle[j] * 100).round(), (middle[i] * 100).round(), sizes[parts[i]]]
	for k in seen:
		print("flood beside: part %d, %.1f m, from %s to %s, %d pieces" % ([k] + seen[k]))
	if from != other:                                          # where the two come closest
		var best := []
		for i in middle.size():
			if parts[i] == other:
				for j in range(0, middle.size()):
					if parts[j] == from and middle[i].distance_squared_to(middle[j]) < 150.0:
						best.append([middle[i].distance_to(middle[j]), (middle[j] * 100).round(), (middle[i] * 100).round()])
		best.sort_custom(func(a, b): return a[0] < b[0])
		var shown := []
		for b in best:
			if not shown.any(func(s): return s.distance_to(b[1]) < 400.0) and shown.size() < 14:
				shown.append(b[1])
				print("flood nearest %.1f m: from %s to %s" % b)
	get_tree().quit()

extends Node
## Prints how high the ground is round a place, from above and from under what lies over it: SG1_PROBE=x,y,z,step,count (the map's own units).
var main: Node3D


func _process(_d: float) -> void:
	if not main.begun:
		return
	set_process(false)
	var w := OS.get_environment("SG1_PROBE").split_floats(",")
	var space := main.get_world_3d().direct_space_state
	var n := int(w[4])
	for j in range(-n, n + 1):
		var row := "%6d " % (w[1] + j * w[3])
		for i in range(-n, n + 1):
			var at := Vector3(w[0] + i * w[3], w[2], w[1] + j * w[3]) * 0.01
			var ask := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * (OS.get_environment("SG1_DEEP").to_float() if OS.has_environment("SG1_DEEP") else 12.0), 1 | 8)
			ask.hit_from_inside = true
			var hit := space.intersect_ray(ask)
			row += "%6s" % ("." if not hit else "in" if hit["normal"] == Vector3.ZERO else str(roundi(hit["position"].y * 100)) + ("" if hit["normal"].y > 0.7 else "/"))
		print("probe ", row)
	print("probe x from %d to %d" % [w[0] - n * w[3], w[0] + n * w[3]])
	get_tree().quit()

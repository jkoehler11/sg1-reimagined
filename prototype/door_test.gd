extends Node
## Can one get past a closed door? (SG1_DOORS=1, or the tags of some doors: SG1_DOORS=Door1,Door2.) For everything that moves out of the way when an event
## comes it fills the space before the door with O'Neill's own shape, ten centimetres at a time, and says where that space runs on to the other side: beside
## the door, over it or under it. A picture of each door from both sides.
const STEP := 0.1
const RISE := 0.2
const REACH := 2.0                                         # before and behind the door
const JUMP := 2.6                                          # what he can climb without help
var main: Node3D


func _physics_process(_delta: float) -> void:
	main.player.health = main.player.FULL


func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join(name_ + ".jpg"), 0.88)


func _ready() -> void:
	await get_tree().create_timer(1.5).timeout
	main.screen.cinema(false)
	var asked := OS.get_environment("SG1_DOORS").to_lower()
	var tags: Array = main.movers.keys() if asked == "1" else Array(asked.split(","))
	var cam := Camera3D.new()
	cam.fov = 75.0
	main.add_child(cam)
	for tag in tags:
		if tag == "" or not main.movers.has(tag):
			continue
		var box := AABB()
		var ours := []
		for x in main.movers[tag]:
			var b: AABB = x["body"].global_transform * main.bounds(x["body"])
			box = b if ours.is_empty() else box.merge(b)
			ours.append(x["body"])
			ours.append_array(x["body"].find_children("*", "CollisionObject3D", true, false))
		var across := maxf(box.size.x, box.size.z)
		if box.size.y < 1.6 or across < 1.2 or minf(box.size.x, box.size.z) > across * 0.5:
			print("piece door %s: %.1f x %.1f x %.1f m is no door" % [tag, box.size.x, box.size.y, box.size.z])
			continue
		check(tag, box, box.size.x > box.size.z, ours)
		shots(tag, box, box.size.x > box.size.z)
		var out := Vector3.BACK if box.size.x > box.size.z else Vector3.RIGHT
		for side in [-1, 1]:
			cam.global_position = Vector3(box.get_center().x, box.position.y + 1.8, box.get_center().z) + out * side * 6.0
			cam.look_at(Vector3(box.get_center().x, box.position.y + 1.8, box.get_center().z))
			cam.make_current()
			main.screen.hide()
			await get_tree().create_timer(0.4).timeout
			await shot("%s-%s" % [tag, "a" if side < 0 else "b"])
	get_tree().quit()


func check(tag: String, box: AABB, wide_x: bool, ours: Array) -> void:
	var space := main.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()                        # crouched: the least room he needs
	shape.radius = 0.32
	shape.height = 1.2
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.collision_mask = 1 | 8 | main.HOLDS_PLAYER
	var across := box.size.x if wide_x else box.size.z
	var mid := box.get_center()
	var ray := PhysicsRayQueryParameters3D.create(mid + (Vector3.BACK if wide_x else Vector3.RIGHT) * -REACH, Vector3(mid.x, box.position.y - 2.0, mid.z) + (Vector3.BACK if wide_x else Vector3.RIGHT) * -REACH, 1)
	var hit := space.intersect_ray(ray)
	var floor_: float = hit["position"].y if hit else box.position.y
	var size := "door %s at (%.0f, %.0f, %.0f), %.1f wide, %.1f high" % [tag, mid.x, floor_, mid.z, across, box.end.y - floor_]
	ask.exclude = [main.player.get_rid()] + ours.map(func(b): return b.get_rid())
	if past(space, ask, mid, floor_, across, wide_x, JUMP).is_empty():      # with the door gone there must be a way, or this measures nothing
		print("piece %s: no way even without the door" % size)
		return
	ask.exclude = [main.player.get_rid()]
	var low := past(space, ask, mid, floor_, across, wide_x, JUMP)
	var high := low if low else past(space, ask, mid, floor_, across, wide_x, 4.0)
	if high:
		var xs := high.map(func(c): return c.x * STEP)
		var ys := high.map(func(c): return c.y * RISE)
		print("piece %s: OPEN, one passes %.1f to %.1f m from its middle with the feet %.1f to %.1f m up%s" % [size, xs.min(), xs.max(), ys.min(), ys.max(), "" if low else " (only if he could climb that)"])
	else:
		print("piece %s: shut" % size)


## The places in the plane of the door through which the space before it runs on to the other side.
func past(space: PhysicsDirectSpaceState3D, ask: PhysicsShapeQueryParameters3D, mid: Vector3, floor_: float, across: float, wide_x: bool, high: float) -> Array:
	var n := int(ceilf((across / 2 + 3.0) / STEP))
	var deep := int(REACH / STEP)
	var top := int(high / RISE)
	var tall: float = ask.shape.height / 2 + 0.06
	var free := {}
	var open := func(c: Vector3i) -> bool:
		if not free.has(c):
			var a := c.x * STEP
			var l := c.z * STEP
			ask.transform = Transform3D(Basis.IDENTITY, Vector3(mid.x + (a if wide_x else l), floor_ + tall + c.y * RISE, mid.z + (l if wide_x else a)))
			free[c] = space.intersect_shape(ask, 1).is_empty() and ground(space, ask.transform.origin)
		return free[c]
	var seen := {}
	var todo: Array[Vector3i] = []
	for x in range(-n, n + 1):                                # he stands before it, not outside of the corridor
		var c := Vector3i(x, 0, -deep)
		if absf(x * STEP) < across / 2 - 0.4 and open.call(c):
			todo.append(c)
			seen[c] = true
	var there := false
	while todo:
		var c: Vector3i = todo.pop_back()
		there = there or c.z == deep
		for d in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var e: Vector3i = c + d
			if absi(e.x) > n or e.y < 0 or e.y > top or absi(e.z) > deep or seen.has(e) or not open.call(e):
				continue
			seen[e] = true
			todo.append(e)
	return seen.keys().filter(func(c): return c.z == 0) if there else []


## Is there ground to stand on? Outside of the rooms there is none, or only the back of something.
func ground(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 5.0, 1)
	ray.hit_back_faces = false
	var hit := space.intersect_ray(ray)
	return not hit.is_empty() and hit["normal"].y > 0.6


## How many of a row of shots across a grille get through.
func shots(tag: String, box: AABB, wide_x: bool) -> void:
	var space := main.get_world_3d().direct_space_state
	var out := Vector3.BACK if wide_x else Vector3.RIGHT
	var along := Vector3.RIGHT if wide_x else Vector3.BACK
	var across := box.size.x if wide_x else box.size.z
	var mid := Vector3(box.get_center().x, box.position.y + 1.4, box.get_center().z)
	for mask in [[1 | 4, "bullets"], [1 | 4 | 256, "bolts"]]:
		var through := 0
		for i in 50:
			var at := mid + along * across * (i / 49.0 - 0.5) * 0.9
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at - out, at + out, mask[0])).is_empty():
				through += 1
		print("piece door %s: %d of 50 %s get through" % [tag, through, mask[1]])

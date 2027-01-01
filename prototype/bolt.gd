extends Node3D
## A bolt of the staff weapon: 1,200 units a second for three seconds.

const Kinds := preload("res://kinds.gd")
var main: Node3D
var own := {}                                              # what kinds.gd says of this one
var owner_: Node3D
var team := 1
var way := Vector3.FORWARD
var life := 3.0
var prey: Node3D
var kind := "staff"
var speed := 12.0
var damage := 100.0
var glow := Color(1, 0.55, 0.2)


func _ready() -> void:
	var m := MeshInstance3D.new()
	var ball := SphereMesh.new()
	if kind == "zat":                                         # 3,000 units a second
		speed = 30.0
		glow = Color(0.35, 0.6, 1.0)
	elif owner_ and owner_ == main.player:
		speed = 24.0                                           # the original's, charged, flies faster than the Jaffa's
	if Kinds.BOLTS.has(kind):
		own = Kinds.BOLTS[kind]
		speed = own["speed"]
		damage = own["damage"]
		glow = own["glow"]
		life = 5.0
	ball.radius = 0.045 if kind == "zat" else 0.09
	ball.height = 0.7 if kind == "zat" else 0.45
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color(1.6, 3.4, 9.0) if kind == "zat" else Color(7, 3.2, 0.9)
	if own:
		ball.radius = own["size"][0]
		ball.height = own["size"][1]
		look.albedo_color = own["core"]
	ball.material = look
	m.mesh = ball
	add_child(m)
	m.quaternion = Quaternion(Vector3.UP, way)
	var l := OmniLight3D.new()
	l.light_color = glow
	l.light_energy = 3.0
	l.omni_range = 5.0
	l.light_volumetric_fog_energy = 3.0
	add_child(l)


func _physics_process(delta: float) -> void:
	life -= delta
	var to := global_position + way * speed * delta
	if kind == "stinger" and is_instance_valid(prey) and prey.is_inside_tree():      # it follows what it was locked on
		way = way.slerp((prey.global_position - global_position).normalized(), clampf(delta * 3.0, 0.0, 1.0)).normalized()
	if kind == "bomb":
		way = (way * speed + Vector3.DOWN * 9.0 * delta).normalized()
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to, 1 | (2 | 16 if team == 1 else 4 | 256 | (512 if kind == "zat" else 0))))
	if hit:
		if main.mission:
			main.mission.struck(hit["position"], kind, str(owner_.get("file")) if is_instance_valid(owner_) else "")
		if hit["collider"].get("whose"):
			hit["collider"] = hit["collider"].whose
		if hit["collider"].has_method("hurt"):
			if "struck" in hit["collider"]:
				hit["collider"].struck = hit["position"]
			if "energy" in hit["collider"]:
				hit["collider"].energy = not own.has("blast")
			if kind == "zat" and hit["collider"].has_method("zapped"):
				hit["collider"].zapped(way, owner_ if is_instance_valid(owner_) else null)
			elif kind != "disruptor" or hit["collider"].get("person") == "kull_":      # that one does nothing to anybody else
				hit["collider"].hurt(damage, way, owner_ if is_instance_valid(owner_) else null)
			if "energy" in hit["collider"]:
				hit["collider"].energy = false
			if is_instance_valid(owner_) and owner_ == main.player and not (hit["collider"].get("vanishing") != null and hit["collider"].vanishing >= 0):
				main.player.scored(hit["collider"], false)
		if kind == "zat":
			main.say("zatimpact", hit["position"], -4.0, randf_range(0.95, 1.05), 0.0, 12.0)
			main.fx.flash(hit["position"], glow, 6.0, 0.35, 7.0)
			main.fx.streaks(hit["position"] + hit["normal"] * 0.06, hit["normal"], 20, 5.0, 0.4, Color(0.7, 1.4, 3.2))
			main.fx.arcs(hit["collider"] if hit["collider"].has_method("hurt") else null, hit["position"])
			queue_free()
			return
		if own:
			if own.has("blast"):
				main.devices.blast(hit["position"] + hit["normal"] * 0.3, own["blast"], damage * 0.5, owner_ if is_instance_valid(owner_) else null, own["hit"])
			else:
				main.say(own["hit"], hit["position"], -6.0, randf_range(0.94, 1.06), 0.0, 12.0)
				main.fx.flash(hit["position"], glow, 5.0, 0.25, 6.0)
				main.fx.streaks(hit["position"] + hit["normal"] * 0.06, hit["normal"], 16, 6.0, 0.4, own["core"] * 0.4)
			if hit["collider"] is StaticBody3D and not hit["collider"] is AnimatableBody3D:
				main.fx.mark(hit["position"], hit["normal"], 0.35)
			queue_free()
			return
		if hit["collider"].has_meta("board"):
			main.board_hit(hit["collider"])
		main.say("staffimpact", hit["position"], -3.0, randf_range(0.94, 1.06), 0.0, 12.0)
		main.fx.flash(hit["position"], Color(1, 0.55, 0.2), 7.0, 0.3, 8.0)
		main.fx.streaks(hit["position"] + hit["normal"] * 0.06, hit["normal"], 34, 8.0, 0.6)
		main.fx.cloud(hit["position"] + hit["normal"] * 0.08, hit["normal"], Color(0.16, 0.14, 0.12, 0.55), 0.42, 12, 2.2, 1.7, 45.0)
		if hit["collider"] is StaticBody3D:
			main.fx.chips(hit["position"] + hit["normal"] * 0.05, hit["normal"], Color(0.2, 0.18, 0.16), 14, 0.03)
		if hit["collider"] is StaticBody3D and not hit["collider"] is AnimatableBody3D:
			main.fx.mark(hit["position"], hit["normal"], 0.5)
	if hit or life <= 0:
		queue_free()
		return
	global_position = to

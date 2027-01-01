extends StaticBody3D
## The Goa'uld's staff cannon and the M60 on its mount. O'Neill can sit down at one (player.gd leaves the steering to it), and so can a Jaffa whom a script sends there.

const FORM := {
	"cannon": {"health": 500.0, "every": 0.55, "kind": "cannon", "high": 1.45, "back": 1.5, "name": "staff cannon"},
	"m60": {"health": 500.0, "every": 0.09, "kind": "", "high": 1.3, "back": 0.9, "name": "M60"}}
var main: Node3D
var file := "cannon"
var tag := ""
var model: Node3D
var skeleton: Skeleton3D
var head := -1                                             # the bone that turns
var head_rest := Transform3D()
var enter_event := ""
var exit_event := ""
var whose := []                                            # who sits at it
var gunner: Node3D
var health := 500.0
var broken := false
var struck := Vector3.INF
var yaw := 0.0
var pitch := 0.0
var wait := 2.0
var burst := 0
var home := 0.0
var holy := false
var arm_kind := "staff"
var team := 1


func _ready() -> void:
	health = FORM[file]["health"]
	add_child(model)
	model.rotation.y = PI / 2
	for m in main.meshes(model):
		m.layers = 2 | 4
		m.extra_cull_margin = 3.0
	collision_layer = 1
	collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.6
	s.height = 1.4
	c.shape = s
	c.position.y = 0.7
	add_child(c)
	for k in model.find_children("*", "Skeleton3D", true, false):
		skeleton = k
		for b in ["turret_pivot", "Turret_Sheild"]:
			var n := skeleton.find_bone(b)
			if n >= 0:
				head = n
				head_rest = skeleton.get_bone_global_rest(n)
	home = rotation.y


func seat() -> Vector3:
	return global_position + Basis(Vector3.UP, rotation.y + yaw) * Vector3(0, 0, FORM[file]["back"])


func mouth() -> Vector3:
	return global_position + Vector3.UP * FORM[file]["high"] + ahead() * 1.6


func ahead() -> Vector3:
	return Basis.from_euler(Vector3(pitch, rotation.y + yaw, 0)) * Vector3.FORWARD


func turn_head() -> void:
	if head < 0:
		return
	var by := skeleton.global_basis.orthonormalized()
	var turn := by.inverse() * Basis(Vector3.UP, yaw) * by
	skeleton.set_bone_global_pose(head, Transform3D(turn * head_rest.basis, head_rest.origin))


func man(who: Node3D) -> void:
	if broken or gunner and is_instance_valid(gunner) and gunner.health > 0:
		return
	gunner = who
	team = who.team if who.get("team") != null else 0
	wait = 1.5
	if who != main.player:
		who.post = self


func leave() -> void:
	if gunner and is_instance_valid(gunner) and gunner != main.player:
		gunner.post = null
	gunner = null


func _physics_process(delta: float) -> void:
	if broken or gunner == null:
		return
	if not is_instance_valid(gunner) or gunner.health <= 0 or gunner.get("down") != null and gunner.down > 0:
		leave()
		return
	if gunner == main.player:
		return
	gunner.global_position = main.floor_under(seat())
	gunner.rotation.y = rotation.y + yaw
	var foe: Node3D = null
	var best := 260.0
	for who in get_tree().get_nodes_in_group("team%d" % (1 - team)):
		var d := global_position.distance_to(who.global_position)
		if d < best and who.health > 0 and main.clear(mouth(), who.global_position + Vector3.UP):
			best = d
			foe = who
	if foe == null or main.mission.scene_on:
		return
	var to: Vector3 = foe.global_position + Vector3.UP - (global_position + Vector3.UP * FORM[file]["high"])
	yaw = rotate_toward(yaw, angle_difference(rotation.y, atan2(-to.x, -to.z)), delta * 0.9)
	pitch = move_toward(pitch, atan2(to.y, Vector2(to.x, to.z).length()), delta * 0.9)
	turn_head()
	wait -= delta
	if wait <= 0 and ahead().angle_to(to) < 0.08:
		burst -= 1
		if burst <= 0:
			burst = 4 if file == "cannon" else 9
			wait = randf_range(1.8, 3.2)
		else:
			wait = float(FORM[file]["every"]) * 1.4
		fire((to + Vector3(randfn(0, 0.6), randfn(0, 0.3), randfn(0, 0.6)) * (0.6 + best * 0.02)).normalized())


func fire(way: Vector3) -> void:
	if FORM[file]["kind"]:
		main.bolt(gunner, mouth(), way, FORM[file]["kind"])
	else:
		main.bullet(gunner, mouth(), mouth(), way, 30.0, 220.0)
		main.say("M60fire", mouth(), -5.0, randf_range(0.97, 1.03), 0.0, 16.0)


## While O'Neill sits at it: it follows his eyes and fires while he pulls.
func steer(who: Node3D, delta: float) -> void:
	who.global_position = main.floor_under(seat())
	who.velocity = Vector3.ZERO
	yaw = angle_difference(rotation.y, who.yaw)
	pitch = clampf(who.pitch, -0.6, 0.9)
	who.facing = who.yaw
	who.rotation.y = who.yaw
	turn_head()
	wait -= delta
	if Input.is_action_pressed("fire") and wait <= 0:
		wait = FORM[file]["every"]
		var c: Camera3D = who.camera
		var from := c.global_position - c.global_basis.z * (c.global_position.distance_to(mouth()) + 0.5)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - c.global_basis.z * 400.0, 1 | 4, [get_rid()]))
		var at: Vector3 = hit["position"] if hit else from - c.global_basis.z * 400.0
		fire((at - mouth()).normalized())
		who.kick = minf(who.kick + 0.008, 0.03)


func hurt(amount: float, _way: Vector3, by: Node3D = null) -> void:
	if broken or holy or by == gunner and by != null:
		return
	if gunner == main.player:                                  # the shield takes half of what is meant for him
		main.player.hurt(amount * 0.4, _way, by)
		return
	health -= amount
	main.fx.spark(global_position + Vector3.UP * 1.2, Color(1.0, 0.7, 0.3))
	if health <= 0:
		broken = true
		if gunner and is_instance_valid(gunner):
			var who := gunner
			leave()
			who.hurt(500.0, Vector3.UP, by)
		main.devices.blast(global_position + Vector3.UP, 3.0, 0.0, null)
		main.devices.scorch(model)

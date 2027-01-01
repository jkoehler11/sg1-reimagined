extends CharacterBody3D
## What everybody has in common: a capsule, a model with its moves, an upper body that can do something else, and following a way or a script.

const Gaits := preload("res://gaits.gd")
const Face := preload("res://face.gd")
const Ragdoll := preload("res://ragdoll.gd")
const LOWER := ["bip01", "bip01 pelvis", "thigh", "calf", "foot", "toe"]
const MOVES := {
	"p90": {"idle": "p90_com_idle", "calm": "P90_passive_idle", "calm_walk": "P90_passive_walk", "calm_hold": "P90_passive_idle", "run": "p90_com_run", "back": "P90_com_run_bk", "left": "P90_com_run_strafe_l", "right": "P90_com_run_strafe_r", "walk": "P90_com_walk", "air": "P90_com_jump_loop", "air_up": "P90_com_jump", "sprint": "P90_run_fast",
		"walk_back": "P90_com_walk_bk", "walk_left": "P90_com_strafe_l", "walk_right": "P90_com_strafe_r", "turn_l": "p90_com_turn_l", "turn_r": "p90_com_turn_r", "cr_turn_l": "P90_cr_turn_l", "cr_turn_r": "P90_cr_turn_r",
		"fidgets": ["P90_passive_fidget1", "P90_passive_fidget3", "P90_passive_fidget4"],
		"cr_idle": "P90_cr_idle", "cr_hold": "P90_cr_idle", "cr_walk": "P90_cr_walk", "cr_back": "P90_cr_walk_bk", "cr_left": "p90_cr_strafe_l", "cr_right": "p90_cr_strafe_r", "fire": "P90_com_fire", "die": "fly_back2"},
	"staff": {"idle": "staff_com_idle", "calm": "staff_passive_idle", "run": "staff_com_run", "walk": "staff_com_walk", "calm_walk": "P90_passive_walk", "calm_hold": "staff_passive_idle", "sprint": "staff_run_fast", "sprint_hold": "staff_com_run", "fidgets": ["staff_passive_fidget1", "staff_passive_fidget3", "staff_passive_fidget4"],
		"cr_idle": "staff_cr_idle", "cr_walk": "staff_cr_walk", "fire": "staff_com_fire", "die": "fly_back2"},
	"jaffa": {"idle": "staff_com_idle", "calm": "staff_passive_idle", "run": "staff_com_run", "back": "staff_com_run_bk", "left": "staff_com_run_strafe_L", "right": "staff_com_run_strafe_R", "walk": "staff_com_walk", "calm_walk": "staff_passive_walk", "turn_l": "staff_com_turn_l", "turn_r": "staff_com_turn_r", "fidgets": ["staff_passive_fidget1", "staff_passive_fidget3"],
		"cr_idle": "staff_cr_idle", "cr_walk": "staff_cr_walk", "fire": "staff_com_fire", "die": "staff_fly_back1"},
}

static var SETS := with_arms()

## O'Neill's other weapons: the legs go as with the P90, whose moves are the most complete, and the arms hold what is in them.
static func with_arms() -> Dictionary:
	var out := MOVES.duplicate(true)
	for w in [["pistol", "pistol"], ["spas12", "spas12"], ["zat", "zat"], ["lance", "staff"]]:
		var m: Dictionary = MOVES["p90"].duplicate(true)
		m.erase("fidgets")
		m.erase("cr_hold")
		m["fire"] = w[1] + "_com_fire"
		m["arms"] = {"calm": w[1] + "_passive_idle", "alert": w[1] + "_com_idle", "run": w[1] + "_com_run", "low": w[1] + "_cr_idle"}
		out[w[0]] = m
	# empty hands: Dr. Fraiser, the general, technicians, and O'Neill before he has a weapon
	out["bare"] = {"idle": "passive_idle", "calm": "passive_idle", "walk": "passive_walk", "calm_walk": "passive_walk", "run": "com_run", "cr_idle": "cr_idle", "cr_walk": "cr_walk", "air": "P90_com_jump_loop", "air_up": "P90_com_jump", "fire": "passive_idle", "die": "fly_back2"}
	# neither empty hands nor a staff in human hands have steps of their own to the side or back: the legs take the P90's, the arms keep to theirs
	for k in ["bare", "staff"]:
		for w in ["back", "left", "right", "walk_back", "walk_left", "walk_right", "cr_back", "cr_left", "cr_right"]:
			out[k][w] = MOVES["p90"][w]
	# the Haaken and the Kull warriors go and shoot in their own ways
	out["haaken"] = {"idle": "haaken_com_idle", "calm": "haaken_passive_idle", "run": "haaken_com_run", "back": "haaken_com_run_bk", "left": "haaken_com_run_strafe_L", "right": "haaken_com_run_strafe_R", "walk": "haaken_com_walk", "walk_back": "haaken_com_walk_bk", "calm_walk": "haaken_passive_walk",
		"turn_l": "haaken_com_turn_l", "turn_r": "haaken_com_turn_r", "cr_idle": "haaken_cr_idle", "cr_walk": "haaken_cr_walk", "fire": "haaken_com_fire", "die": "", "fidgets": ["haaken_passive_fidget1", "haaken_passive_fidget2"]}
	out["kull"] = {"idle": "combat_idle", "calm": "passive_idle", "run": "combat_run", "walk": "combat_walk", "walk_back": "combat_walk_bk", "calm_walk": "passive_walk", "turn_l": "combat_turn_l", "turn_r": "combat_turn_r", "cr_idle": "combat_idle", "cr_walk": "combat_walk", "fire": "Fire", "die": "", "fidgets": ["passive_fidget1"]}
	out["bare"].merge({"side_run": "com_run", "side_walk": "passive_walk", "side_low": "cr_walk"})
	out["staff"].merge({"side_run": "staff_com_run", "side_walk": "staff_com_walk", "side_low": "staff_cr_idle"})
	return out


var main: Node3D
var model: Node3D
var set_ := "p90"
var skeleton: Skeleton3D
var legs: AnimationPlayer
var arms: AnimationPlayer
var shape: CollisionShape3D
var health := 100.0
var lean := 0.0
var spine := -1
# what a script of the map says
var script_of := ""
var alertness := 3
var gait := "run"
var crouched := false
var bent := false                                          # and whether the clip of now is a crouched one
var look_point: Variant = null
var path := PackedVector3Array()
var pace := INF                                            # no faster than this
# the way the body stands and goes
var gaits := {}
var holder := Node3D.new()
var hip := 0.0                                             # how far the hips are turned from the body, to the left
var standing := false
var still := 0.0
var running := "walk"
var up := false                                            # the weapon stays at the shoulder, whatever the legs do
var askew := 0.0                                           # how far the clip's own way still differs from where the body goes
var askew_asked := 0.0
var askew_left := 0.0
var stretch := 1.0                                         # steps longer or shorter than the clip's
var course := Vector3.FORWARD
var foot_count := 0
var bored := randf_range(3.0, 12.0)
var from_ := Transform3D()                                 # the last two places of the physics, to go smoothly between them
var to_ := Transform3D()
var jolt := 0.0
var reach_ := [-1.0, -1.0]                                 # how far each leg is stretched on stairs, and how fast that changes
var reach_v := [0.0, 0.0]
var KNEE := OS.get_environment("SG1_KNEE").to_float() if OS.has_environment("SG1_KNEE") else 45.0
var flat_ := 1.0
var steps_ := 0.0                                         # whether the way goes over stairs, not up a slope
var climb := 0.0                                           # how steep the way goes up or down, evened out
var jolt_was := 0.0
var parts := {}                                            # numbers of the bones
var ground := [0.0, 0.0]
var sunk := 0.0
var placed := [Vector3.INF, Vector3.INF]                   # where the balls of the feet were in the last picture
var ways := [0.0, 0.0]                                     # and where the feet pointed
var held := [false, false]                                 # it bears weight and stays where it is
var drift := [Vector3.ZERO, Vector3.ZERO]                  # how far a foot is from where the clip has it
var twisted := [0.0, 0.0]
var step_ := [-1.0, -1.0]                                  # how far a step of somebody who stands has come
var step_from := [Vector3.ZERO, Vector3.ZERO]
var step_way := [0.0, 0.0]
var soft_ := SOFT
var tall := 0.0                                            # the hips higher: who is at ease stands and walks on a nearly straight leg
var low := 0.0                                             # the hips lower, so that both legs reach
var lift := 0.0
var rise := 0.0                                            # the hips wait up here until the feet are where a kneeling body wants them
var unbent := 0.0                                          # how far a clip that leans back is taken forward
var upright := 0.0                                         # the chest against the bent back of somebody who creeps
var bob := 1.0
var tilt := Vector2.ZERO
var was := Vector3.ZERO
var sole := 0.05
var stood := 0.0
var spent := [false, false]                                # this foot has let go in this step and may not catch again
var spot := [Vector3.INF, Vector3.INF]                      # where a foot that is down stays, whatever the body does
var clip_was := ""
var heel := [0.0, 0.0]                                      # how far each heel is taken up more than the clip does
var landed := [0.0, 0.0]                                   # how far off it came down
var astray := [0.0, 0.0]                                   # how far the clip runs away from a standing foot in one step
var state := [-1, -1]
var ease_ := [Vector3.ZERO, Vector3.ZERO]                  # what is left of the way it moved before it was set down or taken up
var ease_v := [Vector3.ZERO, Vector3.ZERO]
var foot_v := [Vector3.ZERO, Vector3.ZERO]
var wanted := [Vector3.INF, Vector3.INF]
var under := [INF, INF]                                    # the height of the ground under each foot
var placed_free := [false, false]
var start := [Vector3.ZERO, Vector3.ZERO]
var start_way := [0.0, 0.0]
var settle := 0.0                                          # a clip whose feet are higher or lower than the ground
var loose := [0.0, 0.0]                                    # how long a foot has been in the air
var span := [0.3, 0.3]
const WRUNG := 0.8                                         # as far as a foot stays behind when the body turns over it
var rights := []                                           # which way the right of the body lies in either thigh
var poles := [Vector3.ZERO, Vector3.ZERO]                  # which way each knee bent in the picture before
var stepup := 0                                             # 0 none, 1 the lead foot is on its way up, 2 the body rises over it
var stepup_t := 0.0
var stepup_from := Vector3.ZERO
var stepup_to := Vector3.ZERO
var stepup_h := 0.0
var stepup_v := Vector3.ZERO                               # how fast it was before, to go on with on top
var stepup_foot := -1
var stepup_foot_from := Vector3.ZERO
var whirl := 0.0                                           # how fast the body turns
var faced := 0.0
var gaze: Variant = null
var looking := Vector2.ZERO
var face: Face
var uppers := []
var snap := []
var mixing := 0.0
var near_wait := randf() * 0.1
var in_way := false
var gap := 9.0                                             # how far it is, and how far the body holds back from it
var pull := 0.0
var knees := 0.0                                           # the same for the knees of somebody who kneels before a box
var in_way_was := false
var doll: Node3D                                            # the body as physics has it, once it has fallen
var struck := Vector3.INF                                  # where the last shot came in
var bones_were := {}                                       # where the limbs were in the picture before, to fall on as they moved
var bones_are := {}
var bones_ago := 0.0
var air_time := 0.0                                         # a jump or a fall: how long, how fast it began and how fast it is now
var hopped := false
var fly := 0.0
var fly_lead := 0
var fly_from := 5.0
var fall_v := 0.0
var just_down := 0.0
var dip := 0.0                                             # the knees give before a jump and after it
var dip_v := 0.0
var aim_at := Vector3.INF                                  # where the barrel has to point
var raised := 0.0
var aimed := Vector3.ZERO
var lit: Variant = null
var off_line := 0.0                                        # and by how much it misses, in radians
var barrel_bone := -1
var as_held := false                                       # for tests: the barrel is not turned to its aim
var barrel_axis := Vector3.FORWARD
var barrel_tips := [Vector3.ZERO, Vector3.ZERO]
var barrel_sign := 0
var staff_: Node3D                                          # a long weapon, how it is held, its long axis and its ends
var staff_as := Transform3D()
var staff_axis := Vector3.UP
var staff_ends := [0.0, 0.0]
var squeezed := 0.0
var tight := 0.0
var drawn := 0.0
var tight_wait := randf() * 0.1
var port_on := false
var arms_shown := {}                                       # the arms' bones as they were in the last picture
var port := 0.0                                            # how much of the way a full run carries the weapon is laid over the clip
var recoil := 0.0                                          # a shot taken with the weapon carried, gone in 70 ms
var arm_bones := {}                                        # upper arm, forearm and hand of each side
var grips := {}                                            # for each weapon: both hands as they hold it at the shoulder, seen from the body
var rising := 0.0                                          # still getting up, for so long
var risen := 0.0
var hinges := {}                                           # which way each elbow opens, seen from its upper arm
var wrists := {}                                           # and how a hand lies on its forearm at rest
var clasp := 0.0                                           # how firmly the left hand is kept on a long weapon
var tread := [Vector3.UP, Vector3.UP]                      # the slope under each foot, evened out: a stone has another one every few centimetres
var room_ := [1.0, 1.0]                                    # how much of its step a foot has before something high
var soothed := {}                                          # for each joint: as shown, as asked, how fast it turns, and what is still held back of a jump
var lay := []                                              # how each bone lay, and where the hips were
var lay_hips := Transform3D()
var faded := 0.0
var skins := []


func build(weapon: Node3D, bone: String) -> void:
	process_priority = 10
	shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.35
	holder.name = "Holder"
	add_child(holder)
	holder.add_child(model)
	model.position.y = 0.9                                 # the original holds a model by its middle
	model.rotation.y = PI
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	legs = model.find_children("*", "AnimationPlayer", true, false)[0]
	arms = AnimationPlayer.new()
	legs.get_parent().add_child(arms)
	arms.root_node = legs.root_node
	legs.process_priority = 0
	arms.process_priority = 1
	gaits = main.gaits_of(legs, skeleton, holder.global_transform.affine_inverse() * skeleton.global_transform)
	var boots: Vector2 = main.sole_of(legs, skeleton, model, holder.global_transform.affine_inverse() * skeleton.global_transform)
	sole = boots.x
	stood = boots.y
	model.position.y -= stood
	arms.add_animation_library("", main.upper_moves(legs))
	arms.animation_finished.connect(func(_n): soften())
	legs.playback_default_blend_time = 0.18
	arms.playback_default_blend_time = 0.05
	for i in skeleton.get_bone_count():
		var b := skeleton.get_bone_name(i).to_lower().replace("_", " ")
		parts[b] = i
		if b.begins_with("bip01") and not LOWER.slice(2).any(func(x): return b.contains(x)) and b != "bip01" and b != "bip01 pelvis":
			uppers.append(i)
		if b == "bip01 spine1":
			spine = i
		if b == bone and weapon:
			var hold := BoneAttachment3D.new()
			skeleton.add_child(hold)
			hold.bone_idx = i
			hold.add_child(weapon)
			long_one.call_deferred(weapon)


func find_move(name_: String) -> String:
	return main.move_names(legs).get(name_.to_lower(), "")


func move(name_: String, speed := 1.0) -> void:
	var n := find_move(name_)
	if n:
		if legs.current_animation != n:
			legs.play(n)
		legs.speed_scale = speed


func legs_play(name_: String) -> void:
	var n := find_move(name_)
	if n:
		legs.speed_scale = 1.0
		legs.play(n)


func gesture(name_: String, speed := 1.0, soft := true, blend := -1.0) -> void:
	var n := find_move(name_)
	if n:
		if soft:
			soften()
		arms.stop()
		arms.speed_scale = 1.0
		arms.play(n, blend, speed)


## From the pose of now the upper body goes over into whatever comes, instead of jumping there.
func soften() -> void:
	if mixing == 0.22:                                         # already taken since the last picture; a clip stopped meanwhile has put its own pose there
		return
	unsquare_hand()
	snap = uppers.map(func(b): return arms_shown.get(b, skeleton.get_bone_pose_rotation(b)))      # the arms as last seen: the skeleton may already be back in the bare clip, where a weapon carried at the chest hangs down
	mixing = 0.22


## The move for a speed over the ground, as seen from the body: x to the right, y to the back.
## Each clip runs as fast as its own feet go, and goes on in the step where the one before was.
func stride(here: Vector2, alert: bool) -> void:
	var m: Dictionary = SETS[set_]
	var fast := here.length()
	if air_time > loft():
		var air := find_move(m.get("air", ""))
		if air == "":
			legs.speed_scale = 0.1
			return
		var lift := find_move(m.get("air_up", ""))
		var want := air
		if lift != "" and air_time < 0.24 and velocity.y > 0.5:
			want = lift                                         # the clip that draws the legs up, before the hold
		if legs.current_animation != want:
			legs.play(want, 0.08 if want == lift else 0.14)
			if want == air and lift != "":
				legs.seek(0.0)
		var a := legs.get_animation(want)
		if a and a.loop_mode != Animation.LOOP_LINEAR:
			a.loop_mode = Animation.LOOP_LINEAR
		legs.speed_scale = 1.0 if want == lift or lift == "" else 0.35      # a held tuck creeps along
		standing = false
		return
	if fast < 0.3:
		stand(alert)
		return
	standing = false
	running = "walk" if fast < (2.75 if running == "walk" else 2.45) else "run"
	var pre := "cr_" if crouched else "walk_" if running == "walk" else ""
	var straight := String(m["cr_walk"] if crouched else (m["walk"] if alert else m.get("calm_walk", m["walk"])) if running == "walk" else m["run"])
	if running == "run" and not crouched and m.has("sprint") and not aiming() and fast > (4.1 if legs.current_animation == find_move(m["sprint"]) else 4.6):
		straight = m["sprint"]
	var to := atan2(here.x, -here.y)
	var best := ""
	var off := INF
	for n in [straight, m.get(pre + "back", ""), m.get(pre + "left", ""), m.get(pre + "right", "")]:
		var clip := find_move(n)
		if not gaits.has(clip):
			continue
		var d := absf(angle_difference(gaits[clip]["way"], to)) - (0.25 if clip == legs.current_animation else 0.0)
		if d < off:
			off = d
			best = clip
	if best == "":
		move(straight)
		return
	var g: Dictionary = gaits[best]
	var turn := angle_difference(g["way"], to)
	var back := absf(turn) > 1.95                              # no clip for that way: the same steps, backwards
	if back:
		turn = angle_difference(PI, turn)
	hip = lerp_angle(hip, -clampf(turn, -1.0, 1.0), 1.0 - exp(-get_physics_process_delta_time() * 9.0))
	var asks := -(turn + hip)
	if absf(angle_difference(askew_asked, asks)) > 0.2:          # another clip goes another way, but its feet only come in slowly: so does this
		askew_left = 0.0 if standing else clampf(angle_difference(asks, askew), -1.8, 1.8)
	askew_asked = asks
	askew_left *= exp(-get_physics_process_delta_time() * 9.0)
	askew = asks + askew_left
	var wide := clampf(fast * (0.72 if crouched else Gaits.rhythm(fast, running == "run")) / (g["speed"] * g["time"]), 0.55, 1.3 if crouched else 1.5)
	wide *= 1.0 - 0.5 * clampf(absf(climb) - 0.1, 0.0, 0.6)      # short steps on stairs and steep ground
	stretch = lerpf(stretch, maxf(wide, 0.5), 1.0 - exp(-get_physics_process_delta_time() * 8.0))
	bob = lerpf(bob, minf(1.0, minf(wide, (0.085 if running == "run" else 0.05) / maxf(g["bob"], 0.01))), 1.0 - exp(-get_physics_process_delta_time() * 8.0))
	if legs.current_animation != best:
		var part := 0.25 if behind() == 0 else 0.75              # from standing, the foot goes first that is behind
		if gaits.has(legs.current_animation):
			part = legs.current_animation_position / gaits[legs.current_animation]["time"] - gaits[legs.current_animation]["lead"]
		legs.play(best, 0.24 if bent == crouched else 0.35)
		bent = crouched
		legs.seek(fposmod(part + g["lead"], 1.0) * g["time"])
	# a walk made for another weapon: the arms stay as they are when standing; and who creeps keeps the weapon up
	var racing: bool = straight == m.get("sprint", "-") and not up
	var hold := "" if racing and set_ in PORTS else find_move(m["sprint_hold"]) if racing and m.has("sprint_hold") else find_move(m["fire"] if up else m["arms"]["low" if crouched else "run" if running == "run" else "alert" if alert else "calm"] if m.has("arms") else m.get("cr_hold", "") if crouched else m.get("calm_hold", "") if best == find_move(m.get("calm_walk", "")) else "")
	if not up and hold == "" and best != find_move(straight) and m.has("side_run"):      # steps lent by the P90, but not its arms
		hold = find_move(m["side_low" if crouched else "side_run" if running == "run" else "side_walk"])
	if arms.is_playing() and arms.current_animation != hold and arms.current_animation in holds():
		soften()
		arms.stop()
	if hold and not arms.is_playing():
		soften()
		arms.play(hold, 0.16 if port > 0.01 else -1.0, 0.0 if up else 1.0)
		if gaits.has(hold):                                      # the arms swing in the step of the legs
			arms.seek(fposmod(legs.current_animation_position / g["time"] - g["lead"] + gaits[hold]["lead"], 1.0) * gaits[hold]["time"])
	if gaits.has(hold) and arms.current_animation == hold and not up:
		arms.speed_scale = clampf(absf(legs.speed_scale) * gaits[hold]["time"] / g["time"], 0.8, 1.25)      # arms keep their own pace
	else:
		arms.speed_scale = 1.0
	legs.speed_scale = clampf(fast / (g["speed"] * stretch), 0.4, 1.7) * (-1.0 if back else 1.0)
	var n := int(floorf((legs.current_animation_position / g["time"] - g["lead"]) * 2.0))
	if n != foot_count:
		foot_count = n
		step(fast)


## The moves of the arms that only hold something and end with the walk.
func holds() -> Array:
	return ["calm_hold", "cr_hold", "sprint_hold", "side_run", "side_walk", "side_low"].map(func(k): return find_move(SETS[set_].get(k, ""))) + SETS[set_].get("arms", {}).values().map(find_move) + ([find_move(SETS[set_]["fire"])] if arms.get_playing_speed() == 0.0 else [])


## Runs with the weapon up instead of swinging it.
func aiming() -> bool:
	return false


const STEPS := {"stone": "concrete", "metal": "metal", "earth": "grass", "wood": "wood"}

## A foot comes down, and sounds as what it comes down on.
func step(fast_: float) -> void:
	if main.front or self != main.player and global_position.distance_to(main.player.global_position) > 25.0:
		return
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.5, 1))
	var name_: String = "%s%s%d" % [STEPS.get(main.stuff_at(hit) if hit else "stone", "concrete"), "run" if fast_ > 3.4 else "walk", randi_range(1, 3)]
	main.say(name_ if main.sounds.has(name_) else "footstep_neutral", global_position, (-25.0 if crouched else -15.0 if fast_ > 3.4 else -20.0) - (0.0 if self == main.player else 3.0), randf_range(0.92, 1.08), 0.0, 4.0)


## Which foot is further back on the way.
func behind() -> int:
	if placed[0] == Vector3.INF:
		return 0
	var way := Vector3(velocity.x, 0, velocity.z)
	return 0 if (placed[0] - placed[1]).dot(way) < 0 else 1


## Standing: the clip breathes; where the feet are is up to `plant`.
func stand(alert: bool) -> void:
	var m: Dictionary = SETS[set_]
	var delta := get_physics_process_delta_time()
	if not standing:
		standing = true
		still = 0.0
	stretch = lerpf(stretch, 1.0, 1.0 - exp(-delta * 8.0))
	bob = 1.0
	still += delta
	var calm := not alert and not crouched
	var now := String(legs.current_animation)
	if up and (not arms.is_playing() or m.has("arms") and arms.current_animation in holds() and arms.current_animation != find_move(m["fire"])):
		soften()
		arms.play(find_move(m["fire"]), -1, 0.0)
	elif not up and m.has("arms"):
		var hold := find_move(m["arms"]["low" if crouched else "calm" if calm else "alert"])
		if hold and (not arms.is_playing() or arms.current_animation in holds() and arms.current_animation != hold):
			soften()
			arms.stop()
			arms.play(hold)
		arms.speed_scale = 1.0
	elif not up and arms.is_playing() and arms.current_animation in holds():
		soften()
		arms.stop()
	if calm and m.has("fidgets") and face and face.clock >= 0:  # nobody stretches the neck in the middle of a sentence
		bored = maxf(bored, 3.0)
	elif calm and m.has("fidgets"):
		if m["fidgets"].any(func(f): return find_move(f) == now):
			return
		bored -= delta
		if bored < 0:
			bored = randf_range(7.0, 20.0)
			var f := find_move(m["fidgets"].pick_random())
			if f:
				legs.play(f, 0.4)
				legs.speed_scale = 1.0
				return
	var idle := find_move(m["cr_idle"] if crouched else m["idle"] if alert else m["calm"])
	if idle and now != idle:
		legs.play(idle, 0.3 if bent == crouched and not crouched else 0.5)      # down on a knee, or up from it, takes longer
		bent = crouched
		legs.seek(randf() * legs.get_animation(idle).length)       # not everybody breathes at once
		legs.speed_scale = randf_range(0.9, 1.08) * (0.6 if calm and legs.get_animation(idle).length < 2.5 else 1.0)      # the round of empty hands is two seconds: nobody breathes that fast at rest


# ---- what is laid over the clips, each picture

func _notification(what: int) -> void:
	if what == NOTIFICATION_PHYSICS_PROCESS:
		in_the_air(get_physics_process_delta_time())
		from_ = to_
		to_ = global_transform
		# up a stair the body is lifted all at once; it is seen to rise evenly
		jolt_was = jolt
		var rise := to_.origin.y - from_.origin.y
		var fair := Vector2(velocity.x, velocity.z).length() * get_physics_process_delta_time() * 0.8 + 0.002
		if is_on_floor() and absf(rise) > fair and absf(rise) < 0.6:
			jolt -= rise - signf(rise) * fair
		jolt = clampf(jolt, -0.55, 0.4) * exp(-get_physics_process_delta_time() * 12.0)
		var quick := Vector2(velocity.x, velocity.z).length() * get_physics_process_delta_time()
		climb = lerpf(climb, clampf(rise / quick, -3.0, 3.0) if quick > 0.004 and is_on_floor() and absf(rise) < 0.6 else 0.0, 1.0 - exp(-get_physics_process_delta_time() * 5.0))


## Off the ground and back on it. The legs are then `plant`'s: one knee leads, both are drawn up at the top, and they reach for the ground.
func in_the_air(delta: float) -> void:
	just_down -= delta
	if is_on_floor() and velocity.y < 1.0:
		if air_time > loft() + 0.02:
			touch_down(absf(fall_v))
		air_time = 0.0
		hopped = false
	else:
		if air_time == 0.0:
			fly_lead = 1 if held[0] and not held[1] else 0 if held[1] and not held[0] else behind()
			fly_from = maxf(velocity.y, 4.0)
		air_time += delta
		fall_v = velocity.y
	fly = move_toward(fly, 1.0 if hopped and air_time > 0.0 or air_time > loft() + 0.02 else 0.0, delta / (0.11 if air_time > 0.0 else 0.07))


## How long nothing has to be under the feet until that is a fall. Down a stair at a run it is a moment on each of them.
func loft() -> float:
	return 0.1 if hopped else 0.24


func touch_down(speed: float) -> void:
	just_down = 0.12
	dip_v -= clampf(speed * 0.3, 0.3, 3.0)
	if speed > 2.0 and (self == main.player or global_position.distance_to(main.player.global_position) < 25.0):
		main.say("land", global_position, clampf(-22.0 + speed * 1.2, -20.0, -8.0), randf_range(0.94, 1.06), 0.0, 5.0)
		step(speed)


## Where the ball of a foot is in the air, against the place under the body.
func air_foot(i: int, stance: Vector3) -> Vector3:
	var flat := Vector3(velocity.x, 0, velocity.z)
	var r := clampf(flat.length() / 5.5, 0.0, 1.0)
	var u := clampf(velocity.y / fly_from, -1.0, 1.0) if air_time > 0 else -1.0
	var lead := i == fly_lead
	var ahead := lerpf(0.09, 0.4, r) if lead else lerpf(-0.07, -0.42, r)
	var off := lerpf(0.05, 0.3, r) if lead else 0.02          # leaving the ground, at the top, and coming down
	var top := lerpf(0.25, 0.4, r) if lead else lerpf(0.2, 0.36, r)
	var down := 0.03 if lead else lerpf(0.02, 0.24, r)
	var high := lerpf(top, off, pow(u, 1.6)) if u > 0 else lerpf(top, down, pow(-u, 1.3))
	if u < 0:
		ahead *= lerpf(1.0, 0.75, -u)
	var way := flat.normalized() if r > 0.1 else -global_basis.z
	var runs := way * ahead + global_basis.x * (-0.1 if i == 0 else 0.1)
	return (Vector3(stance.x, 0, stance.z) * 0.85).lerp(runs, smoothstep(0.05, 0.6, r)) + Vector3.UP * (high + sole)      # from standing, the feet stay as they stood


## How a foot is turned in the air, against how the clip has it. The clip nearly stands still then and its feet belong to a leg that is elsewhere, so the
## ankle goes by its own shin: toes a little down after the start, level again for the landing, and never further than an ankle bends.
func air_turn(leg: Dictionary, at: Vector3, turn: Basis, there: Transform3D) -> Basis:
	var own: Basis = leg["turn"]
	var flat: Basis = Basis(Vector3.UP, twisted[leg["i"]]) * (there.basis * skeleton.get_bone_global_rest(leg["foot"]).basis).orthonormalized()
	var back := skeleton.global_transform.affine_inverse()
	var right := holder.global_basis.x.normalized()
	var u := clampf(-velocity.y / fly_from, -1.0, 1.0) if air_time > 0 else 1.0
	var pitch_ := 0.0
	for n in 2:                                               # the shin depends on the ankle and the ankle on the shin: twice is near enough
		var to: Basis = Basis(right, pitch_) * flat
		bend(leg, back * (at + to * own.inverse() * leg["ankle"]), (back.basis * to).orthonormalized())
		var shin: Vector3 = skeleton.global_basis * (skeleton.get_bone_global_pose(leg["foot"]).origin - skeleton.get_bone_global_pose(leg["calf"]).origin)
		var leans := atan2(shin.dot(holder.global_basis.z.normalized()), -shin.dot(holder.global_basis.y.normalized()))      # the foot behind the knee: toes down with it
		pitch_ = clampf(lerpf(-leans - 0.3, 0.04, smoothstep(0.1, 0.95, u)), -leans - 0.65, -leans + 0.3)
	return (Basis(right, pitch_) * flat * own.inverse()).orthonormalized()


## Where the body is seen: between the last two steps of the physics.
func shown() -> Transform3D:
	if from_.origin.distance_to(global_position) > 1.0 or to_.origin.distance_to(global_position) > 1.0:
		from_ = global_transform
		to_ = global_transform
		jolt = 0.0
		jolt_was = 0.0
	var part := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var out := from_.interpolate_with(global_transform, part)
	out.origin.y += lerpf(jolt_was, jolt, part)
	out.origin += out.basis.z * maxf(pull, knees)                          # pressed against something, one holds back a little
	return out


func long_one(weapon: Node3D) -> void:
	if not is_instance_valid(weapon) or not weapon.is_inside_tree():
		return
	if set_ in ["staff", "jaffa"] and not weapon.has_meta("laid"):      # it lies along both hands
		weapon.set_meta("laid", Transform3D(Basis(Vector3.BACK, PI / 2)) * weapon.transform)
	if weapon.has_meta("laid"):                                # also when it is taken up again: by then it has moved with the hand
		weapon.transform = weapon.get_meta("laid")
	if main.meshes(weapon).is_empty():                         # empty hands
		barrel_bone = -1
		return
	var frame := weapon.global_transform
	var box := AABB()
	var first := true
	for m in main.meshes(weapon):
		var one: AABB = frame.affine_inverse() * m.global_transform * m.mesh.get_aabb()
		box = one if first else box.merge(one)
		first = false
	var k := box.size.max_axis_index()
	var hold := weapon.get_parent() as BoneAttachment3D
	if hold:
		var into := hold.global_transform.affine_inverse() * frame
		var axis := Vector3.ZERO
		axis[k] = 1.0
		var mid := box.get_center()
		var mouth_ := mid
		for b in weapon.find_children("*", "Skeleton3D", true, false):
			for i in b.get_bone_count():
				if b.get_bone_name(i).to_lower() == "muzzle_flash":
					var tip: Vector3 = frame.affine_inverse() * b.global_transform * b.get_bone_global_rest(i).origin
					barrel_sign = 1 if tip[k] > mid[k] else -1
					mouth_ = tip
					mid = tip                                          # the barrel lies as high in the weapon as its mouth
		mid[k] = box.position[k]
		barrel_tips[0] = into * mid
		mid[k] = box.end[k]
		barrel_tips[1] = into * mid
		barrel_axis = (into.basis * axis).normalized()
		barrel_bone = hold.bone_idx
		if set_ == "zat":                                        # its longest side may be the one that stands up: it shoots the way the hand points
			barrel_axis = Vector3.RIGHT
			barrel_sign = 1
			barrel_tips = [into * mouth_, into * mouth_]
	var size_ := frame.basis.get_scale()[k]
	if box.size[k] * size_ < 1.3:
		return
	staff_ = weapon
	staff_as = weapon.transform
	staff_axis = Vector3.ZERO
	staff_axis[k] = 1.0
	staff_ends = [box.position[k] * size_, box.end[k] * size_]
	if OS.has_environment("SG1_TEST"):
		print("piece staff from %.2f to %.2f m" % staff_ends)


## For tests: which way of the weapon looks where the body looks, when the clip holds it up.
func held_way() -> void:
	var frame: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(barrel_bone)
	var tip := Vector3.ZERO
	for b in get("gun").find_children("*", "Skeleton3D", true, false):
		for i in b.get_bone_count():
			if b.get_bone_name(i).to_lower() == "muzzle_flash":
				tip = b.get_bone_global_rest(i).origin
	print("piece held %s: ahead is %s in the hand, barrel axis %s sign %d, muzzle at %s" % [set_, (frame.basis.orthonormalized().inverse() * -global_basis.z).snappedf(0.01), barrel_axis.snappedf(0.01), barrel_sign, tip.snappedf(0.01)])
	for b in skeleton.get_bone_count():
		if skeleton.get_bone_name(b).to_lower().contains("hand"):
			var at_ := skeleton.global_transform * skeleton.get_bone_global_pose(b).origin
			print("piece hand %s: %s from the weapon, in the hand %s; %s as the body sees it" % [skeleton.get_bone_name(b), at_.distance_to(frame.origin), (frame.affine_inverse() * at_).snappedf(0.01), (global_basis.inverse() * (at_ - frame.origin)).snappedf(0.01)])


func keep_knees(delta: float) -> void:
	var gap_ := 9.0
	var space := get_world_3d().direct_space_state
	for tall in [0.22, 0.4, 0.58]:
		for side in [-0.2, 0.0, 0.2]:
			var from: Vector3 = global_position + Vector3.UP * tall + global_basis.x * side
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - global_basis.z * 0.8, 1))
			if hit and hit["normal"].y < 0.75:
				gap_ = minf(gap_, hit["position"].distance_to(from))
	knees = lerpf(knees, clampf((0.68 if crouched else 0.44) - gap_, 0.0, 0.38), 1.0 - exp(-delta * 9.0))


## Whether something is right in front, so that the weapon would go through it. It is held low then.
func blocked(long: float, what := 1) -> bool:
	near_wait -= get_physics_process_delta_time()
	if near_wait <= 0:
		near_wait = 0.1
		var from := global_position + Vector3.UP * (0.8 if crouched else 1.2)
		in_way = false
		gap = 9.0
		for side in [-0.12, 0.2]:
			var at: Vector3 = from + global_basis.x * side
			var ask := PhysicsRayQueryParameters3D.create(at, at - global_basis.z * (long + (0.2 if in_way_was else 0.0)), what)
			ask.exclude = [get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(ask)
			if hit:
				in_way = true
				gap = minf(gap, hit["position"].distance_to(at))
		in_way_was = in_way
	pull = lerpf(pull, clampf(0.68 - gap, 0.0, 0.24), 1.0 - exp(-get_physics_process_delta_time() * 10.0))
	return in_way


## A staff is carried across the body and stands out to the right: that side is kept free.
func shooting() -> bool:
	return false


func elbow_room() -> Vector3:
	if main.mission.scene_on:
		return Vector3.ZERO
	var space := get_world_3d().direct_space_state
	var right := global_basis.x
	for way in [right, (right - global_basis.z).normalized()]:
		var from := global_position + Vector3.UP * 1.05
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 1.35, 1))
		if hit and space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - way * 0.6, 1)).is_empty():
			return -way * (1.4 - hit["position"].distance_to(from)) * 3.0
	return Vector3.ZERO


## People keep out of each other: how fast one has to give way, and where to.
func apart() -> Vector3:
	var out := Vector3.ZERO
	if script_of != "" or main.mission.scene_on:
		return out
	for who in get_tree().get_nodes_in_group("people"):
		if who == self or who.health <= 0 or not who.is_visible_in_tree():
			continue
		var d: Vector3 = global_position - who.global_position
		if absf(d.y) > 1.4:
			continue
		d.y = 0
		var off := d.length()
		if off < 0.95:
			var way := d / off if off > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, get_index() * 1.7)
			out += (way + way.cross(Vector3.UP) * 0.35) * (0.95 - off) * 4.5
	if get("squad_place") is int and get("squad_place") >= 0 and main.player.camera.current and not main.player.car:      # nor between the player and his camera
		var eye: Vector3 = main.player.camera.global_position
		var two := Geometry3D.get_closest_points_between_segments(global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 1.7, eye, main.player.global_position + Vector3.UP * 1.4)
		var off_: Vector3 = two[0] - two[1]
		off_.y = 0
		if off_.length() < 0.95:
			var side: Vector3 = main.player.camera.global_basis.x
			out += side * (1.0 if off_.dot(side) >= 0 else -1.0) * (0.95 - off_.length()) * 4.0
	return out.limit_length(2.6)


## Nobody holds this body up any more. The push is in kilogrammes times metres a second.
func collapse(push: Vector3) -> void:
	get_up_now()
	rising = 0.0
	legs.stop(true)
	arms.stop(true)
	mixing = 0.0
	shape.set_deferred("disabled", true)
	doll = Ragdoll.new()
	doll.start(self, push, struck, bones_were, bones_ago)
	struck = Vector3.INF


## Ends that, and gives back the weapon.
func get_up_now() -> void:
	if doll and is_instance_valid(doll):
		doll.finish()
		shape.set_deferred("disabled", false)
	doll = null


## Gets up from the way the body has come to lie, from the back or from the front, and says how long that takes.
func get_up() -> float:
	var world := skeleton.global_transform
	var at := func(b: String) -> Vector3: return world * skeleton.get_bone_global_pose(parts[b]).origin
	var hips: Vector3 = at.call("bip01 pelvis")
	var spine_: Vector3 = at.call("bip01 neck") - hips
	var chest: Vector3 = (at.call("bip01 l upperarm") - at.call("bip01 r upperarm")).cross(spine_)
	var on_back := chest.y > 0.0
	var clip := find_move(("staff_" if set_ == "jaffa" else "") + ("stand1" if on_back else "stand3"))
	lay = range(skeleton.get_bone_count()).map(func(b): return skeleton.get_bone_pose_rotation(b))
	lay_hips = world * skeleton.get_bone_global_pose(parts["bip01 pelvis"])
	get_up_now()
	var ahead := Vector3(spine_.x, 0, spine_.z) * (-1.0 if on_back else 1.0)
	if ahead.length() > 0.05:
		global_rotation = Vector3(0, atan2(-ahead.x, -ahead.z), 0)
	put(Vector3(hips.x, hips.y + 0.3, hips.z))
	from_ = global_transform
	to_ = global_transform
	hip = 0.0
	if clip == "":
		return 0.0
	legs.speed_scale = 1.0
	legs.play(clip)
	risen = 0.0
	rising = legs.get_animation(clip).length
	return rising


## Too close to the camera one is seen from inside. So one fades, first.
func fade(to: float) -> void:
	if absf(to - faded) < 0.01 and (to > 0.0) == (faded > 0.0):
		return
	faded = to
	if skins.is_empty():
		skins = main.meshes(holder)
	for m in skins:
		if is_instance_valid(m):
			m.set_instance_shader_parameter("gone", to)


func finish(delta: float) -> void:
	unsquare_hand()
	var body := shown()
	var c := get_viewport().get_camera_3d()
	var near := c != null and c.global_position.distance_to(global_position) < 40.0 and is_visible_in_tree()
	var on := legs.is_playing() and rising <= 0
	if stepup > 0 and not near:                                # nobody watches him: no step to show
		global_position = stepup_to
		stepup = 0
		stepup_t = 0.0
	var steps := ceili(delta / 0.01)
	for n in steps:                                           # a spring, in small steps so that it holds at any frame rate
		dip_v += (-dip * 190.0 - dip_v * 19.0) * delta / steps
		dip = clampf(dip + dip_v * delta / steps, -0.34, 0.06)
	lean_in(body.basis, delta)
	holder.global_transform = Transform3D(body.basis * Basis(Vector3.UP, hip if on else 0.0), body.origin)
	lift = 0.0
	if rising > 0:
		rising -= delta
		risen += delta
		holder.global_position.y -= 0.14                         # this clip stands on a higher floor
		var part := smoothstep(0.0, 0.55, risen)
		if part < 1.0:
			for b in lay.size():
				skeleton.set_bone_pose_rotation(b, lay[b].slerp(skeleton.get_bone_pose_rotation(b), part))
			var b: int = parts["bip01 pelvis"]
			var to: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(b)
			skeleton.set_bone_global_pose(b, skeleton.global_transform.affine_inverse() * lay_hips.interpolate_with(to, part))
		if rising <= 0:
			placed = [Vector3.INF, Vector3.INF]
			standing = false
	if on:
		var g: Dictionary = gaits.get(legs.current_animation, {})
		if not standing and g and near:                          # the hips go up and down no more than a pace like this needs
			lift = -((holder.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_pose(parts["bip01 pelvis"])).origin.y - g["high"] + stood) * (1.0 - bob)
		var wait_: bool = crouched and standing and (step_[0] >= 0 or step_[1] >= 0) and still < 0.8
		rise = lerpf(rise, 0.2 if wait_ else 0.0, 1.0 - exp(-delta * (16.0 if wait_ else 7.0)))
		upright = lerpf(upright, 0.27 if crouched and not standing and set_ != "staff" and set_ != "jaffa" else 0.0, 1.0 - exp(-delta * 9.0))
		lift += sunk + low + tall + rise + dip
		if stepup == 2:
			var dur := 0.14 + 0.16 * stepup_h
			stepup_t += delta
			lift += stepup_h * smoothstep(0.0, 1.0, clampf(maxf(stepup_t - 0.06, 0.0) / dur, 0.0, 1.0))      # the foot leads the body by a few pictures
			if stepup_t >= dur + 0.06:                         # up: the feet have their ground under them now
				var trail: int = 1 - stepup_foot
				var fwd_ := stepup_to - stepup_from
				fwd_.y = 0.0
				fwd_ = fwd_.normalized() if fwd_.length() > 0.01 else Vector3.ZERO
				spot[trail] = stepup_to - fwd_ * 0.2 + Vector3(0, sole, 0)      # the other foot comes up beside it, not through the ledge
				placed[trail] = spot[trail]                                    # and it is already there: no standing step is due from the floor below
				held[trail] = true
				for i_ in 2:                                                   # nothing of the climb's easing carries into the walk on top
					ease_[i_] = Vector3.ZERO
					ease_v[i_] = Vector3.ZERO
					foot_v[i_] = Vector3.ZERO
					reach_[i_] = -1.0
				climb = 0.0                                                    # the lift was no slope: the uneven-ground spring must not read it as one
				steps_ = 0.0
				stepup = 0
				stepup_t = 0.0
				global_position = stepup_to
				velocity = stepup_v
				from_ = global_transform
				to_ = global_transform
				body = shown()
				jolt = 0.0
				lift = 0.0
				if OS.has_environment("SG1_MOVE_LOG"):
					print("piece step-up done")
		holder.global_transform = Transform3D(holder.global_basis * Basis.from_euler(Vector3(tilt.y, 0, tilt.x)), body.origin + Vector3.UP * lift)
		if near:
			keep_knees(delta)
			if stepup == 1:
				stepup_t += delta
			plant(body, delta)
			if stepup > 0 and not (stepup == 1 and stepup_t < 0.05):      # past the first pictures of the swing the stepping leg follows the arc as given; the leg on the ground keeps its easing
				var rest_side: String = ["r", "l"][stepup_foot] if stepup_foot in [0, 1] else "r"
				soothe(["bip01 %s thigh" % rest_side, "bip01 %s calf" % rest_side, "bip01 %s foot" % rest_side], delta)
				var lead_side: String = ["l", "r"][stepup_foot] if stepup_foot in [0, 1] else "l"
				for bone in ["thigh", "calf", "foot"]:           # no stale easing waits for the stepping leg when it is taken back
					soothed.erase(parts.get("bip01 %s %s" % [lead_side, bone], -1))
			else:
				soothe(["bip01 l thigh", "bip01 l calf", "bip01 l foot", "bip01 r thigh", "bip01 r calf", "bip01 r foot"], delta)
			keep_hinges()
		else:
			soothed.clear()
			sunk = 0.0
			low = 0.0
			tall = 0.0
			placed = [Vector3.INF, Vector3.INF]
			hip *= exp(-delta * 8.0) if standing else 1.0
		twist(body.basis)
		straighten(delta)
		if near:
			stand_tall(body.basis, delta)
			watch(body, delta)
	if mixing > 0:
		mixing -= delta
		var w := smoothstep(0.0, 1.0, 1.0 - maxf(mixing, 0.0) / 0.22)
		var rises: bool = port_on and port < 1.0 and PORTS.get(set_, {}).has("at") and not arm_bones.is_empty()      # a long weapon goes from where it was straight up to the chest: the clip in between would drop it into one hand
		for i in uppers.size():
			var kept: bool = rises and (uppers[i] in arm_bones["l"] or uppers[i] in arm_bones["r"])
			skeleton.set_bone_pose_rotation(uppers[i], snap[i].slerp(skeleton.get_bone_pose_rotation(uppers[i]), 0.0 if kept else w))
	if near:
		if on:
			soothe(["bip01 spine", "bip01 spine1", "bip01 spine2", "bip01 neck", "bip01 head"], delta)
		carry_run(delta)
	level_barrel(delta)
	if is_instance_valid(lit) and barrel_bone >= 0:
		lit.global_position = barrel_mouth() + (aimed - barrel_mouth()).normalized() * 0.05
	if not near:
		arms_shown.clear()
	if near:
		carry(delta)
		if on or port > 0.0:                                    # also while a weapon goes up to the chest for a run
			if aim_at == Vector3.INF:                             # who aims has to hit
				soothe(["bip01 r upperarm", "bip01 r forearm"], delta)
			else:
				soothed.erase(parts.get("bip01 r upperarm", -1))
				soothed.erase(parts.get("bip01 r forearm", -1))
		else:                                               # the arms go back to their clip: only their own easing is let go (clearing all of it took the legs' ease away with every lowering of the weapon)
			for bone in ["upperarm", "forearm", "hand"]:
				soothed.erase(parts.get("bip01 r " + bone, -1))
		left_keeps(delta)
		clasp_on(delta)
		soothe(["bip01 l upperarm", "bip01 l forearm"], delta)      # last, or taking hold of the weapon is itself a jump
		if set_ == "spas12" and since_load < 0.5 or clasp >= 1.0 and (aim_at != Vector3.INF or shot_now()):
			clasp_on(0.0)                                       # he lowers the loaded weapon faster than an evened out arm follows, and a shot kicks faster
		cup_fingers(smoothstep(0.0, 1.0, clasp))
		firm_grip(delta)
		if staff_ != null and is_instance_valid(staff_) and set_ in ["staff", "jaffa"] and not doll and not arm_bones.is_empty():      # a Stinger is as long as a staff, but it is held by its grips
			square_hand()
			close_hand("r", 1.0)
			close_hand("l", maxf(smoothstep(0.0, 1.0, clasp), smoothstep(0.0, 1.0, squeezed)))
		if set_ in PORTS and PORTS[set_].has("at") and not doll:
			if arm_bones.is_empty():
				arms_of()
			for side in ["l", "r"]:
				for b in arm_bones[side]:
					arms_shown[b] = skeleton.get_bone_pose_rotation(b)
		else:
			arms_shown.clear()
		sleeves()
		bones_were = bones_are
		bones_ago = delta
		bones_are = {}
		var world := skeleton.global_transform
		for l in Ragdoll.LIMBS:
			if parts.has(l[1]):
				bones_are[parts[l[1]]] = world * skeleton.get_bone_global_pose(parts[l[1]])
	if face and near and c.global_position.distance_to(global_position) < Face.NEAR:
		face.asleep = doll != null
		face.strain = 0.55 if aim_at != Vector3.INF and not doll and face.clock < 0 else 0.0
		face.move(delta)


## Where the clip of a shot alone points the barrel, as the body sees it.
func barrel_in_shot(at: float) -> Vector3:
	var a := arms.get_animation(find_move(SETS[set_]["fire"]))
	if not grips.has(a):
		grips[a] = Gaits.tracks_of(a, skeleton)
	return (Gaits.pose(a, grips[a], skeleton, chain_to(barrel_bone), at).basis * barrel_axis).normalized()


## Chest, arms and weapon turn together until the barrel points at what will be hit.
func level_barrel(delta: float) -> void:
	raised = move_toward(raised, 1.0 if aim_at != Vector3.INF and squeezed <= 0 else 0.0, delta * (9.0 if aim_at != Vector3.INF else 5.0))
	off_line = 0.0
	if as_held or raised <= 0 or barrel_bone < 0 or spine < 0 or doll:
		return
	if aim_at != Vector3.INF:
		aimed = aim_at
	var world := skeleton.global_transform
	var turned := world.basis.orthonormalized()
	# a shotgun throws the muzzle up and the shoulders back. Turning the barrel back onto its target meanwhile would push the whole chest forward instead
	var thrown := Quaternion.IDENTITY
	if set_ == "spas12" and arms.is_playing() and arms.current_animation == find_move(SETS[set_]["fire"]) and arms.current_animation_position > 0.001:      # who only aims stands in its first picture
		var by_ := Quaternion(barrel_in_shot(0.0), barrel_in_shot(arms.current_animation_position))
		if by_.get_angle() > 0.001:
			thrown = Quaternion((turned * by_.get_axis()).normalized(), by_.get_angle())
	for n in 4:
		var hand := world * skeleton.get_bone_global_pose(barrel_bone)
		var axis := (hand.basis * barrel_axis).normalized()
		if barrel_sign == 0:
			barrel_sign = 1 if axis.dot(aimed - hand.origin) > 0 else -1
		axis *= barrel_sign
		var want: Vector3 = (aimed - hand * barrel_tips[1 if barrel_sign > 0 else 0]).normalized()
		want = thrown * want
		off_line = axis.angle_to(want)
		if off_line < 0.002 or n == 3:
			break
		var much := smoothstep(0.0, 1.0, raised) * minf(1.0, 1.0 / off_line)
		if aim_at == Vector3.INF:                                # lowered: an arm that already swings elsewhere does not take the back along
			much *= 1.0 - smoothstep(0.3, 0.8, off_line)
		if want.y > axis.y and Vector2(want.x, want.z).length() > 0.2 and Vector2(axis.x, axis.z).length() > 0.2:
			# the back would bend all the way for it: it turns and takes a part (none for a staff at the hip), and the arms lift the weapon from their shoulders
			var level := Quaternion(Vector3(axis.x, 0, axis.z).normalized(), Vector3(want.x, 0, want.z).normalized())
			set_global(spine, turned.inverse() * Basis(Quaternion.IDENTITY.slerp(level, much)) * turned * skeleton.get_bone_global_pose(spine).basis)
			var share := 0.0 if staff_ != null else 0.3 if set_ == "zat" else 0.45
			var rise_ := Quaternion((level * axis).normalized(), want)
			set_global(spine, turned.inverse() * Basis(Quaternion.IDENTITY.slerp(rise_, much * share)) * turned * skeleton.get_bone_global_pose(spine).basis)
			var lift_ := turned.inverse() * Basis(Quaternion.IDENTITY.slerp(rise_, much * (1.0 - share))) * turned
			if arm_bones.is_empty():
				arms_of()
			for side in ["r"] if set_ == "zat" else ["l", "r"]:
				set_global(arm_bones[side][0], lift_ * skeleton.get_bone_global_pose(arm_bones[side][0]).basis)
			continue
		var by := Quaternion.IDENTITY.slerp(Quaternion(axis, want), much)
		var there := skeleton.get_bone_global_pose(spine).basis
		set_global(spine, turned.inverse() * Basis(by) * turned * there)


## In a full run a long weapon is held before the chest in both hands and its muzzle looks where he runs, a little to the left; one in a single hand
## swings with the arm, but it stays upright and points ahead and at the ground. The original's fast run lets everything dangle behind the hip.
## at: the grip from the middle of the shoulders (right, up, ahead); muzzle: how far it points to the left and up, in degrees, as the body sees it.
const PORTS := {
	"p90": {"at": Vector3(0.12, -0.27, 0.22), "muzzle": Vector2(16, -8)},
	"spas12": {"at": Vector3(0.16, -0.28, 0.12), "muzzle": Vector2(26, 2)},
	"pistol": {"muzzle": Vector2(6, -28)}, "zat": {"muzzle": Vector2(6, -28)},
}

## How the bone that holds the weapon is turned when the muzzle points there and the weapon stands upright.
func pointed(left: float, up_: float) -> Basis:
	var stands := func(way: Vector3) -> Basis:
		var right := way.cross(Vector3.UP).normalized()
		return Basis(way, right.cross(way), right)
	var way := Basis(Vector3.UP, deg_to_rad(left)) * Basis(Vector3.RIGHT, deg_to_rad(up_)) * Vector3.FORWARD
	return global_basis.orthonormalized() * stands.call(way) * (stands.call(barrel_axis * (-1.0 if barrel_sign < 0 else 1.0)) as Basis).inverse()


func sprinting() -> bool:
	return not standing and not crouched and air_time <= 0.1 and legs.current_animation == find_move(SETS[set_].get("sprint", "-"))


func arms_of() -> void:
	for side in ["l", "r"]:
		arm_bones[side] = [parts["bip01 %s upperarm" % side], parts["bip01 %s forearm" % side], parts["bip01 %s hand" % side]]


func chain_to(b: int) -> Array:
	var out := []
	while b >= 0:
		out.push_front(b)
		b = skeleton.get_bone_parent(b)
	return out


## The chest: right, up and back of it, from the middle between the shoulders.
func chest_of(left: Vector3, right: Vector3, neck: Vector3, low_: Vector3) -> Transform3D:
	var x := (right - left).normalized()
	var y := neck - low_
	y = (y - x * y.dot(x)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), (left + right) / 2.0)


## The original lays the left hand into the barrel of the shotgun, in front of its fore-end, with straight fingers. Here it holds the fore-end from below.
## All as the weapon sees it (ahead, up, right): where the knuckles are, which way the hand and its palm point, and then both joints of each finger.
const CUPS := {
	"spas12": {"at": Vector3(0.235, -0.062, 0.034), "ahead": Vector3(0.62, 0.26, 0.74), "palm": Vector3(-0.17, 0.96, -0.2),
		"finger1": [Vector3(0.15, 0.95, 0.28), Vector3(0.1, 0.98, -0.18)], "finger2": [Vector3(0.1, 0.95, 0.28), Vector3(0.05, 0.98, -0.18)],
		"finger0": [Vector3(0.6, 0.75, -0.25), Vector3(0.55, 0.83, 0.0)]},
}


func cupped(cup: Dictionary) -> Transform3D:
	var one := skeleton.get_bone_pose_position(parts["bip01 l finger1"])
	var two := skeleton.get_bone_pose_position(parts["bip01 l finger2"])
	var ahead := ((one + two) / 2.0).normalized()
	var across := (one - two - ahead * (one - two).dot(ahead)).normalized()
	var own := Basis(ahead, across, ahead.cross(across))
	var x: Vector3 = (cup["ahead"] as Vector3).normalized()
	var z: Vector3 = ((cup["palm"] as Vector3) - x * x.dot(cup["palm"])).normalized()
	var b := Basis(x, z.cross(x), z) * own.inverse()
	return Transform3D(b, (cup["at"] as Vector3) - b * ((one + two) / 2.0))


func cup_fingers(much: float) -> void:
	if much <= 0.0 or not CUPS.has(set_) or not parts.has("bip01 l finger1"):
		return
	var gun_ := skeleton.get_bone_global_pose(barrel_bone).basis.orthonormalized()
	for f in ["finger0", "finger1", "finger2"]:
		for i in 2:
			var b: int = parts.get("bip01 l " + f + ("1" if i else ""), -1)
			if b < 0:
				continue
			var was_ := skeleton.get_bone_pose_rotation(b)
			var here := skeleton.get_bone_global_pose(b).basis.orthonormalized()
			set_global(b, Basis(Quaternion(here.x, gun_ * (CUPS[set_][f][i] as Vector3).normalized())) * here)      # a finger's bone points along its x
			skeleton.set_bone_pose_rotation(b, was_.slerp(skeleton.get_bone_pose_rotation(b), much))


## Whether the arms play a shot.
func shot_now() -> bool:
	return arms.is_playing() and arms.current_animation == find_move(SETS[set_].get("fire", "-"))


var firm := 0.0                                            # how much the right hand has the fingers it aims with

## Walking and running the original leaves the fingers of the right hand open beside the grip: they stay closed as they are when he aims.
func firm_grip(delta: float) -> void:
	if not set_ in ["p90", "pistol", "spas12", "zat"] or doll or barrel_bone < 0:
		firm = 0.0
		return
	var fingers: Dictionary = grip_of().get("fingers", {})
	if fingers.is_empty():
		return
	var busy := arms.is_playing() and not arms.current_animation in holds() and not shot_now()      # it loads, or points at something
	firm = move_toward(firm, 0.0 if busy else 1.0, delta / 0.12)
	if firm <= 0.0:
		return
	for b in fingers:
		skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b).slerp(fingers[b], smoothstep(0.0, 1.0, firm)))
	if set_ == "pistol":                                       # the left one lets go of it with its fingers closed
		for b in grip_of()["fingers_l"]:
			skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b).slerp(grip_of()["fingers_l"][b], smoothstep(0.0, 1.0, firm) * smoothstep(0.0, 0.3, clasp)))
	if TRIGGERS.has(set_) and parts.has("bip01 r finger1"):
		var hand := skeleton.get_bone_global_pose(arm_bones["r"][2]).basis.orthonormalized()
		for i in 2:
			var b: int = parts["bip01 r finger1" + ("1" if i else "")]
			var was_ := skeleton.get_bone_pose_rotation(b)
			var here := skeleton.get_bone_global_pose(b).basis.orthonormalized()
			set_global(b, Basis(Quaternion(here.x, hand * (TRIGGERS[set_][i] as Vector3).normalized())) * here)
			skeleton.set_bone_pose_rotation(b, was_.slerp(skeleton.get_bone_pose_rotation(b), smoothstep(0.0, 1.0, firm)))


## The index finger goes around the handle of a Zat; the original points it past it. Both joints, as the hand sees them (ahead, up, away from the palm).
const TRIGGERS := {"zat": [Vector3(0.92, 0.1, -0.38), Vector3(-0.2, 0.05, -0.98)]}
## Where the left hand of the others is on a weapon, as the weapon sees it, for somebody whose clip has it elsewhere: Jackson's lay on his right one.
const HOLDS := {"p90": Vector3(0.0828, -0.0698, -0.0728)}


func grip_of() -> Dictionary:
	if grips.has(set_):
		return grips[set_]
	if arm_bones.is_empty():
		arms_of()
	var out := {}
	var clip := find_move(SETS[set_]["fire"])
	var swing := find_move(SETS[set_].get("sprint", ""))
	if clip:
		var a := legs.get_animation(clip)
		var tracks := Gaits.tracks_of(a, skeleton)
		var to: Transform3D = holder.global_transform.affine_inverse() * skeleton.global_transform
		var r := to * Gaits.pose(a, tracks, skeleton, chain_to(arm_bones["r"][2]), 0.0)
		var l := to * Gaits.pose(a, tracks, skeleton, chain_to(arm_bones["l"][2]), 0.0)
		out = {"r": r, "l": r.affine_inverse() * l}
		var wb: int = barrel_bone if barrel_bone >= 0 else parts.get("bone weapon", parts.get("weapon bone", -1))
		if wb >= 0:                                           # both hands as the weapon itself sees them: the hold the carry and the clasp solve to
			var w: Transform3D = to * Gaits.pose(a, tracks, skeleton, chain_to(wb), 0.0)
			out["r_in_w"] = w.affine_inverse() * r
			out["l_in_w"] = w.affine_inverse() * l
			if HOLDS.has(set_) and (out["l_in_w"] as Transform3D).origin.distance_to(HOLDS[set_]) > 0.03:
				out["l_in_w"] = Transform3D((out["l_in_w"] as Transform3D).basis, HOLDS[set_])
				out["l"] = (out["r_in_w"] as Transform3D).affine_inverse() * (out["l_in_w"] as Transform3D)
			if CUPS.has(set_) and parts.has("bip01 l finger1"):
				out["l_in_w"] = cupped(CUPS[set_])
				out["l"] = (out["r_in_w"] as Transform3D).affine_inverse() * (out["l_in_w"] as Transform3D)
		out["fingers"] = {}
		out["fingers_l"] = {}
		for f in ["r finger0", "r finger01", "r finger1", "r finger11", "r finger2", "r finger21", "l finger0", "l finger01", "l finger1", "l finger11", "l finger2", "l finger21"]:
			var b: int = parts.get("bip01 " + f, -1)
			if b >= 0:
				out["fingers" if f[0] == "r" else "fingers_l"][b] = (Gaits.pose(a, tracks, skeleton, [skeleton.get_bone_parent(b)], 0.0).affine_inverse() * Gaits.pose(a, tracks, skeleton, [skeleton.get_bone_parent(b), b], 0.0)).basis.get_rotation_quaternion()
		for side in ["l", "r"]:                               # which way each elbow opens, from a clip in which both are well bent
			var u := to * Gaits.pose(a, tracks, skeleton, chain_to(arm_bones[side][0]), 0.0)
			var f := to * Gaits.pose(a, tracks, skeleton, chain_to(arm_bones[side][1]), 0.0)
			var h: Transform3D = r if side == "r" else l
			var axis := (f.origin - u.origin).normalized().cross((h.origin - f.origin).normalized())
			if axis.length() > 0.2:
				hinges[side] = u.basis.orthonormalized().inverse() * axis.normalized()
			wrists[side] = (skeleton.get_bone_global_rest(arm_bones[side][1]).basis.orthonormalized().inverse() * skeleton.get_bone_global_rest(arm_bones[side][2]).basis.orthonormalized()).orthonormalized()
		if PORTS.has(set_) and not PORTS[set_].has("at") and swing:      # the free left arm, half a step later and as in a mirror, is what the right one does
			var s := legs.get_animation(swing)
			var t := Gaits.tracks_of(s, skeleton)
			var list := []
			for i in 24:
				var when := s.length * i / 24.0
				var at_ := func(b: String) -> Vector3: return Gaits.pose(s, t, skeleton, chain_to(parts[b]), when).origin
				var c := chest_of(at_.call("bip01 l upperarm"), at_.call("bip01 r upperarm"), at_.call("bip01 neck"), at_.call("bip01 spine1")).affine_inverse()
				list.append([c * at_.call("bip01 l hand"), c * at_.call("bip01 l forearm")])
			out["swing"] = list
	grips[set_] = out
	return out


## Brings a hand to a place, with the elbow towards another one.
func reach(side: String, goal: Vector3, elbow: Vector3, much: float, hand: Variant) -> void:
	var b: Array = arm_bones[side]
	var world := skeleton.global_transform
	var was_: Array = b.map(func(i): return skeleton.get_bone_pose_rotation(i))
	var s: Transform3D = world * skeleton.get_bone_global_pose(b[0])
	var e: Transform3D = world * skeleton.get_bone_global_pose(b[1])
	var h: Transform3D = world * skeleton.get_bone_global_pose(b[2])
	var up_ := s.origin.distance_to(e.origin)
	var down := e.origin.distance_to(h.origin)
	var way := goal - s.origin
	var far := clampf(way.length(), absf(up_ - down) + 0.03, (up_ + down) * 0.985)
	way = way.normalized()
	var out := elbow - s.origin
	out = (out - way * out.dot(way)).normalized()
	var x := (up_ * up_ - down * down + far * far) / (2.0 * far)
	var knee_ := s.origin + way * x + out * sqrt(maxf(up_ * up_ - x * x, 0.0))
	var into := world.basis.orthonormalized().inverse()
	var along := (knee_ - s.origin).normalized()
	var upper := Basis(Quaternion((e.origin - s.origin).normalized(), along)) * s.basis.orthonormalized()
	var fold := along.cross((s.origin + way * far - knee_).normalized())
	if hinges.has(side) and fold.length() > 0.05:            # an elbow is a hinge: the upper arm rolls until it opens the right way, or the sleeve folds over and seems to end there
		var has: Vector3 = upper * (hinges[side] as Vector3)
		has = (has - along * has.dot(along)).normalized()
		upper = Basis(along, has.signed_angle_to(fold.normalized(), along) * smoothstep(0.05, 0.3, fold.length())) * upper      # an arm nearly straight says less and less about which way
	set_global(b[0], into * upper)
	e = world * skeleton.get_bone_global_pose(b[1])
	h = world * skeleton.get_bone_global_pose(b[2])
	var fore := (s.origin + way * far - e.origin).normalized()
	var lower := Basis(Quaternion((h.origin - e.origin).normalized(), fore)) * e.basis.orthonormalized()
	if hand is Basis:                                        # the forearm takes half of what the hand is turned about it, as the two bones in it do
		var asks: Quaternion = ((hand as Basis).orthonormalized() * (lower * wrists.get(side, Basis.IDENTITY)).inverse()).get_rotation_quaternion()
		var about := Vector3(asks.x, asks.y, asks.z).dot(fore)
		lower = Basis(fore, wrapf(2.0 * atan2(about, asks.w), -PI, PI) * 0.5) * lower
	set_global(b[1], into * lower)
	if hand is Basis:
		set_global(b[2], into * (hand as Basis))
	for i in 3:
		skeleton.set_bone_pose_rotation(b[i], was_[i].slerp(skeleton.get_bone_pose_rotation(b[i]), much))


func carry_run(delta: float) -> void:
	var races: bool = not standing and not crouched and legs.current_animation == find_move(SETS[set_].get("sprint", "-"))      # also off the last stair: the clip alone lets the weapon hang from one hand
	var on: bool = set_ in PORTS and races and not up and not doll and rising <= 0 and not arms.is_playing()
	port_on = on
	port = move_toward(port, 1.0 if on else 0.0, delta / (0.22 if on else 0.16))
	if port <= 0 or not set_ in PORTS or doll or not parts.has("bip01 spine1"):
		return
	if arm_bones.is_empty():
		arms_of()
	var g := grip_of()
	if g.is_empty():
		return
	var w := smoothstep(0.0, 1.0, port)
	var world := skeleton.global_transform
	# the run is the P90's: another weapon lies in the hand a little differently in it than in its own clips, by up to 15 degrees
	var r_in_w := Transform3D.IDENTITY
	if barrel_bone >= 0:
		r_in_w = skeleton.get_bone_global_pose(barrel_bone).affine_inverse() * skeleton.get_bone_global_pose(arm_bones["r"][2])
	var at_ := func(b: String) -> Vector3: return world * skeleton.get_bone_global_pose(parts[b]).origin
	var chest := chest_of(at_.call("bip01 l upperarm"), at_.call("bip01 r upperarm"), at_.call("bip01 neck"), at_.call("bip01 spine1"))
	var round_ := fposmod(legs.current_animation_position / maxf(legs.current_animation_length, 0.1), 1.0) if legs.current_animation else 0.0      # when he is dead nothing plays
	if g.has("swing"):
		var list: Array = g["swing"]
		var i := fposmod(round_ + 0.5, 1.0) * list.size()
		var a: Array = list[int(i) % list.size()]
		var b: Array = list[(int(i) + 1) % list.size()]
		var over := Vector3(-1, 1, 1)
		var held_: Variant = null
		if barrel_bone >= 0:
			held_ = pointed(PORTS[set_]["muzzle"].x, PORTS[set_]["muzzle"].y) * r_in_w.basis.orthonormalized()
		reach("r", chest * (a[0].lerp(b[0], fmod(i, 1.0)) * over), chest * (a[1].lerp(b[1], fmod(i, 1.0)) * over), w, held_)
		return
	var p: Dictionary = PORTS[set_]
	var part := round_ * TAU
	var turn := pointed(p["muzzle"].x + sin(part) * 4.0, p["muzzle"].y + sin(part * 2.0) * 1.5)
	var place: Vector3 = p["at"] + Vector3(sin(part) * 0.018, cos(part * 2.0) * 0.01, 0)
	var gun := Transform3D(turn, chest * Vector3(place.x, place.y, -place.z))      # where the weapon goes, not the hand
	if recoil > 0.0:
		gun.origin += gun.basis.z * 0.012 * recoil
		gun.basis = Basis(Vector3.RIGHT, deg_to_rad(1.6) * recoil) * gun.basis
		recoil = maxf(recoil - delta / 0.07, 0.0)
	if not g.has("r_in_w"):
		return
	var r: Transform3D = gun * r_in_w
	var l: Transform3D = gun * (g["l_in_w"] as Transform3D)
	reach("r", r.origin, chest * Vector3(0.52, -0.42, 0.06), w, r.basis)
	reach("l", l.origin, chest * Vector3(-0.46, -0.46, 0.02), w, l.basis)
	if OS.has_environment("SG1_MOVE_LOG") and w >= 0.999:
		var hnow: Vector3 = world * skeleton.get_bone_global_pose(arm_bones["r"][2]).origin
		var snow: Vector3 = world * skeleton.get_bone_global_pose(arm_bones["r"][0]).origin
		if hnow.distance_to(r.origin) > 0.004:
			print("piece reach r at full port short %.3f, shoulder to goal %.3f, shoulder to hand %.3f, elbow to goal %.3f" % [hnow.distance_to(r.origin), snow.distance_to(r.origin), snow.distance_to(hnow), (world * skeleton.get_bone_global_pose(arm_bones["r"][1]).origin).distance_to(r.origin)])
		if barrel_bone >= 0:
			var bt: Transform3D = world * skeleton.get_bone_global_pose(barrel_bone)
			print("piece gun bone vs gun frame: %s, turned %.1f deg" % [(bt.origin - gun.origin).snappedf(0.001), rad_to_deg(bt.basis.orthonormalized().get_rotation_quaternion().angle_to(gun.basis.orthonormalized().get_rotation_quaternion()))])


## The sleeve from the elbow to the wrist hangs on two bones of its own, which belong to the upper arm and not to the forearm. The clips move them; whoever
## moves an arm by hand has to take them along, or the sleeve stays behind and the hand seems to have come off.
func sleeves() -> void:
	for side in ["l", "r"]:
		var f: int = parts.get("bip01 %s forearm" % side, -1)
		var h: int = parts.get("bip01 %s hand" % side, -1)
		if f < 0 or h < 0:
			continue
		var fore := skeleton.get_bone_global_pose(f)
		var rest := skeleton.get_bone_global_rest(f)
		var along := (skeleton.get_bone_global_pose(h).origin - fore.origin).normalized()
		var still_: Basis = fore.basis.orthonormalized() * rest.basis.orthonormalized().inverse() * skeleton.get_bone_global_rest(h).basis.orthonormalized()
		var by := (skeleton.get_bone_global_pose(h).basis.orthonormalized() * still_.inverse()).get_rotation_quaternion()
		var turned := wrapf(2.0 * atan2(Vector3(by.x, by.y, by.z).dot(along), by.w), -PI, PI)
		for part in [["foretwist", 0.33], ["foretwist1", 0.66]]:      # the nearer the wrist, the more it turns with the hand
			var b: int = parts.get("bip01 %s %s" % [side, part[0]], -1)
			if b < 0:
				continue
			var goal := fore * (rest.affine_inverse() * skeleton.get_bone_global_rest(b))
			goal.basis = Basis(along, turned * part[1]) * goal.basis
			var over := skeleton.get_bone_global_pose(skeleton.get_bone_parent(b)).affine_inverse() * goal
			skeleton.set_bone_pose_position(b, over.origin)
			skeleton.set_bone_pose_rotation(b, over.basis.get_rotation_quaternion())


var since_load := 9.0                                      # since shells last went in

## Last of all the left hand goes back to where it holds a long weapon. Chest, right arm and left arm are each evened out by themselves, and while
## he ran or fired the hand hung in the air beside the weapon.
func clasp_on(delta: float) -> void:
	var pole := set_ in ["staff", "jaffa"]
	if not (pole or set_ in ["p90", "spas12", "pistol"]) or doll or not parts.has("bip01 spine1") or barrel_bone < 0:
		clasp = 0.0
		return
	if arm_bones.is_empty():
		arms_of()
	var g := grip_of()
	if not g.has("l_in_w"):
		return
	var world := skeleton.global_transform
	var l: Transform3D = world * skeleton.get_bone_global_pose(barrel_bone) * (g["l_in_w"] as Transform3D)
	var has: Vector3 = world * skeleton.get_bone_global_pose(arm_bones["l"][2]).origin
	var away := has.distance_to(l.origin)
	if pole and staff_ != null and is_instance_valid(staff_):      # along a staff a hand may be anywhere, but it is closed around it
		var along := (staff_.global_basis * staff_axis).normalized()
		l.origin += along * clampf((has - l.origin).dot(along), -0.45, 0.45)
		away = has.distance_to(l.origin)                         # from the shaft itself, wherever along it the hand will go
		var place_ := (l.origin - staff_.global_position).dot(along)
		l.origin += along * (thin_place(place_, world * skeleton.get_bone_global_pose(arm_bones["l"][0]).origin, (skeleton.get_bone_pose_position(arm_bones["l"][1]).length() + skeleton.get_bone_pose_position(arm_bones["l"][2]).length()) * world.basis.get_scale().x) - place_)
		if parts.has("bip01 l finger1"):
			var palm := palm_of("l", l)
			var slant := asin(clampf(along.dot(palm.basis.x), -1.0, 1.0)) * signf(along.dot(palm.basis.y))
			l.basis = Basis(palm.basis.z, signf(slant) * clampf(absf(slant) - 0.15, 0.0, 0.65) * (1.0 if palm.basis.determinant() < 0 else -1.0)) * l.basis      # a shaft lies across a hand, not along it
			palm = palm_of("l", l, shaft_at(palm.origin)[1])
			l.origin += l_on_shaft(l.origin, palm.origin, along)
	var busy := arms.is_playing() and not arms.current_animation in holds() and arms.current_animation != find_move(SETS[set_].get("fire", ""))      # it loads, or points at something
	var loads := set_ == "spas12" and arms.is_playing() and arms.current_animation in ["spas12_reload1", "spas12_reload2", "spas12_reload3"].map(find_move)
	since_load = 0.0 if loads else since_load + delta
	busy = busy and not loads                                 # a shotgun lies in this hand all the while
	var on: bool = rising <= 0 and not busy and (set_ == "spas12" and since_load < 0.5 or away < (0.2 if pole else 0.28 if set_ == "spas12" else 0.16) or set_ == "staff" and not standing and running == "run" or not pole and set_ != "pistol" and (up or aiming() or aim_at != Vector3.INF or port > 0.0 or running == "run" and not standing))      # a hand that hangs free in its clip stays free
	if pole and squeezed > 0.0:
		on = false
	if set_ == "pistol" and clasp > 0.0 and not busy and sprinting() and port < 0.6:
		on = true                                             # after a shot on the run it stays until the arm swings: the legs' clip has it out ahead, on a longer weapon
	clasp = move_toward(clasp, 1.0 if on else 0.0, delta / 0.14)
	if clasp > 0.0:
		reach("l", l.origin, world * skeleton.get_bone_global_pose(arm_bones["l"][1]).origin, smoothstep(0.0, 1.0, clasp), l.basis.orthonormalized())


var kept_left := 0.0                                       # how much the left hand alone bears the weapon

## While a shotgun is loaded the right hand lets go of it and fetches shells, and the left one holds it by its fore-end. The weapon hangs on the right hand's
## bone, so it is put into the left hand here, or it would fly to the belt and back with each shell.
func left_keeps(delta: float) -> void:
	if set_ != "spas12" or doll or barrel_bone < 0:
		kept_left = 0.0
		return
	var want := 0.0
	var first_ := find_move("spas12_reload1")
	var last_ := find_move("spas12_reload3")
	if arms.is_playing() and first_ and last_:
		var part := arms.current_animation_position
		if arms.current_animation == first_:
			want = smoothstep(0.15, 0.38, part)               # seconds in the clip: here the right hand opens
		elif arms.current_animation == find_move("spas12_reload2"):
			want = 1.0
		elif arms.current_animation == last_:
			want = 1.0 - smoothstep(0.0, 0.19, part)           # and here it is back on the grip
	kept_left = want if want > kept_left else move_toward(kept_left, want, delta / 0.08)
	var own := skeleton.get_bone_rest(barrel_bone).origin
	if kept_left <= 0.0:
		if skeleton.get_bone_pose_position(barrel_bone) != own:
			skeleton.set_bone_pose_position(barrel_bone, own)
		return
	if arm_bones.is_empty():
		arms_of()
	if not grips.has("spas12 left"):
		var a := legs.get_animation(last_)
		var tracks := Gaits.tracks_of(a, skeleton)
		grips["spas12 left"] = Gaits.pose(a, tracks, skeleton, chain_to(arm_bones["l"][2]), 0.57).affine_inverse() * Gaits.pose(a, tracks, skeleton, chain_to(barrel_bone), 0.57)
	var hand := skeleton.get_bone_global_pose(skeleton.get_bone_parent(barrel_bone))
	var right_ := hand * Transform3D(Basis(skeleton.get_bone_pose_rotation(barrel_bone)), own)
	var left_: Transform3D = skeleton.get_bone_global_pose(arm_bones["l"][2]) * (grips["spas12 left"] as Transform3D)
	var to := hand.affine_inverse() * right_.interpolate_with(left_, kept_left)
	skeleton.set_bone_pose_position(barrel_bone, to.origin)
	skeleton.set_bone_pose_rotation(barrel_bone, to.basis.get_rotation_quaternion())


var gripped := INF                                         # where along the staff the left hand is
static var girths := {}                                    # of each staff: how thick it is, every 2 cm from its lower end, and where its middle is: the shaft lies a centimetre beside its own zero line

## Cuts the staff every 2 cm and measures what is there.
func girth() -> Array:
	var key: String = String(staff_.scene_file_path) + str(staff_ends)
	if not girths.has(key):
		var frame := staff_.global_transform.orthonormalized().affine_inverse()
		var k := staff_axis.max_axis_index()
		var count := int((staff_ends[1] - staff_ends[0]) / 0.02) + 1
		var low_ := PackedVector3Array()
		var high_ := PackedVector3Array()
		low_.resize(count)
		high_.resize(count)
		low_.fill(Vector3.INF)
		high_.fill(-Vector3.INF)
		for m in main.meshes(staff_):
			var into: Transform3D = frame * m.global_transform
			for n in m.mesh.get_surface_count():
				var lists: Array = m.mesh.surface_get_arrays(n)
				var at_: PackedVector3Array = into * (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				var order: PackedInt32Array = lists[Mesh.ARRAY_INDEX]
				for i in order.size():
					var a := at_[order[i]]
					var b := at_[order[i + 1 if i % 3 < 2 else i - 2]]
					if a[k] > b[k]:                               # the triangle on the other side has this edge the other way round
						continue
					var h := ceili((a[k] - staff_ends[0]) / 0.02)
					while h < count and staff_ends[0] + h * 0.02 <= b[k]:
						var q := a.lerp(b, (staff_ends[0] + h * 0.02 - a[k]) / maxf(b[k] - a[k], 0.00001))
						if h >= 0:
							low_[h] = low_[h].min(q)
							high_[h] = high_[h].max(q)
						h += 1
		var thick := PackedFloat32Array()
		var mid := PackedVector3Array()
		for h in count:
			var there := low_[h].x < INF
			var wide := (high_[h] - low_[h]) / 2.0 if there else Vector3.ZERO
			wide[k] = 0.0
			var c := (high_[h] + low_[h]) / 2.0 if there else Vector3.ZERO
			c[k] = 0.0
			thick.append((wide.x + wide.y + wide.z) / 2.0)
			mid.append(c)
		girths[key] = [thick, mid]
		if OS.has_environment("SG1_SWEEP"):
			print("piece girth ", key, " ", Array(thick).map(func(x): return snappedf(x, 0.001)))
	return girths[key]


## The shaft where a hand is: a point on its middle line, and half its thickness.
func shaft_at(hand: Vector3) -> Array:
	var g := girth()
	var along := (staff_.global_basis * staff_axis).normalized()
	var place_ := (hand - staff_.global_position).dot(along)
	var i := roundi((place_ - staff_ends[0]) / 0.02)
	var mid := Vector3.ZERO
	var thick := 0.0
	var n := 0
	for h in range(maxi(i - 2, 0), mini(i + 3, g[0].size())):      # as wide as a hand
		mid += g[1][h]
		thick += g[0][h]
		n += 1
	if n == 0:
		return [staff_.global_position + along * place_, 0.02]
	return [staff_.global_position + along * place_ + staff_.global_basis.orthonormalized() * (mid / n), clampf(thick / n, 0.015, 0.035)]


## Where a hand fits around the staff, near a place along it: beside a knob, not on it.
func thin_place(at: float, shoulder: Vector3, arm: float) -> float:
	var list: PackedFloat32Array = girth()[0]
	var best := at
	var least := INF
	for step in range(-8, 9):
		var i := roundi((at - staff_ends[0]) / 0.02) + step
		if i < 2 or i > list.size() - 3:
			continue
		var worst := 0.0
		for h in range(i - 2, i + 3):
			worst = maxf(worst, list[h])
		var there: float = staff_ends[0] + i * 0.02
		var far: float = (staff_.global_position + (staff_.global_basis * staff_axis).normalized() * there).distance_to(shoulder)
		var bad := worst + absf(step) * 0.0006 + maxf(far - arm * 0.9, 0.0) * 2.0 - (0.008 if absf(there - gripped) < 0.015 else 0.0)      # within the arm's reach, and not another place every moment
		if bad < least:
			least = bad
			best = there
	gripped = best
	return best


## How far a hand has to go for the shaft to lie in its palm.
func l_on_shaft(_at: Vector3, palm: Vector3, along: Vector3) -> Vector3:
	var off_: Vector3 = shaft_at(palm)[0] - palm
	return off_ - along * off_.dot(along)


const SHAFT := 0.02                                        # half as thick as a staff, where nothing is measured
const FLESH := 0.011                                       # half as thick as a finger

## Where the middle of a shaft lies in a closed hand; x along the fingers, y towards the index finger, z out of the palm.
func palm_of(side: String, hand: Transform3D, thick := SHAFT) -> Transform3D:
	var one := skeleton.get_bone_pose_position(parts["bip01 %s finger1" % side])
	var two := skeleton.get_bone_pose_position(parts["bip01 %s finger2" % side])
	var ahead := ((one + two) / 2.0).normalized()
	var across := (one - two - ahead * (one - two).dot(ahead)).normalized()
	var out := ahead.cross(across) * (1.0 if side == "l" else -1.0)
	var b := hand.basis.orthonormalized()
	var in_ := Basis(b * ahead, b * across, b * out)
	return Transform3D(in_, hand.origin + in_.x * ((one + two).length() / 2.0 - 0.022) + in_.z * (thick + FLESH))


## Fingers and thumb close around the shaft of a staff: each joint turns about the shaft until its far end lies on it.
func close_hand(side: String, much: float) -> void:
	if much <= 0.0 or not parts.has("bip01 %s finger1" % side):
		return
	var world := skeleton.global_transform
	var axis := (staff_.global_basis * staff_axis).normalized()
	var palm := palm_of(side, world * skeleton.get_bone_global_pose(arm_bones[side][2]))
	var shaft := shaft_at(palm.origin)
	var middle: Vector3 = shaft[0]
	var gap := middle - palm.origin
	much *= 1.0 - smoothstep(0.03, 0.07, (gap - axis * gap.dot(axis)).length())      # it holds something else, or nothing
	if much <= 0.0:
		return
	var into := world.basis.orthonormalized().inverse()
	var flat := func(v: Vector3) -> Vector3: return v - axis * v.dot(axis)
	var round_ := signf(axis.dot(palm.basis.x.cross(palm.basis.z)))      # which way fingers go about the shaft; a thumb comes to meet them
	for f in ["finger1", "finger2", "finger0"]:
		var a: int = parts.get("bip01 %s %s" % [side, f], -1)
		var b: int = parts.get("bip01 %s %s1" % [side, f], -1)
		if a < 0 or b < 0:
			continue
		var turn := -round_ if f == "finger0" else round_
		var was_ := [skeleton.get_bone_pose_rotation(a), skeleton.get_bone_pose_rotation(b)]
		var thick: float = shaft[1] + (0.006 if f == "finger0" else FLESH)
		for joint in [a, b]:
			var here := world * skeleton.get_bone_global_pose(joint)
			var end: Vector3 = world * skeleton.get_bone_global_pose(b).origin
			if joint == b:                                       # the last joint goes on as long as the one before it, the way the bone points
				end = here * (skeleton.get_bone_pose_position(b) * 0.85)
			var goes := end - here.origin
			var to: Vector3 = flat.call(middle - here.origin)
			var aside := clampf(goes.dot(axis), -0.3 * goes.length(), 0.3 * goes.length())      # it goes around, not along
			var long := sqrt(maxf(goes.length_squared() - aside * aside, 0.0)) * (1.0 if joint == a else 1.5 if f == "finger0" else 0.5)      # the last joint of a finger touches with its middle, the thumb hooks over with its tip
			var far := to.length()
			if long < 0.004 or far < 0.004:
				continue
			var open := acos(clampf((far * far + long * long - thick * thick) / (2.0 * far * long), -1.0, 0.8))
			var want := to.normalized().rotated(axis, -turn * open)
			want = (want * sqrt(maxf(goes.length_squared() - aside * aside, 0.0)) + axis * aside).normalized()
			set_global(joint, into * Basis(Quaternion(goes.normalized(), want)) * here.basis.orthonormalized())
		for i in 2:
			var bone: int = [a, b][i]
			skeleton.set_bone_pose_rotation(bone, (was_[i] as Quaternion).slerp(skeleton.get_bone_pose_rotation(bone), much))


## The mouth of the barrel as the body holds it now.
func barrel_mouth() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(barrel_bone) * barrel_tips[1 if barrel_sign > 0 else 0]


## Whether a wall is there. Ground that one walks up is none, nor is a stair that is still some way off: it will be under the feet by then.
func in_the_way(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, later: bool) -> bool:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	if not hit or hit["normal"].y > 0.64:
		return false
	if not later:
		return true
	var in_: Vector3 = hit["position"] + Vector3(to.x - from.x, 0, to.z - from.z).normalized() * 0.06
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(in_ + Vector3.UP * 0.36, in_, 1))
	return top.is_empty() or top["normal"].y < 0.64


## What a staff hangs on is only moved at the end of a picture. Who wants to know where the staff is needs it where the hand is now.
func staff_follows() -> void:
	(staff_.get_parent() as Node3D).global_transform = skeleton.global_transform * skeleton.get_bone_global_pose(barrel_bone)


var squared := {}                                          # the right arm before and after its hand was turned across the staff

## A clip that stands still does not set the arm anew, and what aims by it would bend the back to make up for the turned hand.
func unsquare_hand() -> void:
	for b in squared:
		if skeleton.get_bone_pose_rotation(b).is_equal_approx(squared[b][1]):
			skeleton.set_bone_pose_rotation(b, squared[b][0])
	squared.clear()


## The original lays a staff along the right hand. The hand turns until the shaft lies across it, and the fingers can go around; the staff stays where it is.
func square_hand() -> void:
	staff_follows()
	var was_ := staff_.global_transform
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(arm_bones["r"][2])
	var axis := (staff_.global_basis * staff_axis).normalized()
	var shaft := shaft_at(hand.origin)
	var palm := palm_of("r", hand, shaft[1])
	var gap: Vector3 = shaft[0] - palm.origin
	if (gap - axis * gap.dot(axis)).length() > 0.06:
		return
	var slant := asin(clampf(axis.dot(palm.basis.x), -1.0, 1.0)) * signf(axis.dot(palm.basis.y))
	hand.basis = Basis(palm.basis.z, signf(slant) * clampf(absf(slant) - 0.15, 0.0, 0.65) * (1.0 if palm.basis.determinant() < 0 else -1.0)) * hand.basis.orthonormalized()
	var off_: Vector3 = palm.origin - palm_of("r", hand, shaft[1]).origin      # it turns about its palm
	hand.origin += off_ + gap - axis * gap.dot(axis)
	squared.clear()
	for b in arm_bones["r"]:
		squared[b] = [skeleton.get_bone_pose_rotation(b)]
	reach("r", hand.origin, skeleton.global_transform * skeleton.get_bone_global_pose(arm_bones["r"][1]).origin, 1.0, hand.basis)
	for b in squared:
		squared[b].append(skeleton.get_bone_pose_rotation(b))
	staff_follows()
	staff_.global_transform = was_


## A staff goes upright, beside the body, where it would stick into something.
func carry(delta: float) -> void:
	if staff_ == null or not is_instance_valid(staff_) or doll:
		return
	staff_follows()
	staff_.transform = staff_as
	var axis := (staff_.global_basis * staff_axis).normalized()
	if set_ in ["staff", "jaffa"] and parts.has("bip01 r finger1"):      # out of the wrist and into the palm
		if arm_bones.is_empty():
			arms_of()
		var hand_ := skeleton.global_transform * skeleton.get_bone_global_pose(arm_bones["r"][2])
		var shaft := shaft_at(hand_.origin)
		var off_: Vector3 = palm_of("r", hand_, shaft[1]).origin - shaft[0]
		staff_.global_position += (off_ - axis * off_.dot(axis)).limit_length(0.09)
	var hand := staff_.global_transform.origin
	tight -= delta
	tight_wait -= delta
	if tight_wait <= 0:
		tight_wait = 0.06
		var space := get_world_3d().direct_space_state
		var chest := global_position + Vector3.UP * (0.8 if crouched else 1.2)
		for e in staff_ends:
			var tip: Vector3 = hand + axis * e * 1.08
			var soon: Vector3 = tip + Vector3(velocity.x, 0, velocity.z) * 0.3
			if in_the_way(space, chest, soon, true):
				tight = 0.7
			for from in [chest, hand]:
				if in_the_way(space, from, tip + (tip - chest).normalized() * 0.12, false):
					tight = 0.7
	var shoots := shooting()                                   # then it points at what it shoots at, wall or not
	if shoots:
		tight = 0.0
	squeezed = move_toward(squeezed, 1.0 if tight > 0 else 0.0, delta * (7.0 if tight > 0 else 12.0 if shoots else 2.5))
	if shoots and squeezed <= 0.3:                              # with a wall before it, it is drawn back through the hands
		var to: Vector3 = axis if axis.dot(-global_basis.z) > 0 else -axis
		var long: float = maxf(absf(staff_ends[0]), absf(staff_ends[1]))
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hand, hand + to * (long + 0.1), 1))
		drawn = lerpf(drawn, clampf(long + 0.1 - hand.distance_to(wall["position"]), 0.0, 0.7) if wall else 0.0, 1.0 - exp(-delta * 14.0))
		staff_.global_position -= to * drawn
	if squeezed <= 0:
		return
	var part := smoothstep(0.0, 1.0, squeezed)
	var up := Vector3.UP if axis.y * (staff_ends[1] + staff_ends[0]) >= 0 else Vector3.DOWN
	if absf(axis.y) > 0.25:
		up = Vector3.UP * signf(axis.y)
	var way := (up + global_basis.z * 0.08).normalized()
	staff_.global_basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(axis, way), part)) * staff_.global_basis
	var lowest: float = minf(way.y * staff_ends[0], way.y * staff_ends[1])
	var over: float = hand.y + lowest - (global_position.y + 0.12)      # it slides up through the hand rather than into the ground
	staff_.global_position = hand + (Vector3.UP * maxf(-over, 0.0) - global_basis.z * 0.0) * part
	if parts.has("bip01 l hand"):          # the other hand takes it higher up instead of holding on to air
		if arm_bones.is_empty():
			arms_of()
		var low_hand: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(arm_bones["r"][2]).origin
		reach("l", low_hand + Vector3.UP * 0.34 - global_basis.x * 0.03, skeleton.global_transform * skeleton.get_bone_global_pose(arm_bones["l"][0]).origin - global_basis.x * 0.3 - Vector3.UP * 0.4, part, null)


func set_global(bone: int, to: Basis) -> void:
	var over := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, (over.inverse() * to.orthonormalized()).get_rotation_quaternion())


## Hips one way, chest the other; and the chest leans as the eyes look up or down.
func twist(body: Basis) -> void:
	var bow := lean + upright + dip * 1.1 - fly * 0.1
	var seen := skeleton.global_basis.orthonormalized().inverse() * body.orthonormalized()
	for part in [["bip01 spine", 0.4], ["bip01 spine1", 0.6]]:
		var b: int = parts.get(part[0], -1)
		if b < 0 or absf(hip) + absf(bow) < 0.005:
			continue
		var by: Basis = Basis((seen * Vector3.UP).normalized(), -hip * part[1])
		if part[0] == "bip01 spine1":
			by = Basis((seen * Vector3.RIGHT).normalized(), bow) * by
		set_global(b, by * skeleton.get_bone_global_pose(b).basis)


## Nobody leans back on the way somewhere. A chest whose clip was made for other hips does (a staff carried through the walk of the P90: 18 degrees):
## the spine takes what is missing, seen from the hips' own frame, so that braking may still throw somebody back.
func straighten(delta: float) -> void:
	var b: int = parts.get("bip01 spine", -1)
	if b < 0 or not parts.has("bip01 neck") or not parts.has("bip01 pelvis"):
		return
	var frame := holder.global_basis.orthonormalized()
	var world := skeleton.global_transform
	var line := frame.inverse() * (world * skeleton.get_bone_global_pose(parts["bip01 neck"]).origin - world * skeleton.get_bone_global_pose(parts["bip01 pelvis"]).origin)
	var miss := 0.0
	if not standing and not up and air_time <= 0.1 and aim_at == Vector3.INF:
		miss = clampf(deg_to_rad(2.0) - atan2(-line.z, line.y), 0.0, 0.5)
	unbent = lerpf(unbent, miss, 1.0 - exp(-delta * 9.0))
	if unbent > 0.003:
		var across := (world.basis.orthonormalized().inverse() * frame * Vector3.RIGHT).normalized()
		set_global(b, Basis(across, -unbent * 1.1) * skeleton.get_bone_global_pose(b).basis)


## The original's walks and runs push the head far ahead and pull the shoulders and elbows back, which looks hunched. The back, the chest and the neck lean
## no further than a grown man's do at this pace, the shoulders come level with the chest and empty arms swing beside the body. The clip's own bobbing stays.
var tallness := [0.0, 0.0, 0.0, 0.0, 0.0]                  # back, chest, neck, shoulders, arms: how much each is put right

func stand_tall(body: Basis, delta: float) -> void:
	var names := ["bip01 pelvis", "bip01 spine", "bip01 spine1", "bip01 neck", "bip01 head", "bip01 l clavicle", "bip01 r clavicle", "bip01 l upperarm", "bip01 r upperarm", "bip01 l forearm", "bip01 r forearm"]
	if doll or set_ in ["haaken", "kull"] or not parts.has_all(names):
		return
	var world := skeleton.global_transform
	var into := body.orthonormalized().inverse()
	var at_ := func(b: String) -> Vector3: return into * (world * skeleton.get_bone_global_pose(parts["bip01 " + b]).origin)
	var tip := func(v: Vector3) -> float: return atan2(-v.z, v.y)
	var fast := smoothstep(2.6, 5.0, Vector2(velocity.x, velocity.z).length())
	var neck: Vector3 = at_.call("neck")
	var want := [0.0, 0.0, 0.0, 0.0, 0.0]
	if not crouched and not up and aim_at == Vector3.INF and rising <= 0:
		var chest: float = tip.call(neck - at_.call("spine1"))
		var back := maxf(tip.call(neck - at_.call("pelvis")) - deg_to_rad(lerpf(4.0, 11.0, fast)), 0.0)
		var ribs := maxf(chest - back - deg_to_rad(lerpf(7.0, 17.0, fast)), 0.0)
		var nape := maxf(tip.call(at_.call("head") - neck) - back - ribs - deg_to_rad(lerpf(17.0, 27.0, fast)), 0.0)
		var ahead: float = -((at_.call("l upperarm") + at_.call("r upperarm")) / 2.0 - neck).rotated(Vector3.RIGHT, chest).z
		var long: float = maxf((at_.call("l upperarm") as Vector3).distance_to(at_.call("l clavicle")), 0.05)
		var arms_ := 0.0
		if set_ == "bare" and not standing:
			var l: Vector3 = at_.call("l forearm") - at_.call("l upperarm")
			var r: Vector3 = at_.call("r forearm") - at_.call("r upperarm")
			arms_ = clampf(deg_to_rad(lerpf(-7.0, -24.0, fast)) - (atan2(-l.z, -l.y) + atan2(-r.z, -r.y)) / 2.0 - back - ribs, 0.0, 0.7)
		want = [minf(back, 0.35), minf(ribs, 0.45), minf(nape, 0.7), asin(clampf((0.025 - ahead) / long, 0.0, 0.42)), arms_]
	for i in 5:
		tallness[i] = lerpf(tallness[i], want[i], 1.0 - exp(-delta * 7.0))
	if tallness.max() < 0.003:
		return
	var seen := world.basis.orthonormalized().inverse() * body.orthonormalized()
	var across := (seen * Vector3.RIGHT).normalized()
	var head: int = parts["bip01 head"]
	var eyes := skeleton.get_bone_global_pose(head).basis      # he goes on looking where he looked
	for i in 2:
		var b: int = parts[["bip01 spine", "bip01 spine1"][i]]
		set_global(b, Basis(across, tallness[i]) * skeleton.get_bone_global_pose(b).basis)
	var nape_: int = parts["bip01 neck"]
	var collars := ["l", "r"].map(func(x): return skeleton.get_bone_global_pose(parts["bip01 %s clavicle" % x]).basis)
	set_global(nape_, Basis(across, tallness[2]) * skeleton.get_bone_global_pose(nape_).basis)
	for i in 2:                                               # the arms hang on the neck in this skeleton: a straighter neck must not lift the weapon
		set_global(parts["bip01 %s clavicle" % ["l", "r"][i]], collars[i])
	set_global(head, eyes)
	var up_ := (skeleton.get_bone_global_pose(parts["bip01 neck"]).origin - skeleton.get_bone_global_pose(parts["bip01 spine1"]).origin).normalized()
	for side in ["l", "r"]:
		var b: int = parts["bip01 %s clavicle" % side]
		var arm: int = parts["bip01 %s upperarm" % side]
		var hangs := skeleton.get_bone_global_pose(arm).basis
		set_global(b, Basis(up_, tallness[3] * (-1.0 if side == "l" else 1.0)) * skeleton.get_bone_global_pose(b).basis)
		set_global(arm, Basis(across, tallness[4]) * hangs)


## A body leans into its start, back when it brakes, and to the inside of a bend.
func lean_in(body: Basis, delta: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	was = was.lerp(flat, 1.0 - exp(-delta * 7.0))
	var push := body.inverse() * (flat - was) * 7.0              # m/s2, evened out
	var want := Vector2(clampf(-push.x * 0.018, -0.1, 0.1), clampf(push.z * 0.016, -0.11, 0.11)) if is_on_floor() else Vector2.ZERO
	tilt = tilt.lerp(want, 1.0 - exp(-delta * 6.0))


## The legs. A foot that bears weight stays where it came down, turning on its ball; one that swings goes from there to where the clip and the
## pace want it next. Who stands takes a real step, one foot at a time, when the feet are no longer under the body or point elsewhere.
func plant(body: Transform3D, delta: float) -> void:
	flat_ = lerpf(flat_, 1.0 if is_on_floor() and get_floor_normal().y > 0.985 else 0.0, 1.0 - exp(-delta * 3.0))
	steps_ = lerpf(steps_, clampf(absf(climb) * 4.0, 0.0, 1.0) * smoothstep(0.35, 0.6, flat_), 1.0 - exp(-delta * 6.0))
	var there := skeleton.global_transform
	var back := there.affine_inverse()
	var base := body.origin
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() > 0.2:
		course = flat.normalized()
	var firm := is_on_floor()
	var heading := body.basis.get_euler().y
	var level := Transform3D(body.basis * Basis(Vector3.UP, 0.0 if standing else hip), base)
	var unlean := level * holder.global_transform.affine_inverse()
	var faces := heading + (0.0 if standing else hip)
	var gait: Dictionary = gaits.get(legs.current_animation, {})
	settle = lerpf(settle, sole - (gait["low"] - stood) if not standing and gait else 0.0, 1.0 - exp(-delta * 12.0))
	var drop: float = smoothstep(-0.5, -3.5, velocity.y) if air_time > 0.0 else 1.0      # coming down, the feet go and meet the ground
	var legs_ := []
	for i in 2:
		var side: String = ["l", "r"][i]
		var leg := {"thigh": parts.get("bip01 %s thigh" % side, -1), "calf": parts.get("bip01 %s calf" % side, -1), "foot": parts.get("bip01 %s foot" % side, -1), "toe": parts.get("bip01 %s toe0" % side, -1)}
		if leg.values().has(-1):
			return
		leg["i"] = i
		leg["delta"] = delta
		leg["h"] = skeleton.get_bone_global_pose(leg["thigh"])
		leg["k"] = skeleton.get_bone_global_pose(leg["calf"])
		leg["a"] = skeleton.get_bone_global_pose(leg["foot"])
		var ball: Vector3 = unlean * there * skeleton.get_bone_global_pose(leg["toe"]).origin
		leg["ankle"] = unlean * there * leg["a"].origin - ball
		leg["turn"] = (unlean.basis * there.basis * leg["a"].basis).orthonormalized()
		ball.y += settle
		if not standing and absf(askew) > 0.02:                 # the steps go where the body goes, whatever the hips do
			var from_middle := ball - base
			from_middle = from_middle.rotated(Vector3.UP, clampf(askew, -0.9, 0.9))
			ball = base + from_middle
		if not standing:
			ball += course * (ball - base).dot(course) * (stretch - 1.0)
		leg["ball"] = ball
		if placed[i].distance_to(ball) > 1.2:
			placed[i] = ball
			ways[i] = faces
			held[i] = false
			drift[i] = Vector3.ZERO
			twisted[i] = 0.0
			step_[i] = -1.0
			state[i] = -1
			wanted[i] = Vector3.INF
			spot[i] = Vector3.INF
		legs_.append(leg)
	var other := clip_was != legs.current_animation           # another clip has its feet elsewhere
	clip_was = legs.current_animation
	var off := [0.0, 0.0]
	if delta > 0.0:
		whirl = lerpf(whirl, absf(angle_difference(faced, faces)) / delta, 1.0 - exp(-delta * 15.0))
	faced = faces
	if standing:
		for i in 2:                                              # a foot turns on its ball before the leg is wrung
			ways[i] = faces - clampf(angle_difference(ways[i], faces), -WRUNG, WRUNG)
			step_way[i] = faces - clampf(angle_difference(step_way[i], faces), -WRUNG, WRUNG)
		for i in 2:
			var d: Vector3 = placed[i] - legs_[i]["ball"]
			off[i] = Vector2(d.x, d.z).length() + absf(angle_difference(faces, ways[i])) * 0.28
	var need := 0.0
	var spare := INF                                            # what the straighter of the legs that stand still has to give
	var reach_over := [0.0, 0.0]                                    # how far a swinging foot asked past its reach: the hips give way for it
	for i in 2:
		var leg: Dictionary = legs_[i]
		var ball: Vector3 = leg["ball"]
		var raised := ball.y - base.y
		var at := ball
		if stepup > 0 and i == stepup_foot:                      # the step machine owns this foot for the length of the climb
			step_[i] = -1.0
			held[i] = stepup == 2                                # swinging up (1) is no stand; up on the ledge (2) is
			if stepup == 2:
				spot[i] = stepup_to
		if standing:
			placed_free[i] = false                                  # the first step from here begins where the foot is
		if standing and firm:
			if just_down > 0 and step_[i] < 0:                      # it stands where it came down
				held[i] = true
			if not held[i] and step_[i] < 0:
				step_[i] = 0.0
				step_from[i] = placed[i]
				step_way[i] = ways[i]
			held[i] = step_[i] < 0
			if stepup == 0 and held[i] and step_[1 - i] < 0 and off[i] >= off[1 - i] and off[i] > (0.16 if still < 0.7 and not crouched else 0.075):
				step_[i] = 0.0
				step_from[i] = placed[i]
				step_way[i] = ways[i]
				held[i] = false
			if held[i]:
				if spot[i] == Vector3.INF:
					spot[i] = placed[i] + foot_v[i] * 0.02
				at = Vector3(spot[i].x, ball.y, spot[i].z)
			else:
				step_[i] = minf(step_[i] + delta / minf(0.2 if crouched else 0.24 if off[i] > 0.35 else 0.32, clampf(0.9 / maxf(whirl, 0.1), 0.12, 1.0)), 1.0)
				var s := smoothstep(0.0, 1.0, step_[i])
				var wide := Vector2(step_from[i].x - ball.x, step_from[i].z - ball.z).length()
				at = step_from[i].lerp(ball + flat * (1.0 - step_[i]) * 0.1, s)
				at.y = lerpf(step_from[i].y - ground[i], ball.y, s) + sin(step_[i] * PI) * clampf(0.025 + wide * 0.14, 0.025, 0.09)
				ways[i] = lerp_angle(step_way[i], faces, s)
				if step_[i] >= 1.0:
					step_[i] = -1.0
					held[i] = true
			drift[i] = Vector3(at.x - ball.x, 0, at.z - ball.z)
			twisted[i] = angle_difference(faces, ways[i])
		else:
			step_[i] = -1.0
			var from_: Vector3 = placed[i] if spot[i] == Vector3.INF else spot[i]
			var now := Vector3(from_.x - ball.x, 0, from_.z - ball.z)
			var down := bears(i)
			if not down:
				spent[i] = false
			elif held[i] and raised > sole + 0.055:              # up is up, whatever the round of the clip says
				spent[i] = true
			if firm and down and not spent[i] and (held[i] or drift[i].length() < 0.4):
				var stretched := false
				if held[i] or placed_free[i]:
					if spot[i] == Vector3.INF:                   # it stops here, and needs a little way for what speed it has left
						spot[i] = placed[i] + foot_v[i] / (40.0 + 14.0 * flat.length())
						now = Vector3(spot[i].x - ball.x, 0, spot[i].z - ball.z)
						landed[i] = now.dot(course)
					drift[i] = now
					twisted[i] = clampf(angle_difference(faces, ways[i]), -0.7, 0.7)
					var leg_reach: float = (leg["k"].origin.distance_to(leg["h"].origin) + leg["a"].origin.distance_to(leg["k"].origin)) * 0.94
					stretched = not crouched and (there * leg["h"].origin).distance_to(ball + drift[i] + leg["ankle"] + Vector3.UP * ground[i]) > leg_reach + 0.02      # the body has outrun the foot: take the step now
				else:
					landed[i] = drift[i].dot(course)
				held[i] = drift[i].length() < 0.42 and not stretched
				if not held[i]:
					spent[i] = true
					start[i] = drift[i]
					start_way[i] = twisted[i]
					loose[i] = 0.0
					span[i] = 0.3
					astray[i] = lerpf(astray[i], drift[i].dot(course) - landed[i], 0.6)
			elif spent[i] and not held[i]:
				loose[i] += delta
				drift[i] = start[i].lerp(course * clampf(-astray[i] * 0.5, -0.2, 0.2), smoothstep(0.0, 1.0, loose[i] / span[i]))
				twisted[i] = clampf(start_way[i], -0.7, 0.7) * (1.0 - smoothstep(0.0, 1.0, loose[i] / span[i]))
			else:
				if held[i] or placed_free[i] == false:
					start[i] = now
					if held[i]:
						astray[i] = lerpf(astray[i], now.dot(course) - landed[i], 0.6)
					start_way[i] = twisted[i]
					loose[i] = 0.0
					span[i] = clampf(gait.get("time", 0.6) / maxf(absf(legs.speed_scale), 0.3) * 0.36, 0.16, 0.42)      # for the whole of this step: another clip does not hurry it
				held[i] = false
				loose[i] += delta
				var s := smoothstep(0.0, 1.0, loose[i] / span[i])
				drift[i] = start[i].lerp(course * clampf(-astray[i] * 0.5, -0.2, 0.2), s)   # so that the step is even about the body
				twisted[i] = clampf(start_way[i], -0.7, 0.7) * (1.0 - s)
			placed_free[i] = not held[i]
			at = ball + drift[i]
			if not held[i] and firm and fly <= 0 and gait:
				var next := comes_down(i, gait)
				var within := clampf(gait["time"] / maxf(absf(legs.speed_scale), 0.3) * 0.22, 0.1, 0.2)
				if next[0] < within:                             # the last part of a step ends at rest where the foot will be when it bears
					var way: Vector3 = level.basis * next[1]
					if absf(askew) > 0.02:
						way = way.rotated(Vector3.UP, clampf(askew, -0.9, 0.9))
					way += course * way.dot(course) * (stretch - 1.0) + flat * next[0]
					way.y = 0.0
					at += way * smoothstep(0.0, 1.0, 1.0 - next[0] / within)
			ways[i] = faces + twisted[i]
		if fly > 0:
			at = at.lerp(base + air_foot(i, ball - base), smoothstep(0.0, 1.0, fly) * drop)
			drift[i] = Vector3(at.x - ball.x, 0, at.z - ball.z).limit_length(0.38)
		var high := 0.0
		var normal := Vector3.UP
		if firm:                                                 # what is too high for a step stops a foot: it stays before a box, not on it or in it
			var under_hip := base + body.basis.x * (-0.1 if i == 0 else 0.1)
			var out := Vector3(at.x - under_hip.x, 0, at.z - under_hip.z)
			var long := out.length()
			if long > 0.03 and not (stepup > 0 and i == stepup_foot):      # not the foot that is stepping up onto that box
				out /= long
				var free := long
				for tall in [0.38, 0.55]:
					var from: Vector3 = under_hip + Vector3.UP * tall
					var side := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + out * (long + 0.12), 1))
					if side and side["normal"].y < 0.5:
						free = minf(free, maxf(side["position"].distance_to(from) - 0.12, 0.0))
				var stands := global_position.y                      # nor does it go up on what is lower, before the body itself does
				var highs := []                                      # the ground on the way there: a stone rises little by little, a box all at once
				for t in 7:
					var over: Vector3 = under_hip + out * (free + 0.07) * t / 6.0
					var top := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x, stands + 0.6, over.z), Vector3(over.x, stands - 0.3, over.z), 1))
					highs.append(top["position"].y - stands if top else 0.0)
				for t in 6:
					if highs[t + 1] > 0.24 and highs[t + 1] - highs[t] > 0.17:
						free = minf(free, maxf((free + 0.07) * t / 6.0 - 0.07, 0.0))
						break
				room_[i] = lerpf(room_[i], free / long, 1.0 - exp(-delta * (30.0 if free / long < room_[i] else 10.0)))
				free = long * room_[i]
				if room_[i] < 0.995:
					at = Vector3(under_hip.x, at.y, under_hip.z) + out * free
					if held[i]:
						spot[i] = at
					if not standing:
						drift[i] = Vector3(at.x - ball.x, 0, at.z - ball.z).limit_length(0.5)
		if firm:
			# a swinging foot knows where it is going: it is lifted before the step, not by it
			var found := -INF
			for far in [0.0] if held[i] or standing else [0.0, 0.11, 0.22]:
				var ahead: Vector3 = flat * far
				var ask := PhysicsRayQueryParameters3D.create(Vector3(at.x, base.y + 0.55, at.z) + ahead, Vector3(at.x, base.y - 0.5, at.z) + ahead, 1)
				var hit := get_world_3d().direct_space_state.intersect_ray(ask)
				if far > 0 and hit and (hit["normal"].y < 0.99 or hit["position"].y < found + 0.05):
					continue                                      # a slope needs no warning, only an edge does
				if hit and hit["normal"].y > 0.5 and hit["position"].y > found and hit["position"].y - base.y < 0.5:
					found = hit["position"].y
					normal = hit["normal"]
			if found > -INF:
				high = found - base.y
			elif under[i] != INF and flat_ < 0.6:                 # a gap between stones: the foot stays as high as it was
				high = clampf(under[i] - base.y, -0.3, 0.42)
		tread[i] = tread[i].lerp(normal, 1.0 - exp(-delta * (16.0 if held[i] else 9.0))).normalized()
		normal = tread[i]
		var world := base.y + high
		under[i] = lerpf(under[i], world, 1.0 - exp(-delta * (25.0 if held[i] else 12.0))) if absf(under[i] - world) < 0.6 else world
		ground[i] = under[i] - base.y
		if stepup > 0 and i == stepup_foot:                      # its ground is the ledge's own top until the climb is over
			under[i] = stepup_to.y
			ground[i] = stepup_to.y - base.y
		if not held[i] and not standing:                          # onto a higher place the foot is not lifted once more on top of it
			at.y = lerpf(at.y, base.y + sole + 0.03, clampf((ground[i] - 0.06) * 4.0, 0.0, 0.7)) if at.y > base.y + sole + 0.03 else at.y
		at.y = maxf(at.y, base.y + sole * 0.9) + ground[i]
		# set down or taken up: the foot keeps the speed it had and loses it within a tenth of a second
		var now_state := 0 if held[i] else 2 if standing else 1
		if not held[i]:
			spot[i] = Vector3.INF
		if state[i] >= 0 and (now_state != state[i] or other and now_state == 1) and delta > 0 and wanted[i] != Vector3.INF:
			var goes: Vector3 = Vector3.ZERO if held[i] else (at - wanted[i]) / delta if now_state == 1 and state[i] != 0 else Vector3.ZERO
			ease_[i] = (placed[i] + foot_v[i] * delta - at).limit_length(0.25)
			ease_v[i] = (foot_v[i] - goes).limit_length(12.0)
		state[i] = now_state
		wanted[i] = at
		var stiff := 40.0 + 14.0 * flat.length() if held[i] else 24.0    # a fast foot is down for a short time only
		var pull: Vector3 = ease_v[i] + ease_[i] * stiff
		var fade := exp(-stiff * delta)
		ease_[i] = (ease_[i] + pull * delta) * fade
		ease_v[i] = (ease_v[i] - pull * stiff * delta) * fade
		at += ease_[i]
		if stepup == 1 and i == stepup_foot:                     # the lead foot goes up onto the ledge, ahead of the body
			held[i] = false
			spent[i] = false
			step_[i] = -1.0
			spot[i] = Vector3.INF
			var to_ := Vector3(stepup_to.x, stepup_to.y + sole, stepup_to.z)      # the ball of the foot stands a sole's height over the ledge
			var prog := clampf(stepup_t / 0.16, 0.0, 1.0)
			var over_s := smoothstep(0.0, 1.0, prog)
			# up first, across after: the foot has to clear the edge of the ledge, not walk through it
			var flat_s := Vector2(stepup_foot_from.x, stepup_foot_from.z).lerp(Vector2(to_.x, to_.z), over_s * over_s)
			at = Vector3(flat_s.x, lerpf(stepup_foot_from.y, to_.y, smoothstep(0.0, 1.0, minf(prog * 1.6, 1.0))) + sin(prog * PI) * 0.05, flat_s.y)
			if OS.has_environment("SG1_MOVE_LOG"):
				print("piece swing prog %.2f at %.3f to %.3f from %.3f" % [prog, at.y - global_position.y, to_.y - global_position.y, stepup_foot_from.y - global_position.y])
			if OS.has_environment("SG1_MOVE_LOG"):
				print("piece swing prog %.2f at %.3f %.3f %.3f" % [prog, at.x - global_position.x, at.y - global_position.y, at.z - global_position.z])
			if prog >= 1.0:
				if OS.has_environment("SG1_MOVE_LOG"):
					print("piece foot down: toe %.3f at %.3f to %.3f" % [(skeleton.global_transform * skeleton.get_bone_global_pose(leg["toe"])).origin.y - global_position.y, at.y - global_position.y, to_.y - global_position.y])
				stepup = 2
				stepup_t = 0.0
				spot[i] = to_
				held[i] = true
				at = to_
				ease_[i] = Vector3.ZERO                           # the foot comes to rest on the ledge; no remainder of the swing drags it down
				ease_v[i] = Vector3.ZERO
				state[i] = 0
				if OS.has_environment("SG1_MOVE_LOG"):
					print("piece step-up foot down at %.2f m" % (stepup_to.y - stepup_from.y))
		if stepup == 2 and i == stepup_foot:                      # up on the ledge: held there, a sole above it, whatever the posed clip says
			at = Vector3(stepup_to.x, stepup_to.y + sole, stepup_to.z)
		if firm:                                                 # never into the ground
			var here := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, base.y + 0.55, at.z), Vector3(at.x, base.y - 0.5, at.z), 1))
			if here and here["normal"].y > 0.6 and here["position"].y - base.y < 0.42:
				at.y = maxf(at.y, here["position"].y + sole * 0.9)
		var stood_at: Vector3 = placed[i]
		var went: Vector3 = foot_v[i]
		if delta > 0:
			foot_v[i] = went.lerp((at - stood_at) / delta, 0.6).limit_length(14.0)
		placed[i] = at
		var turn := Basis(Vector3.UP, twisted[i])
		if normal.y < 0.999:
			turn = Basis.IDENTITY.slerp(Basis(Quaternion(Vector3.UP, normal)), clampf(1.0 - (raised - sole) * 6.0, 0.0, 1.0)) * turn
		if fly > 0:
			turn = turn.orthonormalized().slerp(air_turn(leg, at, turn, unlean * there), smoothstep(0.0, 1.0, fly) * drop)
		var rest: Vector3 = turn * leg["ankle"]
		if not held[i]:                                          # a swinging foot goes as far as the leg reaches, not further
			var hip_w: Vector3 = there * leg["h"].origin
			var reach_hi: float = (leg["k"].origin.distance_to(leg["h"].origin) + leg["a"].origin.distance_to(leg["k"].origin)) * (soft_ - 0.003)      # the same soft reach bend() works to
			var want_v: Vector3 = at + rest - hip_w
			var much_ := 1.0 - smoothstep(0.05, 0.2, absf(climb))      # on a slope the ground comes to meet it, and a foot held back would land short
			if want_v.length() > reach_hi and much_ > 0.0:
				at -= want_v.normalized() * (want_v.length() - reach_hi) * much_
				placed[i] = at
				if delta > 0:      # and its speed is the one it really had, or it lands with a jump
					foot_v[i] = went.lerp((at - stood_at) / delta, 0.6).limit_length(14.0)
				reach_over[i] = (want_v.length() - reach_hi) * much_
		# a leg that is far behind takes its heel up, and only the ball of the foot stays
		var full_: float = leg["k"].origin.distance_to(leg["h"].origin) + leg["a"].origin.distance_to(leg["k"].origin)
		var over: float = (there * leg["h"].origin).distance_to(at + rest) - full_ * soft_
		heel[i] = lerpf(heel[i], clampf(over * 10.0, 0.0, 0.8) if not standing and firm else 0.0, 1.0 - exp(-delta * 28.0))
		var behind_ := Vector3(rest.x, 0, rest.z)
		if heel[i] > 0.002:
			var rear := turn * holder.global_basis * Vector3.BACK      # a foot that hangs straight down has no "behind" of its own, and turned over there
			rear = Vector3(rear.x, 0, rear.z).normalized()
			rear = rear.lerp(behind_.normalized(), smoothstep(0.03, 0.09, behind_.dot(rear))).normalized()
			var up_ := Basis(rear.cross(Vector3.UP).normalized(), heel[i])
			turn = up_ * turn
			rest = up_ * rest
		var goal: Vector3 = back * (at + rest)
		if OS.has_environment("SG1_MOVE_LOG") and stepup > 0 and i == stepup_foot:
			print("piece pre-bend at %.3f rest.y %.3f goal.y %.3f heel %.3f normal.y %.2f" % [at.y - global_position.y, rest.y, (skeleton.global_transform * goal).y - global_position.y, heel[i], normal.y])
		var short := bend(leg, goal, (back.basis * turn * leg["turn"]).orthonormalized(), 0.07 + (maxf(Vector2(drift[i].x, drift[i].z).length() - 0.1, 0.0) * 2.5 if standing and crouched else 0.0))      # both legs, always
		if held[i]:
			spare = minf(spare, full_ * (soft_ - 0.002) - goal.distance_to(leg["h"].origin))
		if stepup == 0 or i == stepup_foot:
			need = maxf(need, short if held[i] else reach_over[i] * 0.8)
	if standing:
		hip = lerp_angle(hip, clampf((angle_difference(heading, ways[0]) + angle_difference(heading, ways[1])) * 0.4, -1.0, 1.0), 1.0 - exp(-delta * 10.0))
	sunk = lerpf(sunk, clampf(minf(ground[0], ground[1]) * (1.0 - clampf(climb, 0.0, 0.6)), -0.4, 0.0) if firm else 0.0, 1.0 - exp(-delta * 9.0))
	var at_ease: bool = firm and not crouched and stepup == 0 and rising <= 0 and String(legs.current_animation).to_lower().contains("passive")
	soft_ = lerpf(soft_, EASY if at_ease else SOFT, 1.0 - exp(-delta * 6.0))
	if not at_ease or spare < INF:                              # with no foot down it stays as it was
		tall = lerpf(tall, clampf(tall + spare, 0.0, 0.08) * (1.0 - steps_) if at_ease else 0.0, 1.0 - exp(-delta * 11.0))
	var lowest: float = (-0.26 if running == "run" else -0.16) + 0.12 * clampf(climb * 1.6, 0.0, 1.0)
	low = lerpf(low, clampf(low - need, lowest, 0.0) if need > 0 else 0.0, 1.0 - exp(-delta * (14.0 if need > 0 else 3.0)))


## A joint that jumps in one picture goes on as it moved, and what it jumped is given to it within a tenth of a second.
## (Other games call this inertialization: no blending of poses, only the difference fades.)
func soothe(names: Array, delta: float) -> void:
	if delta <= 0.0:
		return
	var most := 4.0 + 400.0 * delta                          # a leg in a fast run changes its speed less than this
	var w := 24.0
	for n in names:
		var b: int = parts.get(n, -1)
		if b < 0:
			continue
		var asked := skeleton.get_bone_pose_rotation(b)
		if not soothed.has(b) or delta > 0.1:
			if OS.has_environment("SG1_MOVE_LOG") and stepup == 1 and stepup_t < 0.04 and n.contains("l thigh"):
				print("piece soothe seed %s, delta %.3f, size %d" % [n, delta, soothed.size()])
			soothed[b] = [asked, asked, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
			continue
		var s: Array = soothed[b]
		var speed: Vector3 = turn_of(asked * (s[1] as Quaternion).inverse()) / delta
		var off: Vector3 = s[3]
		var off_v: Vector3 = s[4]
		var more: Vector3 = speed - s[2]
		if more.length() > most:
			var goes_on: Quaternion = by_turn((s[2] + off_v) * delta) * (s[0] as Quaternion)
			off = turn_of(goes_on * asked.inverse()).limit_length(2.8 if n.contains("arm") else 1.3)      # an arm that comes down from a jump onto a long weapon turns by 120 degrees: what the limit cut off was seen at once
			off_v = Vector3.ZERO
			speed = s[2] + more.limit_length(most)
		else:
			var pull := (off_v + off * w) * delta
			var fade_ := exp(-w * delta)
			off = (off + pull) * fade_
			off_v = (off_v - pull * w) * fade_
		var shown_ := (by_turn(off) * asked).normalized()
		if OS.has_environment("SG1_MOVE_LOG") and stepup == 1 and stepup_t < 0.04 and n.contains("l thigh"):
			print("piece soothe %s off %.2f speed %.1f more %.1f most %.1f delta %.4f" % [n, off.length(), speed.length(), more.length(), most, delta])
		skeleton.set_bone_pose_rotation(b, shown_)
		soothed[b] = [shown_, asked, speed, off, off_v]


## A shin that goes on as it moved can go past a straight leg. A knee does not open further than that.
func keep_hinges() -> void:
	if rights.is_empty():
		var across: Vector3 = (skeleton.get_bone_global_rest(parts["bip01 r thigh"]).origin - skeleton.get_bone_global_rest(parts["bip01 l thigh"]).origin).normalized()
		for side in ["l", "r"]:
			rights.append(skeleton.get_bone_global_rest(parts["bip01 %s thigh" % side]).basis.inverse() * across)
	for i in 2:
		if stepup > 0 and i == stepup_foot:                      # the stepping leg's knee is placed by the arc itself; the clip's rolled thigh would have the hinge check turn its shin
			continue
		var side: String = ["l", "r"][i]
		var thigh: int = parts["bip01 %s thigh" % side]
		var calf: int = parts["bip01 %s calf" % side]
		var foot: int = parts["bip01 %s foot" % side]
		var h := skeleton.get_bone_global_pose(thigh)
		var k := skeleton.get_bone_global_pose(calf)
		var a := skeleton.get_bone_global_pose(foot)
		var way := (k.origin - h.origin).normalized()
		var shin := (a.origin - k.origin).normalized()
		var fore: Vector3 = (h.basis * rights[i]).cross(way).normalized()
		var over := shin.dot(fore) + 0.03
		if over > 0.0:
			if OS.has_environment("SG1_MOVE_LOG") and (stepup > 0 or OS.has_environment("SG1_HINGE_ALL")):
				print("piece hinge kick %s over %.3f stepup %d t %.3f x %.2f way %s shin %s fore %s lat %s" % [side, over, stepup, stepup_t, global_position.x, way, shin, fore, h.basis * rights[i]])
			var to := (shin - fore * over).normalized()
			set_global(calf, Basis(Quaternion(shin, to)) * k.basis)
			set_global(foot, a.basis)


func turn_of(q: Quaternion) -> Vector3:
	if q.w < 0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var l := v.length()
	return v * 2.0 if l < 0.00001 else v / l * 2.0 * atan2(l, q.w)


func by_turn(v: Vector3) -> Quaternion:
	var l := v.length()
	return Quaternion.IDENTITY if l < 0.00001 else Quaternion(v / l, l)


## Hip and knee, so that the ankle comes to a place. Says how much too short the leg was.
func bend(leg: Dictionary, goal: Vector3, foot: Basis, forward := 0.07) -> float:
	var h: Transform3D = leg["h"]
	var k: Transform3D = leg["k"]
	var a: Transform3D = leg["a"]
	var up := (k.origin - h.origin).length()
	var down := (a.origin - k.origin).length()
	var full := (up + down) * 0.997
	var way := goal - h.origin
	var far := way.length()
	way /= maxf(far, 0.001)
	var uneven := steps_
	var soft := (up + down) * lerpf(soft_, 0.911, uneven)                                    # the last bit of a leg stretches ever slower, so that a knee does not snap
	var long := far if far < soft else soft + (full - soft) * (1.0 - exp(-(far - soft) / (full - soft)))
	long = maxf(long, absf(up - down) + 0.05)
	if leg.has("i") and uneven > 0.02:                       # on stairs the knee has some weight: how far it opens follows what is asked, without a jolt
		var i: int = leg["i"]
		var step: float = leg["delta"]
		if reach_[i] < 0.0 or absf(reach_[i] - long) > 0.3:
			reach_[i] = long
			reach_v[i] = 0.0
		var w := lerpf(160.0, KNEE, uneven)
		var gone: float = reach_[i] - long
		var pull: float = (reach_v[i] + w * gone) * step
		reach_v[i] = (reach_v[i] - w * pull) * exp(-w * step)
		reach_[i] = long + (gone + pull) * exp(-w * step)
		long = clampf(reach_[i], absf(up - down) + 0.05, full)
	elif leg.has("i"):
		reach_[leg["i"]] = -1.0
	var least_fold := sqrt(maxf(up * up + down * down - 2.0 * up * down * cos(deg_to_rad(18.0)), 0.0))
	long = maxf(long, least_fold)                           # a hinge does not fold flat
	# A knee goes where the clip bends it: the knee of the incoming pose, taken out of the line from hip to ankle. Only a leg the clip
	# holds straight has no such word, and then the foot's own forward says which way it folds. No blending of the two: a blend of
	# opposite poles is what turned a knee over on a drawn-up leg.
	var out := k.origin - h.origin
	out -= way * out.dot(way)
	var src := "clip"
	var idx: int = leg.get("i", 0)
	var fold: Vector3 = (foot * (leg["turn"].inverse() * (holder.global_basis * Vector3.RIGHT))).cross(way).normalized()
	if OS.has_environment("SG1_MOVE_LOG") and stepup > 0 and leg.has("i") and leg["i"] == stepup_foot:
		print("piece pole out %.3f at %s fold %s" % [out.length(), out, fold])
	var tucked: bool = fly > 0.0 and SETS[set_].has("air")   # only a jump clip draws the legs up; the others go on with their run
	if stepup > 0 or tucked and out.length() < 0.05:                    # a knee nearly in line with hip and ankle has no side of its own: it folds in the leg's own plane; so do both knees while a step up is under way
		out = fold
		src = "fold"
	elif not tucked:                                         # on the ground a knee goes with its foot: the clip's word alone turns it at each landing, and the foot slid for a tenth of a second
		var ahead: Vector3 = foot * (leg["turn"].inverse() * (holder.global_basis * Vector3.FORWARD)).normalized()
		out += (ahead - way * ahead.dot(way)).lerp(fold, 0.5) * forward
		out -= way * out.dot(way)
		out += fold * maxf(maxf(out.length(), forward) * 0.75 - out.dot(fold), 0.0)
	out = out.normalized()
	var came := out
	if (tucked or stepup > 0) and poles[idx] != Vector3.ZERO and out.dot(poles[idx]) < 0.3:
		out = (poles[idx] + out * 0.25).normalized()      # a knee turns over some pictures, never between two
		src += "+held"
	if OS.has_environment("SG1_MOVE_LOG") and stepup > 0 and leg.has("i") and leg["i"] != stepup_foot:
		print("piece pole stand %.3f %s came %s out %s way %s" % [came.length(), src, came, out, way])
	poles[idx] = out
	var x := (up * up - down * down + long * long) / (2.0 * long)
	var knee := h.origin + way * x + out * sqrt(maxf(up * up - x * x, 0.0))
	if OS.has_environment("SG1_MOVE_LOG") and stepup == 1 and leg.has("i") and leg["i"] == stepup_foot:
		print("piece thigh turn %.0f deg at t %.3f, lip %.3f" % [rad_to_deg((k.origin - h.origin).normalized().angle_to((knee - h.origin).normalized())), stepup_t, sqrt(maxf(up * up - x * x, 0.0))])
	var end := h.origin + way * long
	set_global(leg["thigh"], Basis(Quaternion((k.origin - h.origin).normalized(), (knee - h.origin).normalized())) * h.basis)
	set_global(leg["calf"], Basis(Quaternion((a.origin - k.origin).normalized(), (end - knee).normalized())) * k.basis)
	set_global(leg["foot"], foot)
	return maxf(far - soft, 0.0)


## Whether a foot stands at this moment of a walk or run.
func bears(i: int) -> bool:
	var g: Dictionary = gaits.get(legs.current_animation, {})
	if g.is_empty():
		return false
	var list: Array = g["bears"][i]
	return list[int(legs.current_animation_position / g["time"] * list.size()) % list.size()]


## When this foot will bear weight again, in seconds, and how far it goes until then as seen from the body.
func comes_down(i: int, g: Dictionary) -> Array:
	var on: Array = g["bears"][i]
	var places: Array = g["places"][i]
	var n := on.size()
	var at := fposmod(legs.current_animation_position / g["time"] * n, n)
	var way := -1 if legs.speed_scale < 0 else 1
	var k := int(at)
	for j in range(1, n):
		var there := posmod(k + way * j, n)
		if on[there]:
			var pictures := (k + j - at) if way > 0 else (at - (k - j + 1))
			var now: Vector3 = places[k].lerp(places[(k + 1) % n], at - k)
			return [pictures * g["time"] / n / maxf(absf(legs.speed_scale), 0.05), places[there if way > 0 else (there + 1) % n] - now]
	return [INF, Vector3.ZERO]


## The head turns to what it looks at, as far as a neck lets it, and nods as the voice does.
func watch(body: Transform3D, delta: float) -> void:
	var head: int = parts.get("bip01 head", -1)
	if head < 0:
		return
	var want := Vector2.ZERO
	if gaze is Object and not is_instance_valid(gaze):
		gaze = null
	if gaze != null:
		var at: Vector3 = gaze.global_position + Vector3.UP * 1.62 if gaze is Node3D else gaze
		var way := body.basis.inverse() * (at - body.origin - Vector3.UP * 1.62)
		var yaw := atan2(-way.x, -way.z)
		if absf(yaw) < 1.9 and way.length() > 0.4:
			want = Vector2(clampf(yaw, -1.05, 1.05), clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.45, 0.45))
	looking = looking.lerp(want, 1.0 - exp(-delta * 4.5))
	var nod := face.nod if face else Vector3.ZERO
	var seen := skeleton.global_basis.orthonormalized().inverse() * body.basis.orthonormalized()
	for part in [["bip01 neck", 0.35], ["bip01 head", 0.65]]:
		var b: int = parts.get(part[0], -1)
		if b < 0:
			continue
		var side := (seen * Basis(Vector3.UP, looking.x) * Vector3.RIGHT).normalized()
		var by := Basis(side, (looking.y - deg_to_rad(nod.x)) * part[1]) * Basis((seen * Vector3.UP).normalized(), (looking.x + deg_to_rad(nod.z)) * part[1])
		by = Basis((seen * Vector3.BACK).normalized(), deg_to_rad(nod.y) * part[1]) * by
		set_global(b, by * skeleton.get_bone_global_pose(b).basis)


func speak(line: String, sound: AudioStreamWAV) -> void:
	if face:
		face.speak(main.content, line, sound)


# ---- going somewhere

const SOFT := 0.985                                        # as far as a leg stretches freely: the knee is then bent 20 degrees. At 0.945 it was 38, and everybody half sat
const EASY := 0.992                                        # and of somebody at ease, whose legs are nearly straight
const LEDGE := 0.27                                        # from here on a step is one of its own, foot first; stairs are lower, and nobody stops on each of them
const STEP := 0.5                                          # the original's maps need no more than a third of a metre of O'Neill


## Moves, and climbs what is no higher than a step.
func walk(delta: float) -> void:
	var before := velocity
	var flat := Vector3(before.x, 0, before.z)
	var ground := is_on_floor()
	move_and_slide()
	if stepup > 0:                                             # a step is being taken: wait for the feet
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var hangs: bool = not ground and air_time > 0.1 and velocity.y < 2.5 and self == main.player      # what the feet nearly clear in a jump is climbed too
	if not (ground or hangs) or flat.length() < 0.3 or not is_on_wall() or get_wall_normal().dot(flat) > -0.3 * flat.length():
		return
	var up := Vector3.UP * (STEP if self != main.player or hangs else 0.36)      # onto a chest he jumps
	var ahead := flat.normalized() * maxf(0.12, flat.length() * delta * 1.5)
	if test_move(global_transform, up) or test_move(global_transform.translated(up), ahead):
		return
	var over := global_transform.translated(up + ahead)
	var hit := KinematicCollision3D.new()
	if test_move(over, -up, hit) and hit.get_normal().y > 0.64:
		var top: Vector3 = over.origin + hit.get_travel()
		var fwd := flat.normalized()
		var land: Vector3 = top + Vector3(fwd.x, 0, fwd.z) * 0.34        # where a foot can stand on the ledge, not where the middle of the body hit its edge
		var probe := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(land + Vector3.UP * 0.25, land + Vector3.DOWN * 0.6, 1))
		if probe and probe["normal"].y > 0.64:
			land.y = probe["position"].y
		var before_ := global_position.y
		if hangs or over.origin.y + hit.get_travel().y - before_ < LEDGE:      # a stair, or an edge caught in a jump: the body goes on at its pace and is seen to rise evenly
			global_position = top
			if hangs:
				jolt = clampf(jolt - (global_position.y - before_), -0.55, 0.4)
			velocity = Vector3(before.x, 0, before.z)
			return
		var rise: float = land.y - global_position.y
		if crouched and rise > 0.22:                             # nobody takes a knee-high step crouched
			if test_move(global_transform, Vector3.UP * 0.62):
				return
			crouched = false
		stepup_from = global_position
		stepup_to = land
		stepup_h = rise
		stepup_foot = 1 - behind() if placed[0] != Vector3.INF else 0
		var lead_toe: int = parts.get("bip01 %s toe0" % ["l", "r"][stepup_foot], -1)
		stepup_foot_from = skeleton.global_transform * skeleton.get_bone_global_pose(lead_toe).origin if lead_toe >= 0 else global_position
		if placed[stepup_foot] != Vector3.INF and placed[stepup_foot].y < stepup_foot_from.y:
			stepup_foot_from.y = placed[stepup_foot].y          # the swing starts where the foot was standing, not where the freshest pose had it
		stepup = 1
		stepup_t = 0.0
		stepup_v = flat.limit_length(3.0)
		velocity = Vector3.ZERO
		if OS.has_environment("SG1_MOVE_LOG"):
			print("piece step-up start %.2f m foot %d, from %.3f, at %s to %s, came %.1f m/s" % [rise, stepup_foot, stepup_foot_from.y - global_position.y, global_position.snappedf(0.01), land.snappedf(0.01), flat.length()])


func top_speed() -> float:
	var run: float = get("fast") if get("fast") else 6.0
	return minf(minf(run * 0.45, 2.0) if crouched else maxf(run * 0.33, 1.5) if gait == "walk" else run * (1.25 if gait == "sprint" else 1.0), pace)


func go(to: Vector3) -> void:
	path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, to, true)
	if path.is_empty():
		path = PackedVector3Array([to])


func follow(_delta: float) -> Vector3:
	while not path.is_empty():
		var d := path[0] - global_position
		d.y = 0
		if d.length() > 0.35:
			return d.normalized() * minf(top_speed(), maxf(d.length() * 6.0, 1.2) if path.size() == 1 else INF)
		path.remove_at(0)
	return Vector3.ZERO


func travel(to: Vector3) -> void:
	var mine := script_of
	go(to)
	var long := 0.0
	var from := global_position
	for p in path:
		long += from.distance_to(p)
		from = p
	var patience := long / maxf(top_speed(), 0.5) * 1.8 + 1.5
	while is_inside_tree() and health > 0 and script_of == mine and not path.is_empty():
		if not get_tree().paused:                                # behind the menu nobody walks, and nobody gives up
			patience -= get_physics_process_delta_time()
		if patience <= 0 or main.mission.scene_on and main.mission.skip:
			path = PackedVector3Array()
			if main.mission.scene_on:
				put(to)
			return
		await get_tree().physics_frame


## Stands somebody on the ground under a point.
func put(at: Vector3) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 5.0, 1))
	global_position = (hit["position"] if hit else at) + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	path = PackedVector3Array()


func face_way(heading: float) -> void:
	rotation.y = heading - PI / 2


func free_will() -> void:
	script_of = ""
	look_point = null
	alertness = 3
	gait = "run"
	pace = INF
	crouched = false
	path = PackedVector3Array()


## Speeds up as a body does, brakes harder, and walks round a bend instead of turning on the spot.
func hasten(way: Vector3, delta: float) -> void:
	var now := Vector3(velocity.x, 0, velocity.z)
	var turn := now.signed_angle_to(way, Vector3.UP) if now.length() > 0.8 and way.length() > 0.5 else 0.0
	if absf(turn) > 0.02 and absf(turn) < 2.2:
		now = now.rotated(Vector3.UP, clampf(turn, -6.0 * delta, 6.0 * delta))
		way = now.normalized() * way.length() * (1.0 if absf(turn) < 0.6 else 0.75)
	now = now.move_toward(way, (7.0 if way.length() > now.length() and way.dot(now) >= 0 else 11.0) * delta)
	velocity.x = now.x
	velocity.z = now.z


## Turns to a heading: quick when far from it, soft at the end.
func turn_to(to: float, delta: float) -> void:
	var off := angle_difference(rotation.y, to)
	rotation.y += clampf(off * 7.0, -5.5, 5.5) * delta

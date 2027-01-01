extends Node
## Between the tutorial and mission 2, in the gate room behind the main menu: Thor calls, the team hears what the probe found, and goes through the gate.
## The original ends the tutorial with "an incoming message from Thor" and then starts mission 2, because the mission between them has no map.
## As DEPART it is only the way through the gate, before mission 3 (tests: SG1_MAP=DEPART).
## The talk itself is recorded, but no map plays it; who stands where, the cameras and the walk are new. What is said is in content/captions.json.

const Session := preload("res://session.gd")
const Thor := preload("res://thor.gd")
const Arsenal := preload("res://arsenal.gd")
const Loading := preload("res://loading.gd")
const PLACES := {"thor": [2185, 2135], "oneill": [2172, 2402], "carter": [2062, 2362], "jackson": [2284, 2378], "tealc": [2388, 2308]}
const LINED_UP := {"oneill": [2235, 2560], "carter": [2140, 2500], "jackson": [2250, 2440], "tealc": [2345, 2505], "grey": [2125, 2290], "sg3a": [2245, 2235], "sg3b": [2160, 2165]}
const GATE_AT := 879.0                                     # the plane of the water, on the map's second axis
# Cameras that belong to the room: where, at what, angle, how far they drift while they are shown. The others look somebody in the face.
const VIEWS := {
	"room": [[2560, 2745, -7400], [2205, 2225, -7612], 46.0, [-55, -40, -12]],
	"ramp": [[2005, 1905, -7555], [2222, 2390, -7592], 44.0, [45, 5, 0]],
	"team": [[2620, 2175, -7540], [2165, 2275, -7606], 43.0, [-40, 25, 0]],
	"two": [[2150, 2175, -7528], [2110, 2380, -7532], 38.0, [10, 15, 0]],
	"desk": [[2181, 3300, -7370], [2181, 879, -7300], 50.0, [0, -90, 0]],
	"top": [[2330, 1560, -7420], [2181, 879, -7170], 52.0, [-40, -60, 10]],
	"burst": [[1836, 1974, -7512], [2150, 1000, -7265], 68.0, [-14, 40, 22]],
	"away": [[2395, 2790, -7560], [2185, 1300, -7470], 47.0, [-60, -150, 25]],
	"up": [[2348, 1010, -7376], [2140, 1430, -7440], 50.0, [-16, 22, 0]],
	"near": [[2372, 1345, -7398], [2160, 960, -7392], 52.0, [-22, -40, 6]],
}
# Who speaks each line, to whom, and what is shown for how long; the last of them stays until the line ends. "x" is x's face, "x<" from the other side.
const MESSAGE := [
	["m01_int_d_thor", "thor", "oneill", [["room", 4.6], ["thor", 0]]],
	["m01_int_e_tealc", "tealc", "thor", [["tealc", 0]]],
	["m01_int_f_thor", "thor", "tealc", [["thor<", 5.2], ["carter", 0]]],
	["m01_int_g_daniel", "jackson", "thor", [["jackson", 0]]],
	["m01_int_h_thor", "thor", "jackson", [["thor", 5.8], ["ramp", 4.6], ["thor<", 0]]],
	["m01_int_i_oneill", "oneill", "thor", [["oneill", 0]]],
	["m01_int_j_thor", "thor", "oneill", [["thor", 4.4], ["oneill<", 0]]],
	["m01_int_k_oneill", "oneill", "thor", [["oneill<", 0]]],
	["m01_int_l_thor", "thor", "oneill", [["thor<", 0]]],
	["m01_int_m_carterdaniel", "carter", "thor", [["team", 0]]],
	["m01_int_n_oneill", "oneill", "thor", [["oneill", 5.0], ["team", 3.8], ["oneill<", 0]]],
	["m01_int_o_thor", "thor", "oneill", [["thor", 0]]],
	["m01_int_p_carter", "carter", "thor", [["carter", 0]]],
	["m01_int_q_thor", "thor", "carter", [["thor", 0]]],
	["m01_int_r_carter", "carter", "oneill", [["carter", 3.4], ["oneill", 0]]],
	["m01_int_s_thor", "thor", "carter", [["ramp", 0]]],
	["m01_int_t_oneill", "oneill", "carter", [["oneill", 2.2], ["room", 0]]],
]
const PLAN := [
	["m02brief_01_a_oneill", "oneill", "thor", [["ramp", 2.3], ["oneill", 0]]],
	["m02brief_01_b_carter", "carter", "oneill", [["carter<", 4.6], ["room", 0]]],
	["m02brief_01_c_oneill", "oneill", "carter", [["oneill<", 0]]],
	["m02brief_01_d_daniel", "jackson", "oneill", [["jackson", 0]]],
	["m02brief_01_e_carter", "carter", "oneill", [["carter", 4.4], ["oneill", 0]]],
	["m02brief_01_f_oneill", "oneill", "carter", [["oneill<", 5.6], ["team", 7.0], ["oneill", 0]]],
	["m02brief_01_g_thor", "thor", "oneill", [["thor", 0]]],
	["m02brief_01_h_oneill", "oneill", "thor", [["oneill", 0]]],
	["m02brief_01_h2_oneill", "oneill", "thor", [["oneill<", 0]]],      # Thor answers it, but the briefing has no recording of it (tools/briefing.py)
	["m02brief_01_i_thor", "thor", "oneill", [["thor", 0]]],
	["m02brief_01_j_oneill", "oneill", "thor", [["oneill", 0]]],
	["m02brief_01_k_thor", "thor", "oneill", [["thor<", 0]]],
	["m02brief_01_l_oneill", "oneill", "carter", [["ramp", 0]]],
]
var main: Node3D
var mission: Node
var camera := Camera3D.new()
var thor_home := PI                                       # the way he looks when nobody talks to him
var thor: Node3D
var words := {}
var key := OmniLight3D.new()                                # in close shots, from beside the camera, on people only
var shot := ""
var shot_for := 0.0
var from := Vector3.ZERO
var to := Vector3.ZERO
var drift := Vector3.ZERO
var walkers := []
var sheet := ColorRect.new()                                # the card between two parts
var small := Label.new()
var large := Label.new()
var rule := ColorRect.new()
var gone := 0
var speaking: Node3D                                       # whose line it is
var act := 0                                               # which of the three parts runs
var views := VIEWS                                         # prologue.gd has others


func _ready() -> void:
	set_up()
	thor = Node3D.new()
	thor.set_script(Thor)
	thor.main = main
	main.add_child(thor)
	main.people["thor"] = thor
	team(false)
	thor.global_position = floor_at(PLACES["thor"])
	thor.rotation.y = PI                                     # his back to the gate
	while not main.begun:
		await get_tree().process_frame
	main.music.ask_piece("IMusicActorA")
	main.music.ask_mood(1)
	show_("room")
	if main.staged == "DEPART":
		sheet.modulate.a = 1.0                                   # from here on the sheet is the dark
		main.screen.fade(0.0, 0.1)
	for part in [leave] if main.staged == "DEPART" else [message, plan, leave]:      # before mission 3 they only go: what is said was said upstairs
		mission.skip = false
		act += 1
		await part.call()
	mission.skip = false
	finish()


## What every talk of this kind needs: the words, the camera, the dark between, and a player who does as he is told.
func set_up() -> void:
	mission = main.mission
	mission.scene_on = true
	main.screen.cinema(true)
	words = JSON.parse_string(FileAccess.get_file_as_string(main.content.path_join("captions.json")))
	add_child(camera)
	camera.near = 0.05
	camera.add_child(key)
	key.light_cull_mask = 2
	key.light_color = Color(1.0, 0.95, 0.88)
	key.omni_range = 4.0
	key.light_energy = 0.0
	key.light_specular = 0.35
	camera.current = true
	cards()
	main.player.scripted = true
	main.player.leave_car()


# ---- the three parts

func message() -> void:
	main.screen.fade(0.0, 1.0)
	await mission.pause(1.0)
	thor.call_in(true, 1.4)
	main.say("teleport", thor.global_position + Vector3.UP, -20.0, 1.5, 0.0, 9.0)
	await mission.pause(1.9)
	await talk(MESSAGE)
	thor.call_in(false, 0.7)
	await mission.pause(0.9)
	await dark("LATER")


func plan() -> void:
	thor.model.hide()
	face_all("thor")
	show_("room")
	await light_()
	await mission.pause(0.3)
	thor.beam_in(true)
	await mission.pause(1.7)
	await talk(PLAN)
	await mission.pause(0.25)
	show_("room")
	thor.beam_in(false)
	await mission.pause(1.9)
	await dark("ONE HOUR LATER")


func leave() -> void:
	thor.model.hide()
	thor.beam.hide()
	main.people.erase("thor")
	team(true)
	var gate: Node3D = main.gates.values()[0] if main.gates else null
	if not gate:
		return
	gate.lit(5)
	show_("desk")
	light_()
	await mission.pause(0.5)
	gate.dial(4.3 * 7.0, 5)                                 # the last two of seven, as slowly as in the menu
	await mission.pause(4.6)
	show_("top")
	await mission.pause(4.3)
	if mission.skip:
		return
	show_("burst")
	gate.switch()
	await mission.pause(4.3)
	show_("away")
	create_tween().tween_property(gate.glow, "light_energy", 1.0, 1.5)      # else faces near it are white
	var i := 0
	for who in walkers:
		march(who, 0.25 + i * 0.75 + (1.6 if i > 2 else 0.0))
		i += 1
	await mission.pause(6.0)
	show_("up")
	await mission.pause(5.6)
	show_("near")
	var most := 14.0
	while gone < walkers.size() and most > 0 and not mission.skip:
		most -= get_process_delta_time()
		await get_tree().process_frame
	await mission.pause(0.7)


func finish() -> void:
	await dark("")
	shot = "card"
	lead_to(main.next_mission("M03A") if main.staged == "DEPART" else "M02A")


## The weapons he has in the next part; {} are those of a new mission.
func after() -> Dictionary:
	return {}


func lead_to(map: String) -> void:
	print("the map leads to ", map)
	if OS.has_environment("SG1_TEST") and not OS.has_environment("SG1_CHAIN"):
		get_tree().quit()
		return
	var to: String = load("res://chosen.gd").hold(map, Session)      # the menu, when that mission is not built
	Session.map = to
	Session.kit = after()
	if to == map:
		Session.keep()
	map = to
	Loading.over(get_tree(), map).change()                    # it says where they arrive, and stays until the map is there


# ---- people

func floor_at(at: Array) -> Vector3:
	var from_: Vector3 = main.place([at[0], at[1], -7500.0])
	var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from_, from_ + Vector3.DOWN * 6.0, 1))
	return hit["position"] if hit else main.place([at[0], at[1], -7690.0])


func member(who: String, file: String, arm: String) -> Node3D:
	var p: Node3D = main.pawn(file, arm, floor_at(LINED_UP.get(who, PLACES.get(who, PLACES["oneill"]))) + Vector3.UP * 0.1, 0)
	p.tag = who
	p.health = 1000.0
	p.full = 1000.0
	main.people[who] = p
	return p


func team(armed: bool) -> void:
	for who in ["carter", "jackson", "tealc"]:
		var old: Variant = main.people.get(who)
		if is_instance_valid(old):
			old.queue_free()
		member(who, who, ("staff" if who == "tealc" else "p90") if armed else "")
	if armed and main.staged != "DEPART":                    # SG-1 goes to the silent ship alone
		member("grey", "grey", "p90")
		member("sg3a", "soldier", "p90")
		member("sg3b", "soldier", "p90")
	if armed:
		main.player.kit = Arsenal.at_start()
		main.player.arm_now = "p90"
		main.player.take_up("p90")
	walkers = ["sg3b", "sg3a", "grey", "jackson", "carter", "tealc", "oneill"].map(func(w): return main.person(w)).filter(func(w): return w != null) if armed else []
	for who in (LINED_UP if armed else PLACES):
		var p: Node3D = main.person(who)
		if not p or p == thor:
			continue
		p.script_of = "briefing"
		p.gait = "walk"
		p.alertness = 0
		p.crouched = false
		p.put(floor_at((LINED_UP if armed else PLACES)[who]) + Vector3.UP * 0.1)
		p.look_point = main.place([2181, GATE_AT, -7300]) if armed else thor.global_position + Vector3.UP
		p.rotation.y = atan2(p.global_position.x - p.look_point.x, p.global_position.z - p.look_point.z)


func face_all(whom: String) -> void:
	for who in PLACES:
		var p: Node3D = main.person(who)
		if p and p != thor and main.person(whom):
			p.look_point = main.person(whom).global_position + Vector3.UP


## Through the gate: up the ramp, and at the water they are gone.
func march(who: Node3D, after: float) -> void:
	await mission.pause(after)
	if not is_instance_valid(who) or mission.skip:
		return
	who.look_point = null
	who.travel(main.place([2181.0 + clampf(who.global_position.x * 100.0 - 2181.0, -55, 55), 700, -7433]))


func _physics_process(_delta: float) -> void:
	for who in walkers:
		if is_instance_valid(who) and who.visible and who.global_position.z * 100.0 < GATE_AT + 6.0:
			who.hide()
			who.process_mode = Node.PROCESS_MODE_DISABLED
			gone += 1
			main.say("stargate_puddle_thru", who.global_position + Vector3.UP, -8.0, randf_range(0.94, 1.06), 0.0, 9.0)
			main.gates.values()[0].touched()


## The Asgard's beam, as thor.gd has it for Thor himself: a pillar of white light, and who stood in it is gone.
func beam_up(who: Node3D) -> void:
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.55
	tube.bottom_radius = 0.55
	tube.height = 5.0
	tube.cap_top = false
	tube.cap_bottom = false
	beam.mesh = tube
	var bright := ShaderMaterial.new()
	bright.shader = Shader.new()
	bright.shader.code = Thor.BEAM
	beam.material_override = bright
	add_child(beam)
	beam.global_position = who.global_position + Vector3.UP * 2.5
	beam.scale = Vector3(0.25, 1, 0.25)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.7, 0.86, 1.0)
	glow.light_energy = 0.0
	glow.omni_range = 5.0
	add_child(glow)
	glow.global_position = who.global_position + Vector3.UP
	main.say("teleport", who.global_position + Vector3.UP, -12.0, randf_range(1.05, 1.15), 0.0, 12.0)
	var strength := func(v: float) -> void: bright.set_shader_parameter("strength", v)
	var t := create_tween().set_parallel()
	t.tween_method(strength, 0.0, 0.6, 0.45)         # four of them stand close together
	t.tween_property(beam, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(glow, "light_energy", 2.2, 0.45)
	t.tween_callback(who.hide).set_delay(0.6)
	t.tween_method(strength, 0.6, 0.0, 0.75).set_delay(0.75)
	t.tween_property(glow, "light_energy", 0.0, 0.7).set_delay(0.75)
	t.chain().tween_callback(beam.queue_free)


# ---- who says what

func talk(lines: Array) -> void:
	for l in lines.slice(OS.get_environment("SG1_LINE").to_int()):      # tests begin later
		if mission.skip:
			return
		var speaker: Node3D = main.person(l[1])
		var other: Node3D = main.person(l[2])
		mission.addressed = other
		speaking = speaker
		var mark: Node3D = other if speaker == thor else speaker
		if mark and thor:
			thor.goal = thor_home + 0.65 * wrapf(atan2(thor.global_position.x - mark.global_position.x, thor.global_position.z - mark.global_position.z) - thor_home, -PI, PI)
		if speaker and speaker != thor and other:              # the body turns a little towards whom he talks to, the head does the rest
			speaker.look_point = (other.global_position.lerp(thor.global_position, 0.45) if thor else other.global_position) + Vector3.UP
		run_shots(l[0], l[3])
		if String(l[0]).ends_with("carterdaniel") and main.person("jackson"):
			main.person("jackson").speak(l[0], main.speech(l[0]))
		await mission.talk({"DialogueName": l[0], "TalkerTag": {"jackson": "Jackson"}.get(l[1], String(l[1]).capitalize() if l[1] != "tealc" else "Tealc"), "SubTitleText": words.get(l[0], "")})
	mission.addressed = null
	speaking = null


func run_shots(line: String, shots: Array) -> void:
	for s in shots:
		show_(s[0])
		if s[1] <= 0:
			return
		await mission.pause(s[1])
		if mission.skip:
			return


# ---- the camera

func head_of(who: Node3D) -> Vector3:
	if who.has_method("head"):
		return who.head()
	return (who.skeleton.global_transform * who.skeleton.get_bone_global_pose(who.parts["bip01 head"])).origin + Vector3.UP * 0.075


func show_(name_: String) -> void:
	if name_ == shot and views.has(name_):
		return
	shot = name_
	shot_for = 0.0
	key.light_energy = 0.0 if views.has(name_) or name_.begins_with("thor") and thor.model.visible and thor.as_light else 0.55
	key.position = Vector3(-0.75 if name_.ends_with("<") else 0.75, 0.55, 0.1)
	if views.has(name_):
		var v: Array = views[name_]
		from = main.place(v[0])
		to = main.place(v[1])
		drift = main.place(v[3])
		camera.fov = v[2]
	else:
		var who: Node3D = main.person(name_.trim_suffix("<"))
		if not who:
			return
		var at := head_of(who)
		var sees: Node3D = speaking if is_instance_valid(speaking) and speaking != who else mission.addressed      # the camera stands beside whom he looks at
		if not is_instance_valid(sees) or sees == who:
			sees = thor if thor and who != thor else main.player
		var there := sees.global_position - who.global_position
		there = Vector3(there.x, 0, there.z).normalized()
		var side := -1.0 if name_.ends_with("<") else 1.0
		var far := 1.25 if who != thor else 1.2
		camera.fov = 29.0
		for turn in [0.45, -0.45, 0.62, -0.62, 0.28, -0.28]:         # the first place from which nobody stands in between
			from = at + there.rotated(Vector3.UP, turn * side) * far + Vector3.UP * (0.02 if who != thor else 0.1)
			if free_line(from, at, who):
				break
		to = at - Vector3.UP * 0.045
		drift = (at - from) * 0.07
	look()


func free_line(a: Vector3, b: Vector3, but: Node3D) -> bool:
	for who in get_tree().get_nodes_in_group("people") + ([thor] if thor else []):
		if who == but or not who.is_inside_tree() or who == thor and not thor.model.visible:
			continue
		var low: Vector3 = who.global_position
		var two := Geometry3D.get_closest_points_between_segments(low, low + Vector3.UP * 1.8, a, b)
		if two[0].distance_to(two[1]) < 0.42:
			return false
	return true


func look() -> void:
	var t := 1.0 - exp(-shot_for * 0.14)
	var at := from + drift * t * 1.6
	camera.global_position = at
	if at.distance_to(to) > 0.05:
		camera.look_at(to, Vector3.UP)


func _process(delta: float) -> void:
	if not get_tree().paused:
		shot_for += delta
	if not views.has(shot) and shot:                            # the head moves while somebody talks; the camera goes along, slowly
		var who: Node3D = main.person(shot.trim_suffix("<"))
		if who:
			to = to.lerp(head_of(who) - Vector3.UP * 0.045, 1.0 - exp(-delta * 2.2))
	look()
	if not camera.current:
		camera.current = true


# ---- the dark between, and what stands in it

func cards() -> void:
	var above := CanvasLayer.new()
	above.layer = 60
	add_child(above)
	var all := Control.new()
	all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	above.add_child(all)
	sheet.color = Color.BLACK
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.modulate.a = 0.0
	all.add_child(sheet)
	for l in [small, large]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
		l.add_theme_font_override("font", spaced(8 if l == small else 6, 500 if l == small else 300))
		l.modulate.a = 0.0
		sheet.add_child(l)
	small.add_theme_font_size_override("font_size", 22)
	small.add_theme_color_override("font_color", Color(1.0, 0.72, 0.36))
	large.add_theme_font_size_override("font_size", 58)
	large.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	for l in [[small, -78.0], [large, -42.0]]:
		l[0].anchor_top = 0.5
		l[0].anchor_bottom = 0.5
		l[0].offset_top = l[1]
		l[0].offset_bottom = l[1] + 76
	rule.color = Color(1.0, 0.72, 0.36, 0.8)
	rule.anchor_left = 0.5
	rule.anchor_right = 0.5
	rule.anchor_top = 0.5
	rule.anchor_bottom = 0.5
	rule.offset_top = 48
	rule.offset_bottom = 50
	rule.offset_left = 0
	rule.offset_right = 0
	sheet.add_child(rule)


func spaced(gap: int, weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = main.screen.voice_font.base_font if weight < 400 else main.screen.name_font.base_font
	f.spacing_glyph = gap
	return f


## To black, some words for a moment, and still black. Skipping gets here too, only sooner.
func dark(said: String) -> void:
	var quick: bool = mission.skip
	mission.skip = false
	var t := create_tween()
	t.tween_property(sheet, "modulate:a", 1.0, 0.25 if quick else 0.8)
	await t.finished
	if said:
		card("", said)
		await mission.pause(1.7)
		var u := create_tween()
		u.tween_property(large, "modulate:a", 0.0, 0.3)
		await u.finished


func light_() -> void:
	small.modulate.a = 0.0
	large.modulate.a = 0.0
	rule.offset_left = 0
	rule.offset_right = 0
	var t := create_tween()
	t.tween_property(sheet, "modulate:a", 0.0, 0.8)
	await t.finished


func card(first: String, second: String) -> void:
	small.text = first
	large.text = second
	large.add_theme_font_size_override("font_size", 58 if first else 30)
	large.offset_top = -42.0 if first else -20.0
	var t := create_tween().set_parallel()
	t.tween_property(small, "modulate:a", 1.0, 0.5)
	t.tween_property(large, "modulate:a", 1.0, 0.7).set_delay(0.15 if first else 0.0)
	if first:
		t.tween_property(rule, "offset_left", -210.0, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		t.tween_property(rule, "offset_right", 210.0, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

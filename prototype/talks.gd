extends "res://briefing.gd"
## The talks between the missions, the end of the last mission and the farewell after it. The original recorded them all (the folders of Speech that end
## in "int", M19Brief, the last lines of M21, Coda) and no map plays them. The voices are its own, and so are the rooms, borrowed from its maps, and the
## people; who stands where, the cameras and the order of the pictures are new. SCENES says all of that; without pictures of its own a line gets them
## from its length: who speaks, then who listens. Space or A skips one part. Tests: SG1_MAP=FINALE and so on, with the variables of brief_test.gd; SG1_FROM=8 begins each part at that line.
## The lines come from tools/talks.py.

const Scenes := preload("res://talk_scenes.gd")
var level := 0.0                                           # where the floor of this part is looked for, in the original's centimetres
var last_side := false
var shown := 0
var part := {}
var cast_ := []


func _ready() -> void:
	set_up()
	words.merge(Scenes.WRITTEN)                              # what we wrote ourselves is shown like what was recorded
	var scene: Dictionary = Scenes.ALL[main.staged]
	sheet.modulate.a = 1.0                                   # nobody sees them take their places
	main.player.hide()
	while not main.begun:
		await get_tree().process_frame
	main.screen.fade(0.0, 0.1)                               # from here on the sheet is the dark
	main.music.ask_piece("IMusicActorA")
	main.music.ask_mood(scene.get("mood", 1))
	for p in scene["parts"]:
		mission.skip = false
		act += 1
		await play(p)
	mission.skip = false
	await dark("")
	shot = "card"
	if scene["to"] == "MAINMENU":
		lead_to("")                                            # the end: the menu
	else:
		lead_to(main.next_mission(scene["to"]))


func play(p: Dictionary) -> void:
	part = p
	level = p["level"]
	views = p.get("views", {}).duplicate()
	for who in cast_:                                          # the ones of the part before
		if main.people.get(who) == thor:
			thor = null
		if who != "oneill" and is_instance_valid(main.people.get(who)):
			main.people[who].queue_free()
		main.people.erase(who)
	cast_.clear()
	main.people["oneill"] = main.player
	main.player.visible = p["people"].any(func(q): return q[0] == "oneill")
	if not main.player.visible:
		main.player.put(floor_at(p["people"][0][3]) + Vector3(0, -30, 0))      # out of the way of cameras and lines of sight
		main.people.erase("oneill")
	if p.has("set"):
		await call(p["set"])
	for q in p["people"]:
		stand(q)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for q in p["people"]:
		var other: Node3D = main.person(q[4]) if q[4] is String else null
		towards(main.person(q[0]), other.global_position + Vector3.UP if other else main.place([q[4][0], q[4][1], level]))
	if p.has("before"):
		await call(p["before"])
	mission.addressed = null
	speaking = null
	show_(p.get("first", p["people"][0][0]))
	if p.get("card", "") != "" and not mission.skip:
		card("", p["card"])
		await mission.pause(2.0)
	if not p.get("dark", false):                              # what is only heard
		light_()
	await mission.pause(p.get("wait", 1.0))
	last_side = false
	var all: Array = p["lines"].slice(OS.get_environment("SG1_FROM").to_int())      # tests begin later
	for n in all.size():
		var l: Array = all[n]
		if mission.skip:
			break
		if l.size() == 1:                                       # something happens here
			await call(l[0])
		else:
			if is_instance_valid(apple):
				var then: Array = all.slice(n + 1).filter(func(x): return x.size() > 1)
				var line: AudioStream = main.speech(l[0])
				apple.hears(l[0], line.get_length() if line else 2.0, then[0][0] if then else "")
			await talk([[l[0], l[1], l[2], l[3] if l.size() > 3 else pictures(l)]])
	if not mission.skip:
		await mission.pause(p.get("after", 0.8))
	await dark("")
	for it in [seen, apple, tablet]:                          # also when their part was skipped
		if is_instance_valid(it):
			it.queue_free()


## A part may have pictures that are only shown where a line or a deed asks for them ("more"): the others come and go by themselves.
func show_(name_: String) -> void:
	if flight and flight.screen and name_.trim_suffix("<") == "hammond":      # he is only to be seen there
		name_ = "screen"
	var asked: bool = part.get("more", {}).has(name_)
	if asked:
		views[name_] = part["more"][name_]
	super(name_)
	if asked:
		views.erase(name_)


## Who speaks, from alternating sides; in a long line also who listens, or the room.
func pictures(l: Array) -> Array:
	var line: AudioStreamWAV = main.speech(l[0])
	var long: float = line.get_length() if line else 3.0
	last_side = not last_side
	shown += 1
	var a: String = (l[1] if main.person(l[1]) else l[2]) + ("<" if last_side else "")      # somebody on the radio is not to be seen
	var b: String = (l[2] if main.person(l[2]) else l[1]) + ("" if last_side else "<")
	var wide: Array = views.keys()
	if long < 1.6 and shown % 3 == 0 and shot != "" and not views.has(shot):      # a word or two: the picture stays, now and then
		return [[shot, 0]]
	if long < 6.5:
		return [[a, 0]] if shown % 5 or wide.is_empty() else [[wide[shown % wide.size()], 0]]
	var out := [[a, minf(long * 0.45, 5.5)]]
	if long > 13.0 and wide:
		out.append([wide[shown % wide.size()], 4.5])
	out.append([b, 2.6])
	out.append([a.trim_suffix("<") + ("" if last_side else "<"), 0])
	return out


# ---- people

func floor_at(at: Array) -> Vector3:
	var from_: Vector3 = main.place([at[0], at[1], level + 90.0])
	var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from_, from_ + Vector3.DOWN * 4.0, 1))
	if not hit and OS.has_environment("SG1_TEST"):
		print("piece no floor at ", at, " near ", level)
	return hit["position"] if hit else main.place([at[0], at[1], level])


## who, whose figure, what he holds, where, whom or what he looks at
func stand(q: Array) -> void:
	var p: Node3D
	if q[1] == "thor":
		thor = Node3D.new()
		thor.set_script(Thor)
		thor.main = main
		main.add_child(thor)
		main.people["thor"] = thor
		thor.global_position = floor_at(q[3])
		thor.dress(false)
		thor.model.show()
		cast_.append("thor")
		return
	if q[0] == "oneill":
		p = main.player
		p.show()
		var arm: String = q[2] if q[2] else "none"
		if not p.kit.has(arm):
			p.kit[arm] = Arsenal.full(arm)
		p.take_up(arm)
	else:
		var old: Variant = main.people.get(q[0])
		if is_instance_valid(old):
			old.queue_free()
		p = member(q[0], q[1], q[2])
		cast_.append(q[0])
	p.script_of = "briefing"
	p.gait = "walk"
	p.alertness = 0
	p.crouched = false
	p.put(floor_at(q[3]) + Vector3.UP * 0.1)


func towards(p: Node3D, at: Vector3) -> void:
	if not p:
		return
	p.look_point = at
	p.rotation.y = atan2(p.global_position.x - at.x, p.global_position.z - at.z)
	if p == thor:
		thor.goal = p.rotation.y
		thor_home = p.rotation.y


# ---- deeds

## White, and away again: what Oma does is not to be seen by human eyes.
func flash(time := 1.6) -> void:
	var white := ColorRect.new()
	white.color = Color(0.9, 0.96, 1.0)
	white.modulate.a = 0.0
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.get_parent().add_child(white)
	var t := create_tween()
	t.tween_property(white, "modulate:a", 1.0, time * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(white, "modulate:a", 0.0, time)
	t.tween_callback(white.queue_free)
	await mission.pause(time * 0.34)


## The leader is about to strike; a light comes between them.
func oma_comes() -> void:
	show_("heart")
	await mission.pause(0.6)
	main.say("teleport", main.place([19395, -24160, level + 100.0]), -10.0, 0.8, 0.0, 14.0)
	await flash()
	stand(["oma", "oma", "", [19290, -24170], "leader"])
	var oma: Node3D = main.person("oma")
	towards(oma, main.person("leader").global_position + Vector3.UP)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.8, 0.9, 1.0)
	glow.light_energy = 1.1
	glow.omni_range = 5.0
	glow.position = Vector3(0, 2.1, 0.7)
	oma.add_child(glow)
	for who in ["jackson", "oneill", "carter", "tealc"]:
		main.person(who).look_point = oma.global_position + Vector3.UP * 1.4
	await mission.pause(1.2)


## Everything stands still but the five of them: the leader in the middle of a move, and the colours are gone from the ship.
func stop_time() -> void:
	show_("over")
	await mission.pause(0.5)
	await flash(2.0)
	var leader: Node3D = main.person("leader")
	leader.process_mode = Node.PROCESS_MODE_DISABLED
	var oma: Node3D = main.person("oma")
	towards(oma, main.person("jackson").global_position + Vector3.UP * 1.4)
	for e in main.find_children("*", "WorldEnvironment", true, false):
		e.environment.adjustment_enabled = true
		create_tween().tween_property(e.environment, "adjustment_saturation", 0.45, 1.2)
	main.music.ask_mood(0)
	await mission.pause(1.6)


func beamed() -> void:
	flash(2.4)


func alarm() -> void:
	main.say("sgcalarm", main.player.global_position + Vector3(2, 2, 2), -22.0, 1.0, 9.0, 20.0)
	await mission.pause(1.2)


## The alarm for intruders: a red lamp turns as long as they stay in the room.
func red_alarm() -> void:
	for at in [[-20560, 27930, -13390], [-20960, 28260, -13390]]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.10, 0.05)
		lamp.omni_range = 7.0
		lamp.light_energy = 0.0
		add_child(lamp)
		lamp.global_position = main.place(at)
		var t := lamp.create_tween().set_loops()
		t.tween_property(lamp, "light_energy", 3.4, 0.45).set_trans(Tween.TRANS_SINE)
		t.tween_property(lamp, "light_energy", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	for who in cast_ + ["oneill"]:
		if main.person(who):
			main.person(who).look_point = main.place([-20800, 28100, -13400])
	show_("other")
	await alarm()


func siler_comes() -> void:
	var made := FileAccess.file_exists(main.content.path_join("people/siler.glb"))      # by tools/siler.py; the disc has him look like any engineer
	stand(["siler", "siler" if made else "engineer", "", [-21330, 28130], "oneill"])
	show_("length")
	var p: Node3D = main.person("siler")
	await p.travel(floor_at([-21060, 28110]))
	p.look_point = main.player.global_position + Vector3.UP
	await mission.pause(0.3)


func siler_goes() -> void:
	var p: Node3D = main.person("siler")
	p.look_point = null
	p.travel(floor_at([-21400, 28130]))
	await mission.pause(0.5)


## The gate room's call has brought everybody to the desks.
func later() -> void:
	await dark("")
	stand(["carter", "carter", "", [-20640, 28120], "oneill"])
	towards(main.person("carter"), main.player.global_position + Vector3.UP)
	show_("side")
	light_()
	await mission.pause(0.8)


## As at the start of mission 1: Thor's beam takes them.
func send_over() -> void:
	show_("hall")
	await mission.pause(0.5)
	for who in ["tealc", "jackson", "carter", "oneill"]:
		beam_up(main.person(who))
		await mission.pause(0.12)
	await mission.pause(1.6)


const Vision := preload("res://vision.gd")
const Flight := preload("res://flight.gd")
const Apple := preload("res://apple.gd")
var seen: Node3D                                           # what Daniel is going to see
var tablet: MeshInstance3D
var writing: StandardMaterial3D
var apple: Node3D


## The office with a tablet on the desk; and what is seen in it, built while it is dark.
func study() -> void:
	seen = Node3D.new()
	seen.set_script(Vision)
	seen.main = main
	seen.talks = self
	main.add_child(seen)
	seen.build()
	tablet = MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.34, 0.035, 0.25)
	tablet.mesh = b
	writing = StandardMaterial3D.new()
	writing.albedo_texture = load_glyphs("c")
	writing.normal_enabled = true
	writing.normal_texture = load_glyphs("n")
	writing.albedo_color = Color(0.62, 0.58, 0.5)
	writing.roughness = 0.85
	writing.uv1_scale = Vector3(1.0, 1.0, 1.0)
	writing.emission_enabled = true
	writing.emission = Color.BLACK
	writing.emission_energy_multiplier = 1.0
	tablet.material_override = writing
	main.add_child(tablet)
	tablet.global_position = Vector3(-219.12, -135.105, 280.98)      # on the general's desk, at Daniel's end of it
	tablet.rotation.y = 0.5
	views["tablet"] = [[tablet.global_position.x * 100 - 34, tablet.global_position.z * 100 + 26, tablet.global_position.y * 100 + 42], [tablet.global_position.x * 100, tablet.global_position.z * 100, tablet.global_position.y * 100], 44.0, [4, -4, -5]]
	print("piece tablet at ", tablet.global_position)


func load_glyphs(which: String) -> Texture2D:
	var path: String = main.content.path_join("hd/M15Tex.utx.M15_Glyphwall_%s.png" % which)
	return ImageTexture.create_from_image(Image.load_from_file(path)) if FileAccess.file_exists(path) else null


func takes_apple() -> void:
	apple = Node3D.new()
	apple.set_script(Apple)
	apple.main = main
	apple.who = main.player
	main.add_child(apple)
	var first: Array = part["lines"].slice(OS.get_environment("SG1_FROM").to_int()).filter(func(x): return x.size() > 1)
	if first and apple.BITES.has(first[0][0]) and apple.BITES[first[0][0]][0][0] < apple.LIFT:
		apple.wants = 1.0                                       # the scene opens with a bite


## The tablet begins to glow, and Daniel sees something.
func vision() -> void:
	var he: Node3D = main.person("jackson")
	he.look_point = tablet.global_position
	show_("jackson")
	await mission.pause(0.7)
	show_("tablet")
	main.say("teleport", tablet.global_position, -20.0, 0.6, 0.0, 8.0)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.5, 0.78, 1.0)
	lamp.omni_range = 2.6
	lamp.light_energy = 0.0
	tablet.add_child(lamp)
	lamp.position.y = 0.22
	writing.emission_texture = writing.albedo_texture
	writing.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	var t := create_tween().set_parallel()
	t.tween_property(writing, "emission", Color(1.4, 3.2, 5.0), 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(lamp, "light_energy", 1.6, 1.8)
	await mission.pause(1.5)
	await flash(1.2)
	await seen.show_it()
	writing.emission = Color.BLACK
	lamp.queue_free()
	towards(he, main.player.global_position + Vector3.UP)
	show_("jackson<")
	await mission.pause(1.0)


## "Where are you going?": to the door, and there he turns round once more.
func to_the_door() -> void:
	show_("door")
	var he: Node3D = main.player
	he.look_point = null
	he.gait = "walk"
	walk_out(he)
	main.person("jackson").look_point = main.place([-21690, 27930, level + 150])
	await mission.pause(1.5)


func walk_out(he: Node3D) -> void:
	await he.travel(floor_at([-21715, 27935]))
	he.look_point = main.person("jackson").global_position + Vector3.UP


## And he is gone.
func leaves() -> void:
	show_("door")
	var he: Node3D = main.player
	he.look_point = null
	he.gait = "walk"
	# the map has an invisible pane in this door frame, a part of the whole level: he passes through that, on a floor of his own
	var there := PhysicsRayQueryParameters3D.create(floor_at([-21715, 27960]) + Vector3.UP, floor_at([-21580, 27960]) + Vector3.UP, 1)
	var hit := main.get_world_3d().direct_space_state.intersect_ray(there)
	var ground := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(8, 0.2, 6)
	ground.add_child(c)
	main.add_child(ground)
	ground.global_position = floor_at([-21600, 27980]) + Vector3.DOWN * 0.1
	if hit:
		he.add_collision_exception_with(hit["collider"])
	he.path = PackedVector3Array([floor_at([-21700, 27965]), floor_at([-21600, 27965]), floor_at([-21420, 28060])])      # the net has a gap at the door
	await mission.pause(3.2)
	if OS.has_environment("SG1_TEST"):
		print("piece he left to ", he.global_position, ", still to go ", he.path)
	if hit:
		he.remove_collision_exception_with(hit["collider"])
	ground.queue_free()
	apple.queue_free()                                        # eaten


func shifu_goes() -> void:
	await flash(1.8)
	var s: Node3D = main.person("shifu")
	if s:
		s.hide()
	await mission.pause(0.8)


func oma_appears() -> void:
	show_("jackson")
	main.say("teleport", main.person("jackson").global_position + Vector3.UP, -14.0, 0.8, 0.0, 12.0)
	await flash()
	stand(["oma", "oma", "", part["oma"], "jackson"])
	var oma: Node3D = main.person("oma")
	towards(oma, main.person("jackson").global_position + Vector3.UP * 1.4)
	for who in ["jackson", "oneill", "carter", "tealc"]:
		main.person(who).look_point = oma.global_position + Vector3.UP * 1.4
	await mission.pause(0.8)


## In the middle of his sentence.
func oma_goes() -> void:
	await flash(1.4)
	var oma: Node3D = main.person("oma")
	if oma:
		oma.hide()
	await mission.pause(1.4)


func after() -> Dictionary:
	return Session.aside


# ---- aboard the Tel'tak: flight.gd

var flight: Node3D

func aboard() -> void:
	if flight:
		return
	flight = Node3D.new()
	flight.set_script(Flight)
	flight.talks = self
	add_child(flight)
	await flight.begin()


## In the snow under it.
func in_the_storm() -> void:
	await aboard()
	flight.go("storm")


func in_flight() -> void:
	await aboard()
	flight.go("space")


func in_the_blue() -> void:
	await aboard()
	flight.go("fast")


func lifts_off() -> void:
	await flight.lifts_off()


func days() -> void:
	await flight.days()


func hammond_calls() -> void:
	await flight.calls_in("hammond", "hammond")
	for w in part.get("aside", {}):                          # whoever stands in front of it makes room
		var p: Node3D = main.person(w)
		if p and not mission.skip:
			p.travel(floor_at(part["aside"][w]))
	for w in ["oneill", "jackson", "jacob"]:
		if main.person(w):
			main.person(w).look_point = flight.PLACE
	if not mission.skip:
		show_("past")
	await mission.pause(1.3)


func hangs_up() -> void:
	await flight.hangs_up()


func arrives() -> void:
	await flight.arrives()


## Nothing but dunes, as far as one sees.
func in_the_sand() -> void:
	for v in main.find_children("*", "GeometryInstance3D", true, false):
		if not main.player.is_ancestor_of(v):
			v.hide()
	var middle: Vector3 = main.place([3360, 14900, -3890])
	var hills := FastNoiseLite.new()
	hills.seed = 5
	hills.frequency = 0.018
	hills.fractal_octaves = 2
	var tool_ := SurfaceTool.new()
	tool_.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 160
	var wide := 420.0
	for y in n + 1:
		for x in n + 1:
			var at := Vector2(x, y) / n - Vector2(0.5, 0.5)
			at = at * at.length() * 2.0 * wide                    # finer in the middle
			var far := smoothstep(3.0, 45.0, at.length())
			var ridge := 1.0 - absf(hills.get_noise_2d(at.x, at.y * 0.55)) * 1.6
			tool_.set_uv(at * 0.5)
			tool_.add_vertex(Vector3(at.x, far * (ridge * 9.0 - 6.5), at.y))
	for y in n:
		for x in n:
			var a := y * (n + 1) + x
			for i in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				tool_.add_index(i)
	tool_.generate_normals()
	tool_.generate_tangents()
	var ground := MeshInstance3D.new()
	ground.mesh = tool_.commit()
	var ripples := FastNoiseLite.new()
	ripples.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ripples.frequency = 0.012
	ripples.domain_warp_enabled = true
	var bumps := NoiseTexture2D.new()
	bumps.width = 1024
	bumps.height = 1024
	bumps.seamless = true
	bumps.as_normal_map = true
	bumps.bump_strength = 6.0
	bumps.noise = ripples
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.66, 0.47, 0.29)
	sand.roughness = 1.0
	sand.metallic_specular = 0.1
	sand.normal_enabled = true
	sand.normal_texture = bumps
	sand.uv1_scale = Vector3(0.8, 0.22, 1.0)
	ground.material_override = sand
	add_child(ground)
	ground.global_position = middle
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(9, 1, 9)
	body.add_child(shape)
	add_child(body)
	body.global_position = middle + Vector3.DOWN * 0.5
	for e in main.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = e.environment
		var sky := ProceduralSkyMaterial.new()
		sky.sky_top_color = Color(0.20, 0.36, 0.60)
		sky.sky_horizon_color = Color(0.78, 0.68, 0.54)
		sky.ground_horizon_color = sky.sky_horizon_color
		sky.sky_curve = 0.12
		env.sky = Sky.new()
		env.sky.sky_material = sky
		env.background_mode = Environment.BG_SKY
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_light_color = Color(0.80, 0.66, 0.50)
		env.fog_density = 0.006
		env.fog_sky_affect = 0.35
	await bumps.changed

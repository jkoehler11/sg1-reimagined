extends Node3D
const Session := preload("res://session.gd")
const Arsenal := preload("res://arsenal.gd")
## One exported map: either waves of Jaffa, or a mission that the map's own script runs, with the squad.
## Everything of the game is read at the start from ../content, which the export tools write.

const Looks := preload("res://looks.gd")
const Kinds := preload("res://kinds.gd")
const Loading := preload("res://loading.gd")
# What each level of graphics turns on. "lamps" is how many lamps near the player throw shadows, "scale" how much of the screen is really drawn.
## What each step of a setting means. A preset sets the three alike.
const SHADOWS := [{"lamps": 0, "shadow": 1024, "far": 0.0, "splits": 0}, {"lamps": 2, "shadow": 2048, "far": 40.0, "splits": 2}, {"lamps": 3, "shadow": 4096, "far": 60.0, "splits": 4}, {"lamps": 6, "shadow": 4096, "far": 85.0, "splits": 4}]
const LIGHTING := [{"ao": false, "bounce": false, "mirror": false, "fog": false, "dust": 0.0}, {"ao": true, "bounce": false, "mirror": false, "fog": true, "dust": 0.4},
	{"ao": true, "bounce": true, "mirror": false, "fog": true, "dust": 0.7}, {"ao": true, "bounce": true, "mirror": true, "fog": true, "dust": 1.0}]
const FOLIAGE := [{"grass": 0.35, "reach": 20.0, "cast": false}, {"grass": 0.6, "reach": 28.0, "cast": false}, {"grass": 1.0, "reach": 38.0, "cast": false}, {"grass": 1.3, "reach": 50.0, "cast": true}]
const UPSCALE := [0.5, 0.59, 0.67, 1.0]
const STEPS := [1.0, 0.88, 0.77, 0.67, 0.58, 0.5]          # how far the picture is made coarser to keep the frame rate
var coarse := 0
var busy_for := 0.0
var easy_for := 0.0
var pace_now := 0.008
var searched := 0
var card := 0.0

const Where := preload("res://where.gd")
var content := Where.content()
var actors := {}
var more := {}
var cast := {}
var MAP := ""
var waves := false
var mission: Node
var devices: Node                                         # turrets, panels, ships and the like of the later missions
var later_map := false                                    # any but the first ones, whose maps were fitted by hand
var puzzle_tags := {}                                     # buttons that belong to a puzzle
var heard_of := {}                                        # every sound there is, by its name in small letters
var squad: Array[Node3D] = []
var cars: Array[Node3D] = []
const Guide := preload("res://guide.gd")
var guide: Node                                            # says what to do in missions whose own aims leave gaps
var nodes := {}                                            # what is drawn of an actor: [thing drawn, its body]
var people := {}
var loops := {}
var moves_of := {}
var uppers := {}
var strides := {}
var soles := {}
var checkpoint := Vector3.ZERO
var bottom := -100.0
var leaving := false
var begun := false
var loudness := {}                                         # how loud each recording is, as export_sounds.py measured it
var bark_wait := 6.0
var cries := {}                                            # what each Jaffa voice has not said yet
var cried := {}                                            # and what it said last
var shout_after := 0
var fought := 0
var cleared := -45000
var front := false                                         # the map is the scene behind the main menu
var title: Control
var brief := false                                         # nothing but a scene of our own staging: one of STAGED
var staged := ""                                           # which of them
var music: Node
var gates := {}
var switched := {}
var starts: Array[Dictionary] = []
var movers := {}
var unarmed := false                                       # the tutorial: he gets his weapons one by one
var alone := false                                         # and the team comes later
var drills: Array[Dictionary] = []                         # what the team can be ordered to fire at besides enemies
var covers: Array[Vector3] = []                            # the places the map itself names as cover
var covers_known := false
var chosen_one: Node3D                                     # who of the team the next order is for
var sounds := {}
var player: CharacterBody3D
var region: NavigationRegion3D
var wave := 0
var kills := 0
var blocked := {}                                           # pieces of the walkways that the map has closed, by the name of its BlockedPath
var wait := 4.0
var hud := {}
var looks: RefCounted
var fx: Node3D
var screen: Control
var options: Control
var mini_map: Control
var team_view: Control                                    # his health and his people
var mist := Color.BLACK                                    # what the haze far off looks like: the sky goes over into it
var surround := Environment.new()
var lamps: Array[Light3D] = []
var plants: Node3D
var cards := []                                           # the flat ferns of the original
var level_now := {}
var made_firm := 0
var known_places := PackedVector3Array()
var models := {}
var pictures := {}
var lamp_wait := 0.0
var suns: Array[DirectionalLight3D] = []
const Mission := preload("res://mission.gd")
const Update := preload("res://update.gd")
const Gaits := preload("res://gaits.gd")
var plain_materials := 0
var pickups: Array[Dictionary] = []
var paused_by_menu := false
var lost: CanvasLayer                                      # the end of a lost mission
var photo: Control
var loading: CanvasLayer                                   # the loading screen, while there is one
var fetched := {}                                          # what fetch() has read ahead: path -> scene
var for_later: Array[Callable] = []                        # what may only start when the whole map is there
var last_seen := 0                                         # when the loading screen last got a frame


static func place(v: Array) -> Vector3:
	return Vector3(v[0], v[2], v[1]) / 100.0


static func heading(rotation_: Array) -> float:
	return -rotation_[1] * PI / 32768.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().auto_accept_quit = false                      # Session.close does it
	Session.named()
	Session.bring()
	if OS.has_environment("SG1_EARLY"):
		load("res://close_test.gd").early(get_tree())
	MAP = Session.map
	if MAP == "":
		MAP = OS.get_environment("SG1_MAP")
		if MAP == "" and OS.has_environment("SG1_TEST") and not OS.has_environment("SG1_TITLE"):
			MAP = "DM-Subterranean"
	if MAP == "":
		front = FileAccess.file_exists(content.path_join("MainMenu/level.gltf")) and FileAccess.file_exists(content.path_join("menu/MM_main_menu.png"))
		var above := CanvasLayer.new()
		add_child(above)
		title = Control.new()
		title.set_script(load("res://title.gd"))
		title.main = self
		above.add_child(title)
		if Update.can():
			above.add_child(Update.new())
		if not front:
			return
		MAP = "MainMenu"
	loading = Loading.over(get_tree(), Session.map if front else MAP)
	await loading.up()
	if STAGED.has(MAP):
		brief = true
		staged = MAP
		MAP = STAGED[MAP][0]
	if not FileAccess.file_exists(content.path_join(MAP + "/level.gltf")):
		push_error("no exported map %s in %s" % [MAP, content])
		get_tree().quit(1)
		return
	waves = MAP.begins_with("DM-")
	later_map = not waves and not front and not brief and not MAP in ["M00", "M01A", "M02A", "M02B", "M02C", "M02D", "M05A"]
	unarmed = MAP == "M00" or brief
	alone = unarmed
	var began := Time.get_ticks_msec()
	get_tree().paused = true                                   # nothing moves in a map that is only half there
	var kept := ConfigFile.new()                               # how large the pictures are has to be known before they are read
	if OS.has_environment("SG1_TEXTURES"):
		Looks.Pictures.fine = OS.get_environment("SG1_TEXTURES").to_int()
	elif not OS.has_environment("SG1_TEST") and kept.load(Session.file("settings.cfg")) == OK:
		Looks.Pictures.fine = clampi(kept.get_value("settings", "textures", 1), 0, 2)
	looks = Looks.new(content)
	fx = Node3D.new()
	fx.set_script(load("res://effects.gd"))
	fx.main = self
	add_child(fx)
	keys()
	read_actors()
	mission = Node.new()
	mission.set_script(load("res://mission.gd"))
	mission.main = self
	add_child(mission)
	if Guide.has(MAP) and not waves:                          # its own aims leave gaps
		guide = Node.new()
		guide.set_script(Guide)
		guide.main = self
		add_child(guide)
	devices = Node.new()
	devices.set_script(load("res://devices.gd"))
	devices.main = self
	add_child(devices)
	await fetch()
	if FileAccess.file_exists(content.path_join("loudness.json")):
		loudness = JSON.parse_string(FileAccess.get_file_as_string(content.path_join("loudness.json")))
	mixer()
	get_viewport().use_debanding = true
	surroundings()
	await step(0.52)
	await build_level()
	await step(0.7)
	fires()
	make_hud()
	await step(0.72)
	player = CharacterBody3D.new()
	player.set_script(load("res://player.gd"))
	player.main = self
	player.model = copy_of("oneill")
	player.gun = copy_of("p90")
	add_child(player)
	starts.sort_custom(func(a, b): return a["place"] < b["place"])
	player.spawn(starts[0])
	people["oneill"] = player
	await step(0.76)
	if front:
		player.hide()
		player.collision_layer = 0
		player.process_mode = Node.PROCESS_MODE_DISABLED
		hud["layer"].hide()
		hud["layer"].process_mode = Node.PROCESS_MODE_DISABLED
	elif not waves and not brief:
		await gather_squad()
	place_cars()
	if actors.values().any(func(a): return a["class"] == "TransportRings"):
		load("res://rings.gd").prepare()
	await step(0.88)
	apply()
	print("materials without a large picture: ", plain_materials, "; loaded in %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	music = Node.new()
	music.set_script(load("res://music.gd"))
	music.main = self
	if not front:                                              # the menu plays its one piece itself
		add_child(music)
	get_tree().paused = false
	for c in for_later:
		c.call()
	mission.begin()
	if not waves:
		screen.dark.color.a = 1.0
	begin_map.call_deferred()
	if front:
		title.ready_to_show()
		return
	if brief:
		var b := Node.new()
		b.set_script(load(STAGED[staged][1]))
		b.main = self
		add_child(b)
	if OS.has_environment("SG1_TEST"):
		var t := Node.new()
		t.set_script(load("res://close_test.gd" if OS.has_environment("SG1_CLOSE") else "res://over_test.gd" if OS.has_environment("SG1_OVER") else "res://ships_test.gd" if OS.has_environment("SG1_SHIPS") else "res://sway_test.gd" if OS.has_environment("SG1_SWAY") else "res://brief_test.gd" if brief else "res://gate_pictures.gd" if OS.has_environment("SG1_GATE_PICTURES") else "res://rings_test.gd" if OS.has_environment("SG1_RINGS") else "res://ride_test.gd" if OS.has_environment("SG1_RIDE") else "res://lamp_test.gd" if OS.has_environment("SG1_LAMPS") else "res://door_test.gd" if OS.has_environment("SG1_DOORS") else "res://boss_test.gd" if OS.has_environment("SG1_BOSS") else "res://swarm_test.gd" if OS.has_environment("SG1_SWARM") else "res://hills_test.gd" if OS.has_environment("SG1_HILLS") else "res://photo_test.gd" if OS.has_environment("SG1_PHOTO") else "res://words_test.gd" if OS.has_environment("SG1_WORDS") else "res://eyes_test.gd" if OS.has_environment("SG1_EYES") else "res://spots_test.gd" if OS.has_environment("SG1_SPOTS") else "res://sweep_test.gd" if OS.has_environment("SG1_SWEEP") else "res://carry_test.gd" if OS.has_environment("SG1_CARRY") else "res://islands.gd" if OS.has_environment("SG1_ISLANDS") else "res://clip_test.gd" if OS.has_environment("SG1_CLIP") else "res://portraits.gd" if OS.has_environment("SG1_PORTRAITS") else "res://demo.gd" if OS.has_environment("SG1_DEMO") else "res://moves.gd" if OS.has_environment("SG1_MOVES") else "res://people.gd" if OS.has_environment("SG1_PEOPLE") else "res://boxes.gd" if OS.has_environment("SG1_BOXES") else "res://show.gd" if OS.has_environment("SG1_SHOW") else "res://settle_test.gd" if OS.has_environment("SG1_SETTLE") else "res://step_test.gd" if OS.has_environment("SG1_STEP") else "res://leg_test.gd" if OS.has_environment("SG1_LEGS") else "res://arms_test.gd" if OS.has_environment("SG1_ARMS") else "res://flood_test.gd" if OS.has_environment("SG1_TO") else "res://probe_test.gd" if OS.has_environment("SG1_PROBE") else "res://staff_test.gd" if OS.has_environment("SG1_STAFF") else "res://route_test.gd" if OS.has_environment("SG1_ROUTE") else "res://perf_test.gd" if OS.has_environment("SG1_PERF") else "res://falls.gd" if OS.has_environment("SG1_FALLS") else "res://pad_test.gd" if OS.has_environment("SG1_PAD") else "res://tutorial_test.gd" if OS.has_environment("SG1_TUTOR") else "res://test.gd" if waves else "res://mission_test.gd"))
		t.main = self
		add_child(t)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if OS.has_environment("SG1_RINGS"):                      # to look at them in the game
			var t := Node.new()
			t.set_script(load("res://rings_test.gd"))
			t.main = self
			add_child(t)


func keys() -> void:
	var map := {"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "jump": [KEY_SPACE],
		"crouch": [KEY_CTRL, KEY_C], "run": [KEY_SHIFT], "walk": [], "map": [KEY_M], "reload": [KEY_R], "use": [KEY_E], "torch": [KEY_F], "view": [KEY_V], "order": [KEY_G], "cover": [KEY_T], "info": [KEY_TAB], "menu": [KEY_ESCAPE], "photo": [KEY_P],
		"arm_before": [KEY_Z], "arm_next": [KEY_X], "arm_1": [KEY_1], "arm_2": [KEY_2], "arm_3": [KEY_3], "arm_4": [KEY_4], "arm_5": [KEY_5], "arm_6": [KEY_6], "arm_7": [KEY_7]}
	var pads := {"jump": JOY_BUTTON_A, "crouch": JOY_BUTTON_B, "reload": JOY_BUTTON_X, "use": JOY_BUTTON_Y, "torch": JOY_BUTTON_DPAD_UP, "view": JOY_BUTTON_RIGHT_STICK, "order": JOY_BUTTON_LEFT_SHOULDER, "run_on": JOY_BUTTON_LEFT_STICK, "map": JOY_BUTTON_RIGHT_SHOULDER, "info": JOY_BUTTON_DPAD_DOWN, "arm_before": JOY_BUTTON_DPAD_LEFT, "arm_next": JOY_BUTTON_DPAD_RIGHT, "menu": JOY_BUTTON_START, "photo": JOY_BUTTON_BACK}
	var sticks := {"forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0], "left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
		"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0], "look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "zoom": [JOY_AXIS_TRIGGER_LEFT, 1.0]}
	if InputMap.has_action("forward"):
		return
	for a in map.keys() + pads.keys() + sticks.keys():
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
	for a in map:
		for k in map[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	for a in pads:
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = pads[a]
		InputMap.action_add_event(a, e)
	for a in sticks:
		var e := InputEventJoypadMotion.new()
		e.device = -1
		e.axis = sticks[a][0]
		e.axis_value = sticks[a][1]
		InputMap.action_add_event(a, e)
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:      # Godot has only keys for these two
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = pair[1]
		InputMap.action_add_event(pair[0], e)
	for pair in [["fire", MOUSE_BUTTON_LEFT], ["zoom", MOUSE_BUTTON_RIGHT]]:
		var e := InputEventMouseButton.new()
		e.button_index = pair[1]
		InputMap.action_add_event(pair[0], e)


func read_actors() -> void:
	more = JSON.parse_string(FileAccess.get_file_as_string(content.path_join(MAP + "/more.json")))
	cast = JSON.parse_string(FileAccess.get_file_as_string(content.path_join("cast.json")))
	for a in JSON.parse_string(FileAccess.get_file_as_string(content.path_join(MAP + "/actors.json")))["actors"]:
		actors[a["name"]] = a
		var p: Dictionary = a["properties"]
		if a["class"] == "PuzzleMover":
			puzzle_tags[String(p.get("Tag", "")).to_lower()] = true
		match a["class"]:
			"PlayerStart":
				starts.append({"at": place(p["Location"]), "yaw": heading(p.get("Rotation", [0, 0, 0])), "place": p.get("RosterNumber", 0), "event": p.get("Event", "")})
			"HealthPickup", "ShieldPickup", "P90Pickup", "PistolPickup", "ShotgunPickup", "ZatGunPickup", "StaffWeaponPickup", "StingerPickup", "KullDisruptorPickup", "KullDisruptorAmmoPickup":
				pickups.append({"kind": a["class"], "at": place(p["Location"]), "back": 0.0, "node": null, "event": p.get("Event", ""), "on": String(p.get("AttachTag", "")).to_lower()})
			"GoaAutoTurretMK3Pawn":                                  # not to be seen: the mark on a target the team is ordered to fire at
				if p.get("DrawScale3D", [1, 1, 1])[0] < 0.1:
					drills.append({"tag": String(p.get("Tag", "")).to_lower(), "at": place(p["Location"]), "on": String(p.get("AttachTag", "")).to_lower()})


# ---- reading ahead

## Who comes into a map later on. Read at the start, or the picture stands still for half a second when the first of them comes.
const LATER := {"SOS": ["soldier", "doctor"], "BRIEFING": ["grey", "soldier", "thor"], "DEPART": ["grey", "soldier", "thor"], "PROLOGUE": ["prime", "anubis", "kull"], "HOMECOMING": ["soldier"], "M00": ["soldier", "engineer", "doctor"], "M02A": ["jaffa", "grey"], "M02B": ["jaffa"], "M02C": ["jaffa"], "M02D": ["jaffa"], "M01A": ["replicator", "queen"], "M05A": ["reetou"]}


## Lets the loading screen have a frame, and tells it how far things are.
func step(part: float) -> void:
	loading.to(part)
	await get_tree().process_frame
	last_seen = Time.get_ticks_msec()


## Files, pictures and people are read by threads, while the loading screen moves. Nothing else may touch `looks`, `models` or `sounds` meanwhile.
func fetch() -> void:
	var who := ["oneill", "p90"]
	if waves or MAP == "DM-Subterranean":
		who.append_array(["jaffa", "staff"])
	elif not front:
		who.append_array(["staff"] if staged == PROLOGUE else ["tealc", "staff", "carter", "jackson"])
		who.append_array(LATER.get(staged if brief else MAP, []))
		for p in load("res://talk_scenes.gd").ALL.get(staged, {}).get("parts", []):
			who.append_array(p["people"].map(func(q): return q[1]).filter(func(w): return not w in who))
		if later_map:
			if Kinds.TEAMS.has(MAP):
				who = who.filter(func(w): return not w in ["tealc", "carter", "jackson"] or w in Kinds.TEAMS[MAP])
			who.append_array(Kinds.who_comes(actors, cast).filter(func(w): return not w in who and FileAccess.file_exists(file_of(w))))
		for a in actors.values():
			if a["class"] in ["Hummvee", "Semektet"]:
				who.append("hummer" if a["class"] == "Hummvee" else "semektet")
		if pickups.any(func(p): return p["kind"] == "HealthPickup"):
			who.append("medkit")
	var files := []
	for f in ["level.gltf", "ground.glb", "rocks.glb", "edges.glb"]:
		files.append(content.path_join(MAP + "/" + f))
	for w in who:
		files.append(file_of(w))
	files = files.filter(func(f): return FileAccess.file_exists(f))
	var lock := Mutex.new()
	var waiting := files.duplicate()
	var count := [0]
	var read := func():
		while true:
			lock.lock()
			var path: String = waiting.pop_front() if waiting else ""
			lock.unlock()
			if path == "" or Session.closing:
				return
			var scene := read_scene(path)
			lock.lock()
			fetched[path] = scene
			count[0] += 1
			lock.unlock()
	var script_ := FileAccess.get_file_as_string(content.path_join(MAP + "/actors.json")).to_lower()
	var other := {}                                         # sounds that only other missions have: read when they are wanted
	for n in Session.sounds_of(content):
		other[n] = true
	var hear := func():
		for f in DirAccess.get_files_at(content.path_join("sounds")):
			if Session.closing:
				return
			if f.ends_with(".wav"):
				heard_of[f.get_basename().to_lower()] = f
				if other.has(f.get_basename()) and not script_.contains("." + f.get_basename().to_lower() + "'"):
					continue
				sounds[f.get_basename()] = AudioStreamWAV.load_from_file(content.path_join("sounds/" + f))
	await busy([read, read, read, hear], func(): return 0.34 * count[0] / files.size())
	count[0] = 0
	await busy([func():
		for w in who:
			if Session.closing:
				return
			if not models.has(w) and (w != "thor" or FileAccess.file_exists(file_of(w))):
				models[w] = character(w)
			count[0] += 1], func(): return 0.34 + 0.16 * count[0] / who.size())


func busy(jobs: Array, how_far: Callable) -> void:
	Session.reading = true
	var threads := []
	for j in jobs:
		var t := Thread.new()
		t.start(j)
		threads.append(t)
	while threads.any(func(t): return t.is_alive()):
		await step(how_far.call())
	for t in threads:
		t.wait_to_finish()
	Session.reading = false
	while Session.closing:                                   # half a map is read: nothing to build from
		await get_tree().process_frame


# ---- the map

func load_scene(path: String) -> Node3D:
	if fetched.has(path):
		var ready_: Node3D = fetched[path]
		fetched.erase(path)
		return ready_
	return read_scene(path)


func read_scene(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(path, state)
	if err != OK:
		push_error("%s: %s" % [path, error_string(err)])
		return null
	looks.need(state.json.get("images", []).map(func(i): return i.get("name", "")))
	var j := state.json                                      # Godot forgets the names of pictures, so they are noted on the materials
	var list := state.get_materials()
	for i in mini(list.size(), j.get("materials", []).size()):
		var base: Dictionary = j["materials"][i].get("pbrMetallicRoughness", {}).get("baseColorTexture", {})
		if base and list[i]:
			list[i].set_meta("picture", j["images"][j["textures"][base["index"]]["source"]].get("name", ""))
	return doc.generate_scene(state) as Node3D


func dressed(source: Material, baked: bool, moves := false, person := false) -> ShaderMaterial:
	var old := source as BaseMaterial3D
	if old and MAP == "M01A" and looks.outside(old.resource_name):
		return looks.shaders["outside"]
	if not old or not looks.textures.has(old.get_meta("picture", "") + "_c"):
		plain_materials += 1
	return looks.dress(source, baked, moves, person)


func meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for m in node.find_children("*", "MeshInstance3D", true, false):
		out.append(m)
	return out


## Hair is two meshes (tools/groom.py: split): all locks from near, few and wide ones from afar and for the shadow.
const HAIR_NEAR := 4.5
func hair_of(scene: Node3D) -> void:
	for m in meshes(scene):
		var near := String(m.name).ends_with("_hair")
		if not near and not String(m.name).ends_with("_hair_far"):
			continue
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if near:
			m.visibility_range_end = HAIR_NEAR
			m.visibility_range_end_margin = 0.3
			continue
		m.visibility_range_begin = HAIR_NEAR
		m.visibility_range_begin_margin = 0.3
		var shade := m.duplicate() as MeshInstance3D
		shade.name = String(m.name) + "_shadow"
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visibility_range_begin = 0.0
		shade.visibility_range_end = 16.0
		m.add_sibling(shade)


func file_of(file: String) -> String:
	if file == "disruptor":                                    # the original shows it as a P90 too
		file = "p90"
	var better := content.path_join("people/" + file + ".glb") if not OS.has_environment("SG1_PLAIN") else ""      # rounder, by tools/people.py
	return better if FileAccess.file_exists(better) else content.path_join("characters/" + file + ".glb")


func character(file: String) -> Node3D:
	var scene := load_scene(file_of(file))
	for m in meshes(scene):
		m.layers = 2
		m.extra_cull_margin = 2.0
		m.set_meta("parts", range(m.mesh.get_surface_count()).map(func(i): return m.mesh.surface_get_material(i).resource_name.to_lower() if m.mesh.surface_get_material(i) else ""))
		for i in m.mesh.get_surface_count():
			var old := m.mesh.surface_get_material(i) as BaseMaterial3D
			if old and old.albedo_color.a < 0.1:
				old.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				continue
			m.set_surface_override_material(i, dressed(old, false, false, true))
	hair_of(scene)
	if file in GLASSES:
		glasses(scene, file)
	if file in ["carter", "jackson", "tealc"]:
		load("res://gear.gd").holster(self, scene)
	for also in ["jaffa_up"] if file in Kinds.JAFFA and file != "prime" else ["civil"] if file in Kinds.BARE + ["tokra", "langaran", "selmak"] else {"oneill": ["oneill_arms", "civil"], "soldier": ["civil"], "doctor": ["civil"], "hammond": ["civil"], "walter": ["civil"], "engineer": ["civil"]}.get(file, ["civil"] if brief and file in ["carter", "jackson", "tealc"] else []):      # how he holds the other weapons, how they get up, what one does without a weapon
		if not FileAccess.file_exists(content.path_join("characters/%s.glb" % also)):
			continue
		var more_ := load_scene(content.path_join("characters/%s.glb" % also))
		var from: AnimationPlayer = more_.find_children("*", "AnimationPlayer", true, false)[0]
		var into: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var library := into.get_animation_library(into.get_animation_library_list()[0])
		for n in from.get_animation_list():
			if not library.has_animation(n):
				var move_ := from.get_animation(n)
				for t in range(move_.get_track_count() - 1, -1, -1):      # one bone has no turn at all in a few of these
					if move_.track_get_type(t) == Animation.TYPE_ROTATION_3D and range(move_.track_get_key_count(t)).any(func(k): return not move_.track_get_key_value(t, k).is_finite() or move_.track_get_key_value(t, k).length() < 0.5):
						move_.remove_track(t)
				library.add_animation(n, move_)
		more_.free()
	return scene


var zat_grip := Transform3D(Basis(Vector3(-0.0846, 0.7877, 0.1113), Vector3(0.7858, 0.1002, -0.1118), Vector3(-0.124, 0.0975, -0.7843)), Vector3(0.0302, 0.1372, 0.0275))      # in the palm that holds the pistol


## The hands and weapons of the view through his own eyes. The original gives some parts of a weapon no picture; they have the one of the rest.
func for_own_eyes(file: String) -> Node3D:
	var path := content.path_join("people/%s.glb" % (file if file.begins_with("hands") else "own_" + file))      # the weapon in the other view is another shape
	if not FileAccess.file_exists(path) or OS.has_environment("SG1_PLAIN"):
		path = content.path_join("first/" + file + ".glb")
	if not FileAccess.file_exists(path):
		return null
	var scene := load_scene(path)
	for m in meshes(scene):
		var first_: ShaderMaterial = null
		for i in m.mesh.get_surface_count():
			var old := m.mesh.surface_get_material(i) as BaseMaterial3D
			if old and old.albedo_color.a < 0.1:
				old.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			elif old and old.resource_name.ends_with("None") and first_:
				m.set_surface_override_material(i, first_)
			else:
				m.set_surface_override_material(i, dressed(old, false, false, true))
				if first_ == null:
					first_ = m.get_surface_override_material(i)
	return scene


func move_in(player_: AnimationPlayer, name_: String) -> String:
	return move_names(player_).get(name_.to_lower(), "")


## Wire glasses as in the series, one mesh: half as wide and high as a rim, how round it is, how far below the pupil its middle is, the wire, its colour.
const GLASSES := {"jackson": [0.0230, 0.0158, 0.75, 0.0030, 0.0008, Color(0.2, 0.17, 0.13)], "walter": [0.0210, 0.0150, 0.78, 0.0042, 0.0008, Color(0.06, 0.05, 0.04)],
	"siler": [0.0232, 0.0158, 0.80, 0.0046, 0.0009, Color(0.27, 0.26, 0.24)]}


func glasses(scene: Node3D, who: String) -> void:
	var s: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var head := s.find_bone("Bip01 Head")
	var balls := PackedVector3Array()                      # not everybody has bones for the eyes
	for m in meshes(scene):
		for i in m.mesh.get_surface_count():
			var of := m.mesh.surface_get_material(i)
			if of and of.resource_name.to_lower().contains("eye") and not of.resource_name.to_lower().contains("lash"):
				balls.append_array(m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	if head < 0 or balls.is_empty():
		return
	var all := AABB(balls[0], Vector3.ZERO)
	for p in balls:
		all = all.expand(p)
	var half := [AABB(), AABB()]
	for p in balls:
		var k := 0 if p.x > all.get_center().x else 1
		half[k] = half[k].expand(p) if half[k].size != Vector3.ZERO or half[k].position != Vector3.ZERO else AABB(p, Vector3.ZERO)
	var form: Array = GLASSES[who]
	var hold := BoneAttachment3D.new()
	s.add_child(hold)
	hold.bone_name = s.get_bone_name(head)
	var to := s.get_bone_global_rest(head).affine_inverse()
	var wire := StandardMaterial3D.new()
	wire.albedo_color = form[5]
	wire.metallic = 0.4
	wire.roughness = 0.6
	wire.metallic_specular = 0.25
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.55, 0.57, 0.012)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.6                                    # clear, without lamps in it: they hid the eyes
	glass.metallic_specular = 0.0
	glass.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var l: Vector3 = half[0].get_center()
	var r: Vector3 = half[1].get_center()
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tube := func(line: Array, thick: float) -> void:      # a wire along a line of points
		var rings := []
		for k in line.size():
			var way: Vector3 = (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
			var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.BACK).normalized()
			var up := side.cross(way)
			rings.append(range(6).map(func(a): return [line[k], side * cos(a * TAU / 6) + up * sin(a * TAU / 6)]))
		for k in line.size() - 1:
			for a in 6:
				var b := (a + 1) % 6
				for q in [rings[k][a], rings[k][b], rings[k + 1][a], rings[k][b], rings[k + 1][b], rings[k + 1][a]]:
					frame.set_normal(q[1])
					frame.add_vertex(q[0] + q[1] * thick)
	var pane := SurfaceTool.new()
	pane.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front := all.end.z + 0.0148
	var middle := (l.x + r.x) / 2
	for e: Vector3 in [l, r]:
		var out_ := signf(e.x - middle)
		var at := Vector3(e.x + out_ * 0.0015, e.y - form[3], front)
		var rim: Array = range(49).map(func(k): return at + Vector3(signf(cos(k * TAU / 48)) * pow(absf(cos(k * TAU / 48)), form[2]) * form[0], signf(sin(k * TAU / 48)) * pow(absf(sin(k * TAU / 48)), form[2]) * form[1], 0))
		tube.call(rim, form[4])
		for k in 48:
			for p in [at, rim[k + 1], rim[k]]:
				pane.set_normal(Vector3.BACK)
				pane.add_vertex(p)
		var hinge := at + Vector3(out_ * form[0], 0.006, -0.0005)
		var ear := Vector3(e.x + out_ * 0.0455, e.y + 0.003, front - 0.098)
		tube.call([hinge, hinge + Vector3(out_ * 0.006, 0, -0.003), ear, ear + Vector3(0, -0.012, -0.014)], form[4])
	var gap: float = absf(l.x - r.x) / 2 + 0.0015 - form[0] + 0.0005
	var high: float = (l.y + r.y) / 2 - form[3] + 0.006
	tube.call([Vector3(middle - gap - 0.0005, high - 0.002, front), Vector3(middle - gap * 0.5, high + 0.001, front + 0.0015), Vector3(middle + gap * 0.5, high + 0.001, front + 0.0015), Vector3(middle + gap + 0.0005, high - 0.002, front)], form[4])
	for one in [[frame.commit(), wire], [pane.commit(), glass]]:
		var m := MeshInstance3D.new()
		m.mesh = one[0]
		m.material_override = one[1]
		m.layers = 2
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hold.add_child(m)
		m.transform = to
	wire.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED


## Rocks and walls that the original leaves open to walk through, mostly where it has an unseen wall in front. They stop people here,
## unless somebody has to stand or start in them.
func firm(m: MeshInstance3D, what: String) -> bool:
	if not ["rock", "stone", "temple", "pyramidewall", "block", "mayastairs", "fence", "cable_base", "bridge_base", "alarm_console"].any(func(k): return what.contains(k)) or what.contains("grid"):
		return false
	if known_places.is_empty():
		for a in actors.values():
			if a["class"] in ["PathNode", "PlayerStart", "SGUseTrigger", "Trigger", "SGPathNode"] and a["properties"].has("Location"):
				known_places.append(place(a["properties"]["Location"]))
	var box := (m.global_transform * m.get_aabb()).grow(0.3)
	for p in known_places:
		if box.has_point(p):
			return false
	return true


func faces(m: MeshInstance3D, by: Transform3D) -> PackedVector3Array:
	var out := m.mesh.get_faces()
	for i in out.size():
		out[i] = by * out[i]
	if by.basis.determinant() < 0:                             # a mirrored piece; its floor would face down
		for i in range(0, out.size() - 2, 3):
			var x := out[i]
			out[i] = out[i + 1]
			out[i + 1] = x
	return out


## What the walls are made of, for shots and steps: the triangle at which each piece begins, and its kind.
var stuff_from := PackedInt32Array()
var stuff_kind := PackedStringArray()
var ground_body: StaticBody3D


const WORDS := {"metal": ["metal", "steel", "pipe", "lite", "console", "cable", "drill", "canon", "light", "monitor", "computer", "grate", "hummer", "wep_", "semek"],
	"glass": ["crystal", "glass"], "wood": ["plant", "leaf", "tree", "palm", "wood"], "earth": ["grass", "mud", "dirt", "sand"]}


func kind_of(picture: String) -> String:
	var low := picture.to_lower()
	var r: Array = looks.scans.rule(picture)
	if r:
		match r[0]:
			"green_metal_rust", "rusty_painted_metal": return "metal"
			"forrest_ground_01", "brown_mud_leaves_01": return "earth"
			"palm_bark": return "wood"
			"stretch_poplin": return "cloth"
	for k in WORDS:
		for word in WORDS[k]:
			if low.contains(word):
				return k
	return "stone"


func note_stuff(first: int, m: MeshInstance3D, kind := "") -> void:
	for i in m.mesh.get_surface_count():
		var old := m.mesh.surface_get_material(i)
		stuff_from.append(first)
		stuff_kind.append(kind if kind else kind_of(String(old.get_meta("picture", "")) if old else ""))
		var n: int = m.mesh.surface_get_array_index_len(i)
		first += (n if n > 0 else m.mesh.surface_get_array_len(i)) / 3


func stuff_at(hit: Dictionary) -> String:
	var what: Object = hit.get("collider")
	if what == ground_body and hit.get("face_index", -1) >= 0 and not stuff_from.is_empty():
		return stuff_kind[maxi(stuff_from.bsearch(hit["face_index"], false) - 1, 0)]
	return what.get_meta("stuff", "stone") if what else "stone"


func solid(points: PackedVector3Array) -> CollisionShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(points)
	shape.backface_collision = true
	var c := CollisionShape3D.new()
	c.shape = shape
	return c


func build_level() -> void:
	for t in more["terrain"]:
		looks.need(t["layers"].map(func(l): return l["picture"]))
	var level := load_scene(content.path_join(MAP + "/level.gltf"))
	region = NavigationRegion3D.new()
	add_child(region)
	add_child(level)
	var ground := StaticBody3D.new()
	region.add_child(ground)
	ground_body = ground
	var points := PackedVector3Array()
	var terrain := {}
	for t in more["terrain"]:
		terrain[t["name"]] = t
	plants = Node3D.new()
	plants.set_script(load("res://plants.gd"))
	plants.main = self
	plants.scans = looks.scans
	add_child(plants)
	var finer := {}                                          # the ground as tools/ground.py has made it: what is drawn, and what is walked on
	if looks.scans.survey(content.path_join(MAP + "/ground.bin")) and not OS.has_environment("SG1_PLAIN"):
		var net := load_scene(content.path_join(MAP + "/ground.glb"))
		add_child(net)
		for m in meshes(net):
			finer.get_or_add(String(m.name).get_slice("__", 0), []).append(m)
	var palms := []
	var eye := Vector3(more["eye"][0], more["eye"][1], more["eye"][2]) if more.get("eye") else Vector3.ZERO
	var goal_part := 0.55
	var low := INF
	await step(0.55)
	for m in meshes(level):
		if Time.get_ticks_msec() - last_seen > 24:
			await step(goal_part)
			goal_part = minf(goal_part + 0.004, 0.63)
		var name_ := String(m.name)
		if name_ == "Sky" or name_ in more["sky"]:
			for i in m.mesh.get_surface_count():
				m.set_surface_override_material(i, looks.sky(m.mesh.surface_get_material(i), eye, mist if mist != Color.BLACK else surround.background_color.srgb_to_linear(), m.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)
			continue
		low = minf(low, (m.global_transform * m.get_aabb()).position.y)
		if terrain.has(name_):
			var skin: Material = looks.ground(terrain[name_], content.path_join(MAP + "/textures"))
			m.set_surface_override_material(0, skin)
			note_stuff(points.size() / 3, m, "earth")
			for f in finer.get(name_, []):
				if String(f.name).ends_with("__walk"):
					points.append_array(faces(f, f.global_transform))
					f.queue_free()
				else:
					f.set_surface_override_material(0, skin)
					m.hide()
			if m.visible:
				points.append_array(faces(m, m.global_transform))
			if looks.scans.here():
				plants.terrain(m, terrain[name_], content.path_join(MAP + "/textures"))
			continue
		var baked: bool = (m.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0
		for i in m.mesh.get_surface_count():
			var moves_: bool = actors.get(name_, {}).get("class") == "Mover"
			if moves_ and m.mesh.get_surface_count() == 1 and m.mesh.surface_get_material(i) and m.mesh.surface_get_material(i).resource_name == "none":
				m.set_surface_override_material(i, looks.bronze())      # what is to be found in the tent has no picture of its own, and was not drawn at all
			else:
				m.set_surface_override_material(i, dressed(m.mesh.surface_get_material(i), baked, moves_))
			var picture: String = m.mesh.surface_get_material(i).get_meta("picture", "") if m.mesh.surface_get_material(i) else ""
			if looks.scans.here():
				plants.piece(m, i, picture)
				if picture.contains("M02_tree_palm"):
					palms.append([m, i, looks.scans.wall(looks.scans.rule(picture), looks.textures[picture + "_c"], looks.textures[picture + "_n"], baked, false)])
				elif picture.contains("M02_deco_plant"):
					cards.append(m)
		var a: Dictionary = actors.get(name_, {})
		var p: Dictionary = a.get("properties", {})
		if p.get("CullDistance", 0.0) > 0:
			var wide := (m.global_transform * m.get_aabb()).size.length() * 0.5     # the range counts to its middle: a floor would vanish under one's feet
			m.visibility_range_end = maxf(p["CullDistance"] / 100.0 * 1.6 + wide, wide * 8.0 if wide > 6.0 else 0.0)
			m.visibility_range_end_margin = 4.0
		var model := animated(p) if later_map else ""
		var blocks: bool = p.get("bCollideActors", true) and p.get("bBlockActors", true) and p.get("bBlockPlayers", true)
		if not blocks and not name_ in more["hidden"] and firm(m, String(p.get("StaticMesh", "")).to_lower()):
			blocks = true
			made_firm += 1
		if model:                                                 # it stops people like its own shape, not like the one it does not show
			blocks = false
		if a.get("class") in ["Mover", "SGC_SecurityDoor", "PuzzleMover", "SGC_DestructibleSecurityDoor"]:
			var body := AnimatableBody3D.new()
			body.sync_to_physics = false
			body.set_meta("name", "%s %s" % [name_, p.get("Tag", "")])      # for the tests: what was in the way
			body.set_meta("stuff", kind_of(String(m.mesh.surface_get_material(0).get_meta("picture", "")) if m.mesh.surface_get_material(0) else ""))
			add_child(body)
			body.global_position = m.global_position
			body.add_child(solid(faces(m, Transform3D(m.global_basis, Vector3.ZERO))))
			if p.get("Tag", "") == "M13c_Break_Through_Door":    # one could jump through between these crystals, past the whole scene behind
				var full := ConvexPolygonShape3D.new()
				full.points = faces(m, Transform3D(m.global_basis, Vector3.ZERO))
				body.add_child(CollisionShape3D.new())
				body.get_child(-1).shape = full
			if p.get("bHoldsPeople", false) or String(p.get("StaticMesh", "")).containsn("depot_fence_short"):      # a grille: shots go between its bars, people do not
				var held := AnimatableBody3D.new()
				held.sync_to_physics = false
				held.collision_layer = 8                       # as the invisible walls
				held.collision_mask = 0
				var plate := ConvexPolygonShape3D.new()
				plate.points = faces(m, Transform3D(m.global_basis, Vector3.ZERO))
				held.add_child(CollisionShape3D.new())
				held.get_child(0).shape = plate
				body.add_child(held)
			if later_map and String(p.get("BumpEvent", "None")) != "None":      # who runs into it sets it off: the grate at the end of an air duct
				var feel := Area3D.new()
				var box := CollisionShape3D.new()
				var size: AABB = (Transform3D(m.global_basis, Vector3.ZERO) * m.get_aabb()).grow(0.2)
				box.shape = BoxShape3D.new()
				box.shape.size = size.size
				box.position = size.get_center()
				feel.collision_mask = 0xFFFF
				feel.add_child(box)
				body.add_child(feel)
				feel.body_entered.connect(func(who: Node) -> void:
					if who is CharacterBody3D and not feel.has_meta("done") and mission and (who == player or int(p.get("BumpType", 0)) > 0):
						feel.set_meta("done", true)
						mission.fire(p["BumpEvent"]))
			m.reparent(body)
			nodes[name_] = [m, body]
			if name_ in more["hidden"]:                      # what carries a weapon or a pan to its place was never to be seen
				shown(name_, false)
			if String(p.get("InitialState", "")) == "RotatingMover":
				for_later.append(spin.bind(body, p))
			movers.get_or_add(String(p.get("Tag", "")).to_lower(), []).append({"tag": String(p.get("Tag", "")).to_lower(), "keys": keys_of(p), "also": p.get("Event", "") if later_map else "", "delay": p.get("DelayTime", 0.0), "opening": p.get("OpeningEvent", ""), "closing": p.get("ClosingEvent", ""), "closed": p.get("ClosedEvent", ""), "name": name_, "body": body, "home": body.position, "by": place(p.get("KeyPos[1]", [0, 0, 0])),
				"turn": (turned(plus(p.get("Rotation", [0, 0, 0]), p.get("KeyRot[1]", [0, 0, 0]))) * turned(p.get("Rotation", [0, 0, 0])).inverse()).get_rotation_quaternion(), "time": maxf(p.get("MoveTime", 1.0), 0.05), "open": false, "how": p.get("InitialState", "TriggerToggle" if a["class"] in ["SGC_SecurityDoor", "SGC_DestructibleSecurityDoor", "PuzzleMover"] else ""), "once": p.get("bTriggerOnceOnly", false), "on": String(p.get("AttachTag", "")).to_lower() if p.get("bHardAttach", false) else "", "stay": p.get("StayOpenTime", 4.0),
				"sound": Mission.object(p.get("MoveAmbientSound")).get_extension().to_lower(), "event": p.get("OpenedEvent", ""), "end": Mission.object(p.get("OpenedSound")).get_extension().to_lower()})
		elif p.get("Tag", "StaticMeshActor") != "StaticMeshActor" or name_ in more["hidden"]:      # a script may take it away
			var body := StaticBody3D.new()
			body.set_meta("stuff", kind_of(String(m.mesh.surface_get_material(0).get_meta("picture", "")) if m.mesh.surface_get_material(0) else ""))
			add_child(body)
			if blocks:
				body.add_child(solid(faces(m, m.global_transform)))
			nodes[name_] = [m, body]
			if name_ in more["hidden"]:
				shown(name_, false)
		elif blocks:
			note_stuff(points.size() / 3, m)
			points.append_array(faces(m, m.global_transform))
		if model:
			in_place_of(m, p, model)
	for tag in movers:                                       # one thing rides on another: the boards on their rails
		for x in movers[tag]:
			if later_map:
				x["on"] = String(actors[x["name"]]["properties"].get("AttachTag", "")).to_lower()
			if x["on"] and movers.has(x["on"]):
				x["body"].reparent(movers[x["on"]][0]["body"])
				x["home"] = x["body"].position
			if actors[x["name"]]["properties"].get("bDamageTriggered", false):
				x["body"].set_meta("board", x)
			if x["how"] == "ConstantLoop":
				for_later.append(loop.bind(x))
	await step(0.63)
	ground.add_child(solid(points))
	await step(0.64)
	rocks(level)
	await step(0.65)
	edges(level)
	await step(0.66)
	plants.palms(palms)
	if looks.shaders.has("outside"):                         # that sky has no floor: a ball round all of it
		var far := MeshInstance3D.new()
		far.mesh = SphereMesh.new()
		far.mesh.radius = 900.0
		far.mesh.height = 1800.0
		far.material_override = looks.shaders["outside"]
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.add_child(far)
		far.global_position = Vector3(10, 0, -210)
	for a in actors.values():
		if a["class"] == "Gate" and level.has_node(NodePath(a["name"] + "_Gate_Body")):
			var g := Node3D.new()
			g.set_script(load("res://gate.gd"))
			g.main = self
			add_child(g)
			g.global_transform = level.get_node(NodePath(a["name"] + "_Gate_Body")).global_transform
			g.symbols = level.get_node_or_null(NodePath(a["name"] + "_Gate_Symbol_Ring"))
			gates[a["name"]] = g
	bottom = low - 6.0
	var walls := StaticBody3D.new()                          # what stops people, but neither shots nor sight
	walls.collision_layer = 8
	region.add_child(walls)
	var only := actors.values().filter(func(a): return a["class"] == "BlockingVolume") if later_map else []      # the disc's list has them in the same order
	for n in more["blocks"].size():
		var b: Array = more["blocks"][n]
		var list := PackedVector3Array()
		for i in range(0, b.size() - 2, 3):
			list.append(Vector3(b[i], b[i + 1], b[i + 2]))
		if list.size() > 2:
			var held := held_by(only[n]["properties"]) if only.size() == more["blocks"].size() else 8
			if held == 8:
				walls.add_child(solid(list))
			elif held:
				var some := StaticBody3D.new()
				some.collision_layer = held
				region.add_child(some)
				some.add_child(solid(list))
	var nav := NavigationMesh.new()
	var cell := 0.2 if waves else 0.225
	var kept := content.path_join(MAP + "/walk4.res")
	var made := FileAccess.get_modified_time(content.path_join(MAP + "/level.bin"))
	if FileAccess.file_exists(content.path_join(MAP + "/ground.glb")):      # another ground, other ways
		made = maxi(made, FileAccess.get_modified_time(content.path_join(MAP + "/ground.glb")))
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, cell)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, 0.2)
	if FileAccess.file_exists(kept) and (Where.shipped or FileAccess.get_modified_time(kept) >= made):
		nav = ResourceLoader.load(kept, "", ResourceLoader.CACHE_MODE_IGNORE)
		region.navigation_mesh = nav
	if nav.get_polygon_count() == 0:
		var since := Time.get_ticks_msec()
		nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nav.geometry_collision_mask = 1 | 8 | HOLDS_PLAYER
		nav.cell_size = cell
		nav.edge_max_error = 1.0
		nav.cell_height = 0.2
		nav.agent_radius = 0.4 if waves else 0.45
		nav.agent_height = 1.8
		nav.agent_max_climb = 0.4 if waves else 0.6
		nav.agent_max_slope = 48.0
		region.navigation_mesh = nav
		var all := AABB(points[0], Vector3.ZERO) if points else AABB()
		for i in range(0, points.size(), 7):
			all = all.expand(points[i])
		if all.size.x * all.size.z > 700.0 * 700.0:              # the engine refuses very wide land or falls over it: only where the map's own places are, with room around them
			var used := AABB()
			for x in actors.values():
				if x["class"] in ["PathNode", "PlayerStart", "Trigger", "SGUseTrigger", "SGPathNode", "IntelligentSpawner", "TriggeredScript"] and x["properties"].has("Location"):
					var at := place(x["properties"]["Location"])
					used = used.expand(at) if used.size else AABB(at, Vector3.ONE * 0.1)
			nav.filter_baking_aabb = used.grow(ROOM_AROUND.get(MAP, 45.0))
		for wide in [cell, 0.3, 0.45]:                            # very broken land gives nothing on a fine grid: then a coarser one
			nav.cell_size = wide
			region.navigation_mesh = nav
			region.bake_navigation_mesh(false)
			if nav.get_polygon_count() > 0:
				break
			print("no walkways with cells of %.3f m" % wide)
		if nav.get_polygon_count() > 0:
			ResourceSaver.save(nav, kept)
		print("walkways made in %.1f s" % ((Time.get_ticks_msec() - since) / 1000.0))
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, nav.cell_size)
	print("made firm: %d things one could walk through" % made_firm)
	print("collision triangles %d, walkable polygons %d, movers %d" % [points.size() / 3, nav.get_polygon_count(), movers.size()])


## How far the walkways reach beyond the outermost place of a very wide map, where 45 m are too few: the road to the last gate of the beta site swings out further.
const ROOM_AROUND := {"M16G": 90.0}


## Whom an invisible wall holds up. Many of the original's are only for some: those that keep the Jaffa in their hall let the player pass, and
## one for O'Neill as somebody of the team is none for the player where the map was written for another.
const HOLDS_PLAYER := 1024
const HOLDS_TEAM := 128
const HOLDS_FOES := 256
const HOLDS_CARS := 512
func held_by(p: Dictionary) -> int:
	if not p.get("bClassBlocker", false):
		return 8
	var out := 0
	for x in p.get("BlockedClasses", []):
		var kind_ := Mission.object(x).get_extension().to_lower()
		if kind_ in ["pawn", "stargatepawn"]:
			return 8
		if kind_ in ["sg1pawn", mission.hero()]:
			out |= HOLDS_PLAYER
		if kind_ == "sg1pawn" or kind_ in ["oneill", "carter", "jackson", "tealc"] and kind_ != mission.hero():
			out |= HOLDS_TEAM
		elif kind_ in ["hummvee", "apc"]:
			out |= HOLDS_CARS
		elif kind_ != mission.hero():
			out |= HOLDS_FOES
	return out


## Places the map closes for a while, by a fire or a bridge that is up: a piece of the walkways of its own, off until the map opens it.
func close_paths() -> void:
	var nav: NavigationMesh = region.navigation_mesh
	for a in actors.values():
		var at: Vector3
		var heights := [0.0]
		var fence: bool = a["class"] == "ForceField" and nodes.has(a["name"])      # the way ends at a force field too, until it is off
		if fence:
			var box: AABB = nodes[a["name"]][0].global_transform * nodes[a["name"]][0].get_aabb()
			if box.size.y < 0.8:                                    # one that lies flat
				continue
			at = Vector3(box.get_center().x, box.position.y + 0.3, box.get_center().z)
			heights = range(ceili(box.size.y / 0.8)).map(func(n): return n * 0.8)      # some reach far into the ground: the walkway crosses it somewhere
		elif a["class"] != "BlockedPath" or not a["properties"].has("Location") or not a["properties"].get("bBlocked", true):
			continue
		else:
			at = place(a["properties"]["Location"]) + Vector3.DOWN * 0.9
		var corners := nav.get_vertices()
		var apart := NavigationMesh.new()
		var rest := []
		apart.vertices = corners
		for i in nav.get_polygon_count():
			var poly := nav.get_polygon(i)
			var near := INF
			for n in range(1, poly.size() - 1):
				var on := closest_on(at, corners[poly[0]], corners[poly[n]], corners[poly[n + 1]])
				for h in heights if fence and Vector2(on.x - at.x, on.z - at.z).length() < 0.9 else [0.0]:
					near = minf(near, on.distance_to(at + Vector3.UP * h))
			if near < (0.9 if fence else 1.2):
				apart.add_polygon(poly)
			else:
				rest.append(poly)
		if apart.get_polygon_count() == 0:
			continue
		if fence:                                                # only a strip under the field: the pieces of a hall may reach from wall to wall
			var node: Node3D = nodes[a["name"]][0]
			var size: Vector3 = node.get_aabb().size * node.global_basis.get_scale()
			var across: Vector3 = node.global_basis[size.min_axis_index()]
			across = Vector3(across.x, 0, across.z).normalized()
			if across:
				var strip := NavigationMesh.new()
				var sides := NavigationMesh.new()
				for i in apart.get_polygon_count():
					var points := PackedVector3Array()
					for n in apart.get_polygon(i):
						points.append(corners[n])
					var middle := across.dot(at)
					add_piece(sides, cut_piece(points, across, middle + 0.5))
					add_piece(sides, cut_piece(points, -across, -middle + 0.5))
					add_piece(strip, cut_piece(cut_piece(points, across, middle - 0.5), -across, -middle - 0.5))
				if strip.get_polygon_count() == 0:
					continue
				apart = strip
				if sides.get_polygon_count():
					sides.cell_size = nav.cell_size
					sides.cell_height = nav.cell_height
					var beside := NavigationRegion3D.new()
					beside.navigation_mesh = sides
					add_child(beside)
		nav = nav.duplicate()                                    # the kept file stays whole
		nav.clear_polygons()
		for poly in rest:
			nav.add_polygon(poly)
		apart.cell_size = nav.cell_size
		apart.cell_height = nav.cell_height
		var own := NavigationRegion3D.new()
		own.navigation_mesh = apart
		own.enabled = fence and not mission.state.get(a["name"], {}).get("on", true)
		add_child(own)
		blocked[a["name"]] = own
		region.navigation_mesh = nav
		print("closed for now: %d pieces of the walkways at %s" % [apart.get_polygon_count(), a["name"]])


## The part of a flat piece that lies further along a direction than so many metres.
static func cut_piece(points: PackedVector3Array, along: Vector3, from: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var da := along.dot(a) - from
		var db := along.dot(b) - from
		if da >= 0.0:
			out.append(a)
		if da * db < 0.0:
			out.append(a.lerp(b, da / (da - db)))
	return out if out.size() > 2 else PackedVector3Array()


static func add_piece(nav: NavigationMesh, points: PackedVector3Array) -> void:
	if points.is_empty():
		return
	var all := nav.vertices
	var poly := PackedInt32Array()
	for p in points:
		var n := all.find(p)
		if n < 0:
			n = all.size()
			all.append(p)
		poly.append(n)
	nav.vertices = all
	nav.add_polygon(poly)


func closest_on(at: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var flat := Plane(a, b, c)
	var on := flat.project(at)
	if Geometry3D.ray_intersects_triangle(on + flat.normal * 0.5, -flat.normal, a, b, c) != null:
		return on
	var best := a
	for e in [[a, b], [b, c], [c, a]]:
		var p := Geometry3D.get_closest_point_to_segment(at, e[0], e[1])
		if p.distance_to(at) < best.distance_to(at):
			best = p
	return best


## Where the walkways made here do not meet, the links between the map's own path points join them.
func bridge() -> void:
	var file := content.path_join(MAP + "/links.json")
	var links := []
	if FileAccess.file_exists(file) and (Where.shipped or FileAccess.get_modified_time(file) >= FileAccess.get_modified_time(content.path_join(MAP + "/walk4.res"))):
		links = JSON.parse_string(FileAccess.get_file_as_string(file))
	else:
		var map := get_world_3d().navigation_map
		var ground := {}
		var loose := {}
		var ask := NavigationPathQueryParameters3D.new()
		ask.map = map
		ask.path_search_max_polygons = 1500 if later_map else 400
		var out := NavigationPathQueryResult3D.new()
		for a in actors.values():
			if a["class"] != "ReachSpec" or int(a["properties"].get("reachFlags", 0)) & 256:
				continue
			var ends := []
			for end in ["Start", "End"]:
				var n := Mission.object(a["properties"].get(end))
				if actors.has(n) and actors[n]["properties"].has("Location"):
					if not ground.has(n):
						var foot := place(actors[n]["properties"]["Location"]) + Vector3.DOWN * 0.9
						var at := NavigationServer3D.map_get_closest_point(map, foot)
						ground[n] = at if at.distance_to(foot) < 2.5 else null
					if ground[n] != null:
						ends.append(ground[n])
				if later_map and ends.size() == (1 if end == "End" else 0) and n:      # a lift or a bridge that is not there yet: one goes over it
					loose.get_or_add(n, [[], []])[0 if end == "End" else 1].append([ends[0] if ends else null, Mission.object(a["properties"].get("Start" if end == "End" else "End"))])
			if ends.size() < 2:
				continue
			ask.start_position = ends[0]
			ask.target_position = ends[1]
			NavigationServer3D.query_path(ask, out)
			if out.path.is_empty() or out.path[-1].distance_to(ends[1]) > 0.6:
				links.append([ends[0].x, ends[0].y, ends[0].z, ends[1].x, ends[1].y, ends[1].z])
		for turn in 3:                                          # from one such place on to the next
			for n in loose:
				for from in loose[n][0].filter(func(e): return e[0] != null):
					for to in loose[n][1]:
						if loose.has(to[1]) and not loose[to[1]][0].any(func(e): return e[0] == from[0]) and loose[to[1]][0].size() < 12:
							loose[to[1]][0].append(from)
		for n in loose:
			for to in actors.values():
				if to["class"] != "ReachSpec" or Mission.object(to["properties"].get("Start")) != n:
					continue
				var there: Variant = ground.get(Mission.object(to["properties"].get("End")))
				for from in loose[n][0]:
					if there != null and from[0] != null and from[0].distance_to(there) > 1.0:
						ask.start_position = from[0]
						ask.target_position = there
						NavigationServer3D.query_path(ask, out)
						if out.path.is_empty() or out.path[-1].distance_to(there) > 0.6:
							links.append([from[0].x, from[0].y, from[0].z, there.x, there.y, there.z])
		if links:
			var f := FileAccess.open(file, FileAccess.WRITE)
			f.store_string(JSON.stringify(links))
	for l in links:
		var link := NavigationLink3D.new()
		link.bidirectional = later_map and absf(l[1] - l[4]) < 0.8      # over a doorstep one can go back as well (the consoles of mission 15)
		link.start_position = Vector3(l[0], l[1], l[2])
		link.end_position = Vector3(l[3], l[4], l[5])
		add_child(link)
	print("walkways joined by %d links of the map" % links.size())


func shown(name_: String, on: bool) -> void:
	var n: Array = nodes[name_]
	n[0].visible = on
	n[1].collision_layer = 1 if on else 0


## Some things of the later maps are drawn as an animated model (DrawType 2): ships that a mover carries across the sky, the dialling device, a car.
## They still name a shape from before, a crate or a rock, which the original never showed.
const ANIMATED := {"veh_teltak": "teltak", "veh_deathglider": "glider", "veh_alkesh": "alkesh", "veh_semektet": "semektet", "veh_hummer": "hummer", "dhd": "dhd", "m21_crystal": "crystal"}
func animated(p: Dictionary) -> String:
	if int(p.get("DrawType", 8)) != 2:
		return ""
	var mesh := Mission.object(p.get("Mesh")).to_lower()
	for w in ANIMATED:
		if mesh.contains(w):
			return ANIMATED[w] if FileAccess.file_exists(file_of(ANIMATED[w])) else ""
	return ""


func in_place_of(m: MeshInstance3D, p: Dictionary, file: String) -> void:
	m.mesh = ArrayMesh.new()
	m.visibility_range_end = 0.0
	var n := copy_of(file)
	m.add_child(n)
	n.rotation.y = -PI / 2
	if m.get_parent() is AnimatableBody3D:                    # one may stand before a landed ship
		var ship: Node3D = m.get_parent()
		for x in ship.get_children():
			if x is CollisionShape3D:
				x.free()
		for x in meshes(n):
			if x.mesh:
				ship.add_child(solid(faces(x, ship.global_transform.affine_inverse() * x.global_transform)))
		return
	var body := StaticBody3D.new()
	body.set_meta("stuff", "metal")
	(region if region else self).add_child(body)
	for x in meshes(n):
		if x.mesh:
			body.add_child(solid(faces(x, x.global_transform)))


## Whether this is Thor's ship or the silent one: the maps of our own (tools/thors_ship.py, silent_ship.py), which alone say how dark they are between their lamps.
var aboard := false
func surroundings() -> void:
	aboard = more.has("ambient")
	var e := surround
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.025, 0.03)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.7, 0.85)
	e.ambient_light_energy = 0.3
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.12
	e.adjustment_saturation = 1.18
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.4
	e.ssao_radius = 0.9
	e.ssao_intensity = 2.2
	e.ssao_light_affect = 0.25
	e.ssil_radius = 4.0
	e.ssil_intensity = 0.9
	e.ssr_max_steps = 48
	e.ssr_fade_in = 0.15
	e.ssr_fade_out = 2.0
	e.volumetric_fog_density = 0.012
	e.volumetric_fog_albedo = Color(0.75, 0.82, 0.9)
	e.volumetric_fog_length = 40.0
	e.volumetric_fog_ambient_inject = 0.15
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)
	if not waves:
		daylight(e)
	for a in actors.values():
		var p: Dictionary = a["properties"]
		if a["class"] == "Light" and p.get("LightBrightness", 64.0) > 0:
			# The map keeps its baked light. Each lamp is there twice: full for who walks in it, and weak for the walls, which gives them shine and moving shadows.
			for who in [2, 1]:
				# In the base most lamps are cones that point down (effect 12) and many are tiny; as balls of light they would shine through walls and drown it.
				var inside_: bool = MAP == "M00"
				var cone: bool = inside_ and p.get("LightEffect", 0) == 12
				if inside_ and who == 1 and not cone and p.get("LightRadius", 64.0) <= 40.0:
					continue                                      # a few centimetres from a wall: a white spot on it. The painted light has it already.
				var l: Light3D = SpotLight3D.new() if cone else OmniLight3D.new()
				l.light_cull_mask = who
				l.light_color = Color.from_hsv(p.get("LightHue", 0) / 255.0, 1.0 - p.get("LightSaturation", 255) / 255.0, 1.0)
				l.light_energy = p.get("LightBrightness", 64.0) / 100.0 * ((0.18 if who == 2 else 0.12) if inside_ else 1.05 if who == 2 else 0.65)
				l.light_specular = 0.5 if who == 2 else 0.35
				l.light_size = 0.15
				var reach := clampf(p.get("LightRadius", 64.0) * 0.25, 1.5 if inside_ else 4.0, 16.0 if inside_ else 60.0)
				l.light_volumetric_fog_energy = 0.0 if who == 2 else 0.15 if inside_ else 0.4
				if inside_:                                      # a small bright one close to a wall is a white spot otherwise
					l.light_energy *= clampf(reach / 7.0, 0.08, 1.0)
					l.light_specular = 0.1
				if aboard:                                       # nobody sees these lamps hang there: they leave no spot on lacquer, and a wall beside one is hardly brighter than the next
					l.light_specular = 0.25 if who == 2 else 0.0
					l.omni_attenuation = 0.8 if who == 2 else 0.4
					l.light_energy *= 0.85 if who == 2 else 0.8
					l.light_color = l.light_color.lerp(Color.WHITE, 0.5) if p.get("LightHue", 0) > 235 else l.light_color      # those of the corridors made everything lilac
					if who == 1:
						reach *= 1.3
				if cone:
					l.spot_range = reach
					l.spot_angle = clampf(rad_to_deg(acos(clampf(1.0 - p.get("LightCone", 128) / 256.0, 0.0, 1.0))), 38.0, 75.0)
					l.spot_angle_attenuation = float(OS.get_environment("SG1_SOFT")) if OS.has_environment("SG1_SOFT") else 3.0
					l.transform = Mission.aim(Vector3.ZERO, p.get("Rotation", [0, 0, 0]))
				else:
					l.omni_range = reach
				l.shadow_bias = 0.06
				l.distance_fade_enabled = not waves
				l.distance_fade_begin = 28.0 if inside_ else 45.0 + reach
				l.distance_fade_length = 12.0
				l.position = place(p["Location"])
				add_child(l)
				if who == 1:
					lamps.append(l)
		elif a["class"] == "TriggerLight":
			var l := OmniLight3D.new()
			l.light_color = Color.from_hsv(p.get("LightHue", 0) / 255.0, 1.0 - p.get("LightSaturation", 255) / 255.0, 1.0)
			l.light_energy = p.get("LightBrightness", 64.0) / 100.0
			l.omni_range = clampf(p.get("LightRadius", 64.0) * 0.25, 4.0, 60.0)
			l.position = place(p["Location"])
			l.hide()
			add_child(l)
			switched[a["name"]] = l
		elif a["class"] == "FluidSurfaceInfo":
			var water := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(p.get("FluidXSize", 48), p.get("FluidYSize", 48)) * p.get("FluidGridSpacing", 24.0) / 100.0
			plane.material = looks.water()
			water.mesh = plane
			water.position = place(p["Location"])
			add_child(water)


## Draws the finer stones of tools/rocks.py in place of the map's own, which stay for walking and shooting.
func rocks(level: Node) -> void:
	var file := content.path_join(MAP + "/rocks.glb")
	if OS.has_environment("SG1_PLAIN") or not FileAccess.file_exists(file):
		return
	var olds := {}
	for m in meshes(level):
		olds[String(m.name)] = m
	var fine := load_scene(file)
	if fine == null:
		return
	add_child(fine)
	var gone_: Material = null
	var count := 0
	for m in meshes(fine):
		var parts := String(m.name).rsplit("__", true, 1)
		var old: MeshInstance3D = olds.get(parts[0]) if parts.size() == 2 else null
		if old == null:
			m.hide()
			continue
		var i := parts[1].to_int()
		var skin := old.get_surface_override_material(i)
		if not m.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV and looks.scans.here() and skin is ShaderMaterial and skin.get_shader_parameter("picture"):      # from tools/boulders.py
			skin = looks.scans.boulder(skin.get_shader_parameter("picture"))
		m.set_surface_override_material(0, skin)
		m.visibility_range_end = old.visibility_range_end
		m.visibility_range_end_margin = old.visibility_range_end_margin
		if old.mesh.get_surface_count() == 1:
			old.hide()
		else:
			if gone_ == null:
				var nothing := StandardMaterial3D.new()
				nothing.resource_name = "none"
				gone_ = looks.dress(nothing, false)
			old.set_surface_override_material(i, gone_)
		count += 1
	if OS.has_environment("SG1_TEST"):
		print("finer stones: %d" % count)


## What people have made, with rounded edges (tools/edges.py). It only takes the place of the shape: whatever moves, hides or lights it goes on.
func edges(level: Node) -> void:
	var file := content.path_join(MAP + "/edges.glb")
	if OS.has_environment("SG1_PLAIN") or OS.has_environment("SG1_SHARP") or not FileAccess.file_exists(file):
		return
	var olds := {}
	for m in meshes(self):
		olds[String(m.name)] = m
	var fine := load_scene(file)
	if fine == null:
		return
	var count := 0
	for m in meshes(fine):
		var old: MeshInstance3D = olds.get(String(m.name))
		if old == null or old.mesh == null or old.mesh.get_surface_count() != m.mesh.get_surface_count():
			continue
		var looks_: Array = range(old.mesh.get_surface_count()).map(func(i): return old.get_active_material(i))
		old.mesh = m.mesh
		for i in looks_.size():
			old.set_surface_override_material(i, looks_[i])
		count += 1
	fine.free()
	if OS.has_environment("SG1_TEST"):
		print("rounded edges: %d of %d" % [count, olds.size()])


## Out of doors: the sun, the sky's light on people, and the haze the map asks for.
func daylight(e: Environment) -> void:
	for a in actors.values():
		var p: Dictionary = a["properties"]
		if a["class"] == "ZoneInfo" and p.get("bDistanceFog", false) and not e.fog_enabled:
			var c: Array = p.get("DistanceFogColor", [128, 128, 128, 0])
			e.fog_enabled = true
			e.fog_mode = Environment.FOG_MODE_DEPTH
			e.fog_light_color = Color8(int(c[0]), int(c[1]), int(c[2]))
			e.fog_light_energy = 0.4                              # the exposure doubles it, and far palms stood pale before the black sky
			e.fog_density = 1.0
			e.fog_depth_begin = maxf(p.get("DistanceFogStart", 0.0) / 100.0, 0.0)
			e.fog_depth_end = p.get("DistanceFogEnd", 28000.0) / 100.0
			e.fog_depth_curve = 1.0
			e.fog_sky_affect = 0.0
			e.background_color = e.fog_light_color
		elif a["class"] == "Sunlight":
			for who in [1]:                                      # one for people and the ground alike: a second one would draw all its shadows again
				var sun := DirectionalLight3D.new()
				sun.light_cull_mask = 3
				sun.light_color = Color.from_hsv(p.get("LightHue", 0) / 255.0, 0.35 * (1.0 - p.get("LightSaturation", 255) / 255.0), 1.0)
				sun.light_energy = 0.95
				sun.light_specular = 0.7
				sun.light_angular_distance = 0.6
				sun.shadow_enabled = true
				sun.directional_shadow_max_distance = 90.0
				sun.light_volumetric_fog_energy = 0.18      # more, and far treetops stand white before the black sky
				mist = sun.light_color.srgb_to_linear() * float(OS.get_environment("SG1_MIST") if OS.has_environment("SG1_MIST") else "0.05")
				add_child(sun)
				sun.global_transform = Mission.aim(Vector3.ZERO, p.get("Rotation", [-16384, 0, 0]))
				suns.append(sun)
	e.ambient_light_energy = 0.55
	if more.get("ambient"):                                  # a map of our own says how dark it is between its lamps
		e.ambient_light_color = Color(more["ambient"][0], more["ambient"][1], more["ambient"][2])
		e.ambient_light_energy = more["ambient"][3]
		if aboard:
			e.ambient_light_color = Color(0.72, 0.75, 0.80)       # grey, not the lilac that the map asks for, and half of it
			e.ambient_light_energy = 0.34
	if MAP == "M00":                                         # a lit base: lamps everywhere, and light coloured walls between them
		e.ambient_light_color = Color(0.8, 0.8, 0.78)
		e.ambient_light_energy = 0.75
	e.volumetric_fog_density = 0.007
	e.volumetric_fog_anisotropy = 0.55
	e.volumetric_fog_length = 70.0


func apply() -> void:
	var v: Dictionary = options.values
	var testing := OS.has_environment("SG1_TEST")
	var all := OS.get_environment("SG1_QUALITY").to_int() if OS.has_environment("SG1_QUALITY") else -1
	var q := {}
	q.merge(SHADOWS[all if all >= 0 else v["shadows"]])
	q.merge(LIGHTING[all if all >= 0 else v["lighting"]])
	q.merge(FOLIAGE[all if all >= 0 else v["foliage"]])
	level_now = q
	if begun and plants:
		plants.level(q)
	surround.ssao_enabled = q["ao"]
	surround.ssil_enabled = q["bounce"]
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM if q["mirror"] else RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 4, 50.0, 300.0)
	surround.ssr_enabled = q["mirror"]
	surround.volumetric_fog_enabled = q["fog"]
	surround.tonemap_exposure = 1.85 * v["bright"]
	RenderingServer.global_shader_parameter_set("baked_light", 1.45 if MAP == "M00" else 0.66)
	var view := get_viewport()
	view.positional_shadow_atlas_size = q["shadow"]
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	fx.dust.visible = q["dust"] > 0
	fx.dust.amount_ratio = q["dust"]
	player.torch.shadow_enabled = q["lamps"] > 0
	player.wide = v["view"]
	player.look_speed = v["look"]
	if player.first != v["first"]:
		player.look_from(v["first"])
	hud["lamps"] = q["lamps"]
	for b in ["Effects", "Voice"]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), linear_to_db(maxf(v[b.to_lower()], 0.0001)))
	if title:
		title.loud(v["music"])
	for s in suns:
		s.shadow_enabled = q["lamps"] > 0
		s.directional_shadow_max_distance = maxf(q["far"], 1.0)
		s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q["splits"] == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(q["shadow"], true)
	lamp_wait = 0.0
	hud["rate"].visible = v["rate"]
	if not get_window().size_changed.is_connected(fineness):  # the window takes its new size only later
		get_window().size_changed.connect(fineness)
	if not testing or OS.has_environment("SG1_WINDOW"):
		show_on(v)
	Engine.max_fps = v["limit"] if not testing else 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v["sync"] and not testing else DisplayServer.VSYNC_DISABLED)
	coarse = 0
	fineness()


## The window: how, where and how large. Only what differs is touched, because every change makes the screen flicker.
func show_on(v: Dictionary) -> void:
	var want: int = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][v["mode"]]
	var to: int = v["monitor"]
	if to >= 0 and to < DisplayServer.get_screen_count() and DisplayServer.window_get_current_screen() != to:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_current_screen(to)
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	if want == DisplayServer.WINDOW_MODE_WINDOWED:
		var room := DisplayServer.screen_get_usable_rect()
		var size: Vector2i = v["size"] if v["size"] != Vector2i.ZERO else room.size * 3 / 4
		size = size.min(room.size)
		if DisplayServer.window_get_size() != size:
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(room.position + (room.size - size) / 2)


## How many pixels are drawn: the resolution asked for against the window's, less what the upscaling leaves out, less what the frame rate needs.
func fineness() -> void:
	var v: Dictionary = options.values
	var view := get_viewport()
	var tall := float(maxi(get_window().size.y, 1))
	var k := 1.0
	if v["size"] != Vector2i.ZERO and v["mode"] != 0:         # a window has that size itself
		k = clampf(v["size"].y / tall, 0.25, 2.0)
	k *= UPSCALE[v["upscale"]] * STEPS[coarse]
	if OS.has_environment("SG1_SCALE"):
		k = OS.get_environment("SG1_SCALE").to_float()
	k = snappedf(clampf(k, 0.25, 2.0), 0.01)
	var plain: bool = v["quality"] == 0                       # the smoothing over time costs what Low has not
	view.use_taa = false                                      # not even for a moment together with FSR 2
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if k >= 1.0 else Viewport.SCALING_3D_MODE_FSR if plain else Viewport.SCALING_3D_MODE_FSR2
	view.use_taa = k >= 1.0 and not plain                     # FSR 2 does this itself
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if plain else Viewport.SCREEN_SPACE_AA_DISABLED
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.scaling_3d_scale = k
	RenderingServer.global_shader_parameter_set("smooth_edges", 0.0 if plain else 1.0)


## Watches the graphics card and makes the picture a little coarser when it is too slow, finer again when there is room. Never often, since each change is seen.
func keep_pace(delta: float) -> void:
	pace_now = lerpf(pace_now, minf(delta, 0.1), 0.06)         # with few frames 60 steps a second do; 120 would only make them fewer still
	var steps := 60 if pace_now > 0.0175 else 120 if pace_now < 0.0135 else Engine.physics_ticks_per_second
	if steps != Engine.physics_ticks_per_second and not OS.has_environment("SG1_SPEED"):
		Engine.physics_ticks_per_second = steps
	var want: int = options.values["steady"]
	if want == 0 or OS.has_environment("SG1_TEST") and not OS.has_environment("SG1_STEADY"):
		return
	if options.values["limit"] > 0:
		want = mini(want, options.values["limit"])
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	card = lerpf(card, ms, 1.0 - exp(-delta * 4.0))
	var room := 1000.0 / want
	busy_for = busy_for + delta if card > room * 0.94 else 0.0
	easy_for = easy_for + delta if card < room * 0.62 else 0.0
	if busy_for > 0.7 and coarse < STEPS.size() - 1:
		coarse += 2 if card > room * 1.6 and coarse < STEPS.size() - 2 else 1
	elif easy_for > 5.0 and coarse > 0:
		coarse -= 1
	else:
		return
	busy_for = -0.6
	easy_for = 0.0
	fineness()


func switch_light(name_: String) -> void:
	if switched.has(name_):
		switched[name_].visible = not switched[name_].visible


## Where one hears from.
func ears() -> Vector3:
	var c := get_viewport().get_camera_3d()
	return c.global_position if c else player.global_position


func choose_lamps() -> void:
	var here := ears() if front else player.global_position
	var near := lamps.duplicate()
	var far := func(l: Light3D) -> float: return l.global_position.distance_to(here) * (0.8 if casting.has(l) else 1.0)      # who has a shadow keeps it, unless another is clearly nearer
	near.sort_custom(func(a, b): return far.call(a) < far.call(b))
	casting = {}
	for i in mini(near.size(), hud["lamps"]):
		casting[near[i]] = true


## The shadow of a lamp comes and goes within half a second: switched on or off at once, the whole wall flashed.
var casting := {}
func ease_shadows(delta: float) -> void:
	for l in lamps:
		var on: bool = casting.has(l)
		if not on and not l.shadow_enabled:
			continue
		if on and not l.shadow_enabled:
			l.shadow_enabled = true
			l.shadow_opacity = 0.0
		l.shadow_opacity = move_toward(l.shadow_opacity, 1.0 if on else 0.0, delta * 2.0)
		if not on and l.shadow_opacity <= 0.0:
			l.shadow_enabled = false


# ---- what the map does

func move(tag: String) -> void:
	for m in movers.get(tag, []):
		var waits: bool = m.get("waits", false)                  # called again before it began to move, it waits anew, as in the original: mission 21's doors are called four times at once
		var opens: bool = waits or not m["open"] if m["how"] == "TriggerToggle" else true
		if m["how"] == "RotatingMover" or m.get("puzzle", false) and not devices.may_push(m["tag"]):
			continue
		if opens == m["open"] and not waits or m["once"] and m["open"]:
			continue
		swing(m, opens)


## The places a mover goes through, each with its turn and its time. Most have one besides the first.
func keys_of(p: Dictionary) -> Array:
	var out := []
	for i in range(1, clampi(int(p.get("NumKeys", 2)), 2, 8)):
		var turn: Array = p.get("KeyRot[%d]" % i, [0, 0, 0])
		var time: float = maxf(p.get("MoveTime", 1.0) + (p.get("MoveTimes[%d]" % i, 0.0) if later_map else 0.0), 0.05)
		out.append({"by": place(p.get("KeyPos[%d]" % i, [0, 0, 0])), "turn": (turned(plus(p.get("Rotation", [0, 0, 0]), turn)) * turned(p.get("Rotation", [0, 0, 0])).inverse()).get_rotation_quaternion(), "time": time})
	return out


## Turns for ever.
func spin(body: Node3D, p: Dictionary) -> void:
	var r: Array = p.get("RotationRate", [0, 0, 0])
	var by := turned([r[0] / 60.0, r[1] / 60.0, r[2] / 60.0])
	while is_instance_valid(body) and is_inside_tree():
		await get_tree().physics_frame
		if is_instance_valid(body):
			body.basis = (by * body.basis).orthonormalized()


## Movers with more than two places, or with something to say on the way.
func swing_far(m: Dictionary, opens: bool, quiet: bool) -> void:
	m["open"] = opens
	m["turn_"] = m.get("turn_", 0) + 1
	var mine: int = m["turn_"]
	m["moving"] = true
	if opens and m["delay"] > 0:
		m["waits"] = true
		await get_tree().create_timer(m["delay"], false).timeout
	if m["turn_"] != mine or not is_instance_valid(m["body"]):
		return
	m["waits"] = false
	if not quiet:
		mission.fire(m["opening"] if opens else m["closing"])
	if m["sound"]:
		say(m["sound"], m["body"].global_position, -9.0, 1.0, m["time"])
	var stops: Array = m["keys"].duplicate() if opens else []
	if not opens:                                             # the way back, through the same places
		for i in range(m["keys"].size() - 2, -1, -1):
			stops.append(m["keys"][i].merged({"time": m["keys"][i + 1]["time"]}, true))
		stops.append({"by": Vector3.ZERO, "turn": Quaternion.IDENTITY, "time": m["keys"][0]["time"]})
	var stood: Vector3 = player.global_position if player else Vector3.ZERO
	for k in stops:
		var t := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		var takes: float = 0.05 if mission.scene_on and mission.skip else k["time"]
		var goal := Transform3D(Basis(k["turn"]), m["home"] + k["by"])
		var under: Dictionary = movers[m["on"]][0] if m["on"] and movers.has(m["on"]) else {}
		if under and absf(under["keys"][-1]["turn"].w) < 0.999:      # on something that turns, the original says where it ends in the room and not on its carrier
			var end_: Dictionary = under["keys"][-1]
			goal.origin += under["home"]
			goal = Transform3D(Basis(end_["turn"]), under["home"] + end_["by"]).affine_inverse() * goal if under["open"] else Transform3D(Basis.IDENTITY, under["home"]).affine_inverse() * goal
		t.tween_property(m["body"], "position", goal.origin, takes)
		t.tween_property(m["body"], "quaternion", goal.basis.get_rotation_quaternion(), takes)
		await t.finished
		if not is_instance_valid(m["body"]):
			return
		squeezed(m["body"], stood)                               # also when somebody has pressed the switch again meanwhile
		if m["turn_"] != mine:
			return
	m["moving"] = false
	if m["end"]:
		say(m["end"], m["body"].global_position, -9.0)
	if not quiet:
		mission.fire(m["event"] if opens else m["closed"])
		if opens:
			mission.fire(m["also"])
		if m.get("puzzle", false):
			devices.pushed(m, m["tag"])
	if opens and m["how"] in ["TriggerOpenTimed", "BumpOpenTimed", "StandOpenTimed"] and m["stay"] < 1000.0:
		await get_tree().create_timer(m["stay"], false).timeout
		if m["turn_"] == mine and m["open"]:
			swing_far(m, false, quiet)


## What comes down on him presses him into a thin floor, where nobody gets out again: then he stands beside it. The original let the two pass through each other.
func squeezed(body: Node3D, stood: Vector3) -> void:
	if not player or player.car or player.dead > 0 or player.global_position.distance_to(stood) > 2.0 or player.global_position.y > stood.y - 0.25:
		return
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(stood + Vector3.UP * 0.5, stood + Vector3.DOWN * 0.3, 1)
	ray.exclude = [body.get_rid(), player.get_rid()]
	var on := space.intersect_ray(ray)
	if not on or player.global_position.y > on["position"].y - 0.2:      # he rode down with it, or fell
		return
	var map := get_world_3d().navigation_map
	for far: float in [1.0, 1.5, 2.0, 2.6, 3.2]:
		for i in 16:
			var spot := stood + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0) * far
			var near := NavigationServer3D.map_get_closest_point(map, spot)
			if Vector2(near.x - spot.x, near.z - spot.z).length() > 0.3 or absf(near.y - on["position"].y) > 0.5:
				continue
			var room := PhysicsShapeQueryParameters3D.new()
			room.shape = SphereShape3D.new()
			room.shape.radius = 0.4
			room.transform.origin = near + Vector3.UP * 0.95
			room.collision_mask = 1
			room.exclude = [player.get_rid()]
			if space.intersect_shape(room, 1).is_empty():
				player.global_position = near + Vector3.UP * 0.05
				player.velocity = Vector3.ZERO
				print("pressed into the floor by %s: put beside it" % body.name)
				return


func swing(m: Dictionary, opens: bool, quiet := false) -> void:
	if later_map:
		swing_far(m, opens, quiet)
		return
	m["open"] = opens
	if m["sound"]:
		say(m["sound"], m["body"].global_position, -9.0, 1.0, m["time"])
	var to: Vector3 = m["home"] + (m["by"] if opens else Vector3.ZERO)
	var takes: float = m["time"]
	if mission and mission.scene_on and mission.skip:         # the scene is skipped: it is there at once, with all who stand on it
		takes = 0.05
		var by: Vector3 = to - m["body"].position
		if by.y > 1.0:
			for who in get_tree().get_nodes_in_group("people"):
				var off: Vector3 = who.global_position - m["body"].global_position
				if Vector2(off.x, off.z).length() < 3.0 and off.y > -0.8 and off.y < 2.5:
					who.global_position += by + Vector3.UP * 0.1
	var t := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(m["body"], "position", m["home"] + (m["by"] if opens else Vector3.ZERO), takes)
	t.tween_property(m["body"], "quaternion", m["turn"] if opens else Quaternion.IDENTITY, takes)
	await t.finished
	if m["end"]:
		say(m["end"], m["body"].global_position, -9.0)
	if opens and m["event"]:
		mission.fire(m["event"])
	if opens and m["how"] == "TriggerOpenTimed" and m["stay"] < 1000.0:
		await get_tree().create_timer(m["stay"], false).timeout
		swing(m, false)


## Goes to and fro for ever.
func loop(m: Dictionary) -> void:
	var t := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for to in [m["by"], Vector3.ZERO]:
		t.tween_property(m["body"], "position", m["home"] + to, m["time"]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_interval(0.05)


## A board was hit: it falls over, and the script stands it up again.
func board_hit(body: Node) -> void:
	var m: Dictionary = body.get_meta("board")
	if not m["open"]:
		say("P90impactmetal", body.global_position, -8.0)
		swing(m, true)


## Pitch, yaw and roll of the game, as a basis here.
static func turned(r: Array) -> Basis:
	var p: float = r[0] * PI / 32768.0
	var y: float = r[1] * PI / 32768.0
	var o: float = r[2] * PI / 32768.0
	var x_ := Vector3(cos(p) * cos(y), cos(p) * sin(y), sin(p))
	var y_ := Vector3(sin(o) * sin(p) * cos(y) - cos(o) * sin(y), sin(o) * sin(p) * sin(y) + cos(o) * cos(y), -sin(o) * cos(p))
	var z_ := Vector3(-(cos(o) * sin(p) * cos(y) + sin(o) * sin(y)), cos(y) * sin(o) - cos(o) * sin(p) * sin(y), cos(o) * cos(p))
	return Basis(Vector3(x_.x, x_.z, x_.y), Vector3(z_.x, z_.z, z_.y), Vector3(y_.x, y_.z, y_.y))


static func plus(a: Array, b: Array) -> Array:
	return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]


func team_here() -> Array:
	return [] if alone else squad


func rail(tag: String) -> Node3D:
	return movers[tag][0]["body"] if tag and movers.has(tag) else null


## G or LB, as the original's order to concentrate fire: at one of the team it chooses who the next order is for, at an enemy or a target it is the order.
func serve_order(delta: float) -> void:
	# a short press is the target, a long one cover: a controller has no button left for that
	var before := order_held
	order_held = order_held + delta if Input.is_action_pressed("order") else 0.0
	if before < LONG and order_held >= LONG:
		serve_cover(true)
	if before <= 0.0 or before >= LONG or order_held > 0.0:
		return
	if waves or player.car or mission.scene_on or alone:
		return
	var eye: Camera3D = player.camera
	var how := func(at: Vector3) -> float: return (-eye.global_basis.z).angle_to(at - eye.global_position)
	var at_ := Vector3.INF
	var foe: Node3D
	var least := 0.09
	for d in drills:
		var a: float = how.call(d["at"] + Vector3.UP * 0.2)
		if a < least * 1.6:
			least = a / 1.6
			at_ = d["at"] + Vector3.UP * 0.2
	for x in get_tree().get_nodes_in_group("team1"):
		var a: float = how.call(x.global_position + Vector3.UP)
		if x.health > 0 and not x.stunned and a < least and clear(eye.global_position, x.global_position + Vector3.UP * 1.3):
			least = a
			foe = x
	if not chosen_one or at_ == Vector3.INF and not foe:
		for x in squad:                                          # whoever stands right in the middle is meant, not what is behind him
			var by: float = how.call(x.global_position + Vector3.UP * 1.1)
			if x.visible and by < (0.14 if at_ == Vector3.INF and not foe else minf(least, 0.07)):
				chosen_one = x
				screen.feed(full_name(x.tag) + " selected: now aim at the target", Color(0.55, 0.85, 1.0))
				say("P90select", player.global_position, -12.0)
				return
	if at_ == Vector3.INF and not foe:
		screen.feed("No target there")
		return
	var one: Node3D = chosen_one if is_instance_valid(chosen_one) else null
	chosen_one = null
	screen.feed((full_name(one.tag) if one else "SG-1") + ": fire on the target", Color(0.55, 0.85, 1.0))
	for x in ([one] if one else squad):
		x.order(foe, at_)
	mission.fire("OrderConcentrateFire" + ("_" + one.tag if one else ""))


const LONG := 0.4                                           # s that a press on the order button takes to mean cover
var order_held := 0.0
const COVER_REACH := 25.0                                  # metres from O'Neill, as the original's MaxForcedCoverRange


## T, or G / LB held, as the original's order to take cover: for whoever of the team he looks at or has chosen, else for all. Given again it calls them back.
func serve_cover(asked := false) -> void:
	if waves or not (asked or Input.is_action_just_pressed("cover")) or player.car or mission.scene_on or alone or squad.is_empty():
		return
	var one: Node3D = chosen_one if is_instance_valid(chosen_one) else null
	chosen_one = null
	if not one:
		var eye: Camera3D = player.camera
		var least := 0.17
		for x in squad:
			var at: Vector3 = x.global_position + Vector3.UP * 1.1
			var by := (-eye.global_basis.z).angle_to(at - eye.global_position)
			if x.visible and by < least and clear(eye.global_position, at):
				least = by
				one = x
	var who: Array = [one] if one else squad.filter(func(x): return x.covering)
	var into: bool = not one.covering if one else who.is_empty()
	if not one and into:
		who = squad.duplicate()
	who = who.filter(func(x): return x.health > 0 and x.down <= 0)
	if who.is_empty():
		return
	screen.feed((full_name(one.tag) if one else "SG-1") + (": take cover" if into else ": back to me"), Color(0.55, 0.85, 1.0))
	if not into:
		for x in who:
			x.leave_cover()
			x.called = 12.0
		bark(who.pick_random(), "abdgcov_ge", 1.0, true)
		return
	bark(player, "takcov", 1.0, true)
	mission.fire("OrderTakeCover" + ("_" + one.tag if one else ""))
	var good := []
	var bad := []
	for x in who:                                              # one after the other, so that no two choose the same
		if await x.take_cover():
			good.append(x)
		elif x.covering:
			bad.append(x)
	await get_tree().create_timer(1.0, false).timeout
	if good:
		bark(good.pick_random(), "takgcov_ge", 1.0, true)
	elif bad:
		bark(bad.pick_random(), "cantgetcov_ge", 1.0, true)


## The best cover for one of the team: the map's own places first (CoverInfo), else whatever near him stands between him and the enemies he knows, or what O'Neill looks at.
## "way" is always there, "at" and "low" only when something was found.
func shelter(who: Node3D) -> Dictionary:
	var from := []
	for e in get_tree().get_nodes_in_group("team1"):
		if e.awake and e.health > 0 and not e.stunned and e.global_position.distance_to(who.global_position) < 45.0:
			from.append(e.global_position + Vector3.UP * 1.4)
	from.sort_custom(func(a, b): return a.distance_squared_to(who.global_position) < b.distance_squared_to(who.global_position))
	from = from.slice(0, 4)
	var known := not from.is_empty()
	if not known:
		from = [player.global_position + Vector3.UP * 1.4 + Basis(Vector3.UP, player.yaw) * Vector3.FORWARD * 25.0]
	var way: Vector3 = ((from[0] - who.global_position) * Vector3(1, 0, 1)).normalized()
	if not covers_known:
		covers_known = true
		for a in actors.values():
			if a["class"] == "CoverInfo" and a["properties"].get("bEnabled", true) and a["properties"].has("Location"):
				covers.append(place(a["properties"]["Location"]))
	var maybe := []
	for at in covers:
		maybe.append([at, -4.0])
	for ring in [2.0, 3.5, 5.0, 7.0, 9.5, 12.0]:
		for i in 14:
			maybe.append([who.global_position + Vector3(ring, 0, 0).rotated(Vector3.UP, (i + ring) * TAU / 14), 0.0])
	var space := get_world_3d().direct_space_state
	var list := []
	var n := 0
	for m in maybe:
		var at: Vector3 = m[0]
		if at.distance_to(player.global_position) > COVER_REACH or absf(at.y - player.global_position.y) > 7.5:
			continue
		if squad.any(func(x): return x != who and (x.cover if x.covering and x.cover != Vector3.INF else x.global_position).distance_to(at) < 1.6) or at.distance_to(player.global_position) < 1.5:
			continue
		if cars.any(func(c): return c.global_position.distance_to(at) < c.long * 0.5 + 0.8):
			continue
		n += 1
		if n % 12 == 0:                                         # spread over some steps
			await get_tree().physics_frame
			if not is_instance_valid(who):
				return {"way": way}
			space = get_world_3d().direct_space_state
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, at + Vector3.DOWN * 2.5, 1))
		if not down:
			continue
		at = down["position"]
		var safe := true
		var low := true
		for f in from:
			var there: Vector3 = f
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.75, there, 1))
			if not hit or hit["position"].distance_to(at + Vector3.UP * 0.75) > 2.2:      # something close by, not a hill far off
				safe = false
				break
			low = low and clear(at + Vector3.UP * 1.6, there)
		if safe:
			list.append([at.distance_to(who.global_position) + m[1] - (3.0 if low else 0.0), at, low])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var map := get_world_3d().navigation_map
	for l in list.slice(0, 8):
		var at := NavigationServer3D.map_get_closest_point(map, l[1])
		if (at - l[1]).length() < 0.6:
			var path := NavigationServer3D.map_get_path(map, who.global_position, at, true)
			if not path.is_empty() and path[-1].distance_to(at) < 0.6:
				return {"at": at, "low": l[2], "way": way}
		await get_tree().physics_frame
		if not is_instance_valid(who):
			break
	return {"way": way}


func begin_map() -> void:
	var here := player.global_position
	for n in 240:                                              # the walkways are there a few steps after the map
		if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > 0 and NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, here).distance_to(here) < 20.0:
			break
		await get_tree().physics_frame
	if not waves:
		bridge()
		if later_map:
			close_paths()
	await step(0.94)
	plants.plant(cards)
	plants.level(level_now)
	await step(0.97)
	for n in 3:                                                # the first pictures of a map take long: the loading screen still covers them
		await get_tree().process_frame
	var sharp := content.path_join(MAP + "/sharp.json")        # now that all else is on the graphics card, what is left of it goes to the finest pictures
	var gain: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sharp)) if FileAccess.file_exists(sharp) else {}
	while looks.sharpen(gain):
		await step(0.98)
	if front:
		var own := Node.new()
		own.set_script(load("res://own_pictures.gd"))
		own.main = self
		add_child(own)
		await own.take()
		own.queue_free()
		if has_prologue():
			var began_ := Time.get_ticks_msec()
			var ships := Node3D.new()
			ships.set_script(load("res://menu_ships.gd"))
			ships.main = self
			add_child(ships)
			await ships.warm()
			title.eye.current = true
			title.ships = ships
			print("ships behind the menu there after %.1f s" % ((Time.get_ticks_msec() - began_) / 1000.0))
		title.first()
	get_tree().paused = true
	await loading.open()
	get_tree().paused = false
	var called := []
	for s in starts:
		if s["event"] and not brief and (s["place"] < 4 or not waves) and not (later_map and s["event"] in called):          # whoever of the team starts there sets it off, but a gate that all four call opens once
			called.append(s["event"])
			mission.fire(s["event"])
	mini_map.draw_ways(region.navigation_mesh)
	begun = true
	for n in 2:                                                # whoever comes at once needs a moment
		await get_tree().process_frame
	loading.leave()
	if not mission.scene_on:
		screen.fade(0.0, 0.8)


const BRIEFING := "BRIEFING"
const PROLOGUE := "PROLOGUE"
# Scenes that the original recorded but has no map for: the map whose rooms they borrow, and what plays them.
const STAGED := {"PROLOGUE": ["M20D", "res://prologue.gd"], "HOMECOMING": ["MainMenu", "res://prologue.gd"], "SOS": ["MainMenu", "res://sos.gd"], "BRIEFING": ["MainMenu", "res://briefing.gd"], "DEPART": ["MainMenu", "res://briefing.gd"],
	"VISIONS": ["M16A", "res://talks.gd"], "SHIFU": ["M07A", "res://talks.gd"], "AWAKE": ["M16A", "res://talks.gd"], "FORKHEB": ["M16A", "res://talks.gd"], "TELTAK": ["M12A", "res://talks.gd"], "INTRUDERS": ["M16A", "res://talks.gd"], "SIGHT": ["M16A", "res://talks.gd"], "KHEB": ["M14C", "res://talks.gd"], "JONAS": ["M10D", "res://talks.gd"], "AUTOPILOT": ["M12A", "res://talks.gd"],
	"ANOTHER": ["M16A", "res://talks.gd"], "MESSAGE": ["M16A", "res://talks.gd"], "CAUTION": ["M16A", "res://talks.gd"], "TARTARUS": ["M01A", "res://talks.gd"], "AMULET": ["M01A", "res://talks.gd"],
	"FINALE": ["M21D", "res://talks.gd"], "FAREWELL": ["M01A", "res://talks.gd"], "CODA": ["M16A", "res://talks.gd"]}
# What is talked about when a mission is over, before the next one.
const AFTER := {"M02": "VISIONS", "M04": "TELTAK", "M05": "SIGHT", "M07": "FORKHEB", "M10": "JONAS", "M12": "AUTOPILOT", "M13": "ANOTHER", "M14": "MESSAGE", "M17": "CAUTION", "M18": "TARTARUS", "M20": "AMULET", "M21": "FINALE"}


func has_briefing() -> bool:
	return ["MainMenu/level.gltf", "captions.json", "people/thor.glb"].all(func(f): return FileAccess.file_exists(content.path_join(f)))


## Thor's call for help between the tutorial and mission 1: only if there is a mission 1 to go to.
func has_sos() -> bool:
	return ["MainMenu/level.gltf", "M01A/level.gltf", "speech/tut_01_u_obe.wav", "speech/tutorial_01_d_dr.wav"].all(func(f): return FileAccess.file_exists(content.path_join(f)))


## A talk of talks.gd: its room, its people and its recordings.
func has_talk(name_: String) -> bool:
	var talk: Dictionary = load("res://talk_scenes.gd").ALL.get(name_, {})
	if talk.is_empty() or not FileAccess.file_exists(content.path_join(STAGED[name_][0] + "/level.gltf")):
		return false
	var talk_words: Dictionary = load("res://talk_scenes.gd").WRITTEN      # lines of our own have no recording to look for
	for p in talk["parts"]:
		if not p["people"].all(func(q): return FileAccess.file_exists(file_of(q[1]))) or not p["lines"].all(func(l): return l.size() == 1 or FileAccess.file_exists(content.path_join("speech/" + l[0] + ".wav")) or talk_words.has(l[0])):
			return false
	return true


func has_prologue() -> bool:
	return ["M20D/level.gltf", "MainMenu/level.gltf", "prologue/level.gltf", "prologue/flagship.glb", "prologue/hatak.glb", "hd/Prologue.planet_c.png", "characters/anubis.glb", "characters/prime.glb", "characters/kull.glb", "speech/prol_02_a_anubis.wav"].all(func(f): return FileAccess.file_exists(content.path_join(f)))


## A mission that is to come, or the first after it that is there.
func next_mission(to: String) -> String:
	if STAGED.has(to) or FileAccess.file_exists(content.path_join(to + "/level.gltf")):
		return to
	var all: Array = load("res://title.gd").PARTS.keys()
	for m in all.slice(all.find(to) + 1):
		if FileAccess.file_exists(content.path_join(m + "/level.gltf")):
			return m
	return ""


## A script ends the part. The next one follows if it has been exported.
func next_map(url: String) -> void:
	if leaving:
		return
	leaving = true
	mission.over = true
	var to := url.get_slice("?", 0)
	if MAP == "M00" and to == "M02A" and FileAccess.file_exists(content.path_join("M01A/level.gltf")):      # tools/newmap.py made the mission between them
		to = "SOS" if has_sos() else "M01A"
	elif MAP in ["M00", "M01A"] and to == "M02A" and has_briefing():       # why they go there: the original has the talk, but no place for it
		to = BRIEFING
	elif later_map or MAP.begins_with("M") and MAP != "M00":     # the next one in the list that is there: some are not on the disc, and the last map of each names one that is
		if to != "MAINMENU" and to.left(3) != MAP.left(3):
			var all: Array = load("res://title.gd").PARTS.keys()
			to = ""
			for m in all.slice(all.find(MAP) + 1):
				if m.left(3) != MAP.left(3) and FileAccess.file_exists(content.path_join(m + "/level.gltf")):
					to = m
					break
	if to.left(3) != MAP.left(3) and has_talk(AFTER.get(MAP.left(3), "")):
		to = AFTER[MAP.left(3)]
	print("the map leads to ", to)
	screen.fade(1.0, 1.0)
	var asked: String = load("res://chosen.gd").hold(to, Session)
	var later := asked != to                                   # the mission is not built yet: the menu asks whether it shall be
	to = asked
	var there := STAGED.has(to) or to != "" and FileAccess.file_exists(content.path_join(to + "/level.gltf"))
	note("The end" if to == "MAINMENU" else "Mission complete" if to == "" or to.left(3) != MAP.left(3) and there and later_map else "Training complete" if MAP == "M00" else "Part complete" if there else "Part complete. %s has not been exported yet." % to, 6.0)
	await get_tree().create_timer(2.0 if there or later else 5.0).timeout
	if OS.has_environment("SG1_TEST"):
		return
	Session.map = to if there else ""
	player.note_kit()
	Session.kit = {} if unarmed or to.left(3) != MAP.left(3) else player.kit.duplicate(true)      # every mission begins with the field equipment; what he finds lasts to its end
	Session.arm = player.arm_now
	if there:
		Session.keep()
	Loading.over(get_tree(), Session.map).change()


## Whether there is any ground under a place. The terrain is a thin sheet: who is pushed through it would fall for ever.
func ground_under(at: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 300.0, 1)).is_empty()


## The nearest walkable place that no vehicle stands on.
func free_place(near: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	for ring in [0.0, 2.5, 5.0, 8.0]:
		for i in (1 if ring == 0.0 else 8):
			var at := NavigationServer3D.map_get_closest_point(map, near + Vector3(ring, 0, 0).rotated(Vector3.UP, i * PI / 4))
			if cars.all(func(c: Node3D) -> bool: return c.global_position.distance_to(at) > c.long * 0.5 + 0.8) and absf(at.y - near.y) < 4.0:
				return at
	return near


## O'Neill or one of his team has fallen. Says whether that ends the mission; in the tutorial and in the survival map it does not.
func lose(who: Node3D) -> bool:
	if waves or unarmed or leaving or front or OS.has_environment("SG1_TEST") and not OS.has_environment("SG1_OVER"):
		return false
	lost.begin(who)
	return true


func revive() -> void:
	if waves:
		starts.shuffle()
		player.spawn(starts[0])
		return
	var yaw: float = player.yaw
	player.spawn({"at": checkpoint, "yaw": yaw + PI / 2})
	for i in squad.size():
		squad[i].health = maxf(squad[i].health, squad[i].full * 0.6)
		squad[i].down = 0.0
		squad[i].get_up_now()
		squad[i].leave_cover()
		squad[i].put(beside(i))


# ---- who is there

func move_names(legs: AnimationPlayer) -> Dictionary:
	var library := legs.get_animation_library(legs.get_animation_library_list()[0])
	if not moves_of.has(library):
		var names := {}
		for n in legs.get_animation_list():
			names[String(n).to_lower()] = String(n)
		moves_of[library] = names
	return moves_of[library]


## What the walks and runs of a set do; also closes their rounds and steadies who stands, so it comes before anything copies them.
func gaits_of(legs: AnimationPlayer, skeleton: Skeleton3D, to_body: Transform3D) -> Dictionary:
	var library := legs.get_animation_library(legs.get_animation_library_list()[0])
	if not strides.has(library):
		strides[library] = Gaits.measure(legs, skeleton, to_body)
		if not OS.has_environment("SG1_ROCK"):                    # as the original stands, to compare
			Gaits.steady(legs)
	return strides[library]


func sole_of(legs: AnimationPlayer, skeleton: Skeleton3D, model: Node3D, to_body: Transform3D) -> Vector2:
	var library := legs.get_animation_library(legs.get_animation_library_list()[0])
	if not soles.has(library):
		var stand := ""
		for n in legs.get_animation_list():
			if String(n).to_lower() in ["p90_com_idle", "staff_com_idle"]:
				stand = n
		soles[library] = Gaits.sole(legs, stand, skeleton, meshes(model), to_body) if stand else Vector2(0.05, 0.0)
		print("piece sole %.3f, stood %.3f over the ground" % [soles[library].x, soles[library].y])
	return soles[library]


## The same moves for the upper body alone.
func upper_moves(legs: AnimationPlayer) -> AnimationLibrary:
	var from := legs.get_animation_library(legs.get_animation_library_list()[0])
	if uppers.has(from):
		return uppers[from]
	var lower := ["bip01", "bip01 pelvis", "thigh", "calf", "foot", "toe"]
	var library := AnimationLibrary.new()
	for n in legs.get_animation_list():
		var a := legs.get_animation(n)
		var low := String(n).to_lower()
		if low.contains("idle") or low.contains("run") or low.contains("walk") or low.contains("strafe") or low.contains("jump_loop"):
			a.loop_mode = Animation.LOOP_LINEAR
		var upper: Animation = a.duplicate(true)
		for t in range(upper.get_track_count() - 1, -1, -1):
			var b := String(upper.track_get_path(t)).get_slice(":", 1).to_lower()
			if b == lower[0] or b == lower[1] or lower.slice(2).any(func(x): return b.contains(x)):
				upper.remove_track(t)
		upper.loop_mode = Animation.LOOP_LINEAR if low.contains("com_run") or low.contains("idle") else Animation.LOOP_NONE
		library.add_animation(n, upper)
	uppers[from] = library
	return library


func copy_of(file: String) -> Node3D:
	if not models.has(file):
		models[file] = character(file)
	var out: Node3D = models[file].duplicate()
	if file == "zat":
		fold(out, 0.0)
	return out


## A Zat closes when nobody uses it. 0 is open, 1 closed.
func fold(zat: Node3D, much: float) -> void:
	for a in zat.find_children("*", "AnimationPlayer", true, false):
		if a.current_animation != "fold":
			a.play("fold")
			a.speed_scale = 0.0
		a.seek(clampf(much, 0.0, 1.0) * a.current_animation_length, true)


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true                       # between two maps nobody is there to hear of it
	keep_stems()
	for m in models.values() + fetched.values():
		if m:
			m.free()
	if music and not music.get_parent():                      # the menu's, which is only asked and never plays
		music.out.free()
		music.free()


func pawn(file: String, arm: String, at: Vector3, team := 1) -> CharacterBody3D:
	var j := CharacterBody3D.new()
	j.set_script(load("res://pawn.gd"))
	j.main = self
	j.team = team
	j.person = file
	j.model = copy_of(file)
	j.set_ = Kinds.moves_of(file, arm)
	j.arm_kind = arm
	j.weapon = copy_of(Kinds.model_of(arm)) if Kinds.model_of(arm) else null
	j.fast = Kinds.pace_of(file)
	add_child(j)
	j.put(at)
	return j


func spawn_jaffa(at: Vector3, awake := false) -> CharacterBody3D:
	var j := pawn("jaffa", "staff", at)
	j.awake = awake
	return j


## Are there Replicators in this mission? A staff or a Zat does nothing to them (creature.gd), so there everybody begins with a P90.
func replicators_here() -> bool:
	return Kinds.who_comes(actors, cast).any(func(w): return w in ["replicator", "queen"])


func gather_squad() -> void:
	var i := 0
	for who in [["tealc", "staff"], ["carter", "p90"], ["jackson", "p90"]]:
		if Kinds.TEAMS.has(MAP) and not who[0] in Kinds.TEAMS[MAP]:
			continue
		var arm: String = "p90" if replicators_here() else who[1]    # Teal'c brings what the others have
		var j := pawn(who[0], arm, starts[mini(i + 1, starts.size() - 1)]["at"], 0)
		j.tag = who[0]
		j.kind = who[0].capitalize()                              # some zones are only for one of them
		j.squad_place = i
		j.health = 1000.0
		j.full = 1000.0
		j.rotation.y = player.yaw
		people[who[0]] = j
		squad.append(j)
		i += 1
		await step(0.76 + i * 0.035)


func spawn_squad(a: Dictionary) -> Array:
	var p: Dictionary = a["properties"]
	var team: int = 1 if p.get("TeamIndex", 1) == 1 else 0
	var group: Dictionary = actors.get(Mission.object(p.get("Squad")), {})
	var q: Dictionary = group.get("properties", {})
	var members: Array = q.get("Members", cast["squads"].get(String(group.get("class", "")), []))
	var i := 0
	if String(group.get("class", "")).contains("Replicator"):
		return spawn_swarm(p, q, "queen" if String(group["class"]).contains("Queen") else "replicator", members.size())
	if String(group.get("class", "")).contains("Reetou"):
		return spawn_swarm(p, q, "reetou", members.size())
	if later_map:
		var mates := []
		for ref in members:
			spawn_member(ref, group, p, team, i, members.size(), mates)
			i += 1
		return mates
	for ref in members:
		var entry: Dictionary = actors.get(Mission.object(ref), {})
		var kind := String(ref).get_slice("'", 0)
		var roster: Dictionary = cast["rosters"].get(kind, {})
		var body: Dictionary = cast["pawns"].get(Mission.object(roster.get("pawnclass")).get_extension() if Mission.object(roster.get("pawnclass")).contains(".") else Mission.object(roster.get("pawnclass")), {})
		var own := Mission.object(entry.get("properties", {}).get("PawnClass")).get_extension()
		if cast["pawns"].has(own):                                # this one entry is somebody else
			body = cast["pawns"][own]
		var mesh := String(body.get("mesh", "jaffa")).to_lower()
		var file := "grey" if mesh.contains("grey") else "jaffa" if mesh.contains("jaffa") else "soldier"
		for w in [["doctor", "doctor"], ["hammond", "hammond"], ["walter", "walter"], ["engineer", "engineer"], ["crew_tealc", "tealc"], ["crew_carter", "carter"]]:
			if mesh.contains(w[0]) and FileAccess.file_exists(content.path_join("characters/" + w[1] + ".glb")):
				file = w[1]
		var bare := file in ["doctor", "hammond", "walter", "engineer"]
		var side := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.0 if i == 0 else 1.3)
		var j := pawn(file, "" if bare else "staff" if file in ["jaffa", "tealc"] else "p90", place(p["Location"]) + side, team)
		j.face_way(heading(p.get("Rotation", [0, 0, 0])))
		j.health = maxf(String(body.get("health", "100")).to_float(), 1.0)
		j.full = j.health
		j.kind = kind
		if kind.ends_with("H") or kind.contains("Captain"):       # as in the original; the light ones, who are most, get any voice
			j.voice = "heja"
		elif kind.ends_with("M"):
			j.voice = "meja"
		j.combat_event = String(q.get("CombatEvent", ""))
		j.death_event = String(q.get("DeathEvent", ""))
		j.own_event = String(entry.get("properties", {}).get("DeathEvent", ""))      # some of mission 2 call the next ones through the rings
		j.tag = String(entry.get("properties", {}).get("PawnTag", q.get("PawnTag", "")))
		if j.tag:
			people[j.tag.to_lower()] = j
		if file == "grey":
			people["grey"] = j
			people["gray"] = j
		if p.get("SuggestedSquadScript"):
			mission.give(j, String(p["SuggestedSquadScript"]))
		i += 1
	return []


## One of a squad of the later missions, whatever he, she or it is.
func spawn_member(ref: Variant, group: Dictionary, p: Dictionary, team: int, i: int, of: int, mates: Array) -> Node3D:
	var q: Dictionary = group.get("properties", {})
	var one := Kinds.member(actors, cast, ref)
	var file: String = one["file"]
	if not FileAccess.file_exists(file_of(file)):
		file = "soldier"
	var tag := String(one["own"].get("PawnTag", q.get("PawnTag", "")))
	var turned_ := String(one["kind"]).containsn("goauld")      # Coulder comes twice: as himself, and later with a Goa'uld in him
	team = 0 if p.get("TeamIndex", -1) == 0 or file in Kinds.FRIENDS and not turned_ and p.get("TeamIndex", -1) == -1 else 1
	if tag.to_lower() in ["oneill", "carter", "tealc", "jackson"] and person(tag):      # one of the four is here already: the script means them
		if p.get("SuggestedSquadScript") and person(tag) != player:
			mission.give(person(tag), String(p["SuggestedSquadScript"]))
		return person(tag)
	var side := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.0 if i == 0 else 1.3 if of < 4 else 1.7)
	var at := place(p["Location"]) + side
	if i > 0 and not clear(place(p["Location"]) + Vector3.UP * 0.4, at + Vector3.UP * 0.4):      # not into a wall
		at = place(p["Location"])
	var j: Node3D
	if file in Kinds.FLIES:
		j = devices.flyer(file, at + (Vector3.UP * 1.6 if file == "drone" else Vector3.ZERO), heading(p.get("Rotation", [0, 0, 0])), team, tag)
	else:
		j = pawn(file, Kinds.arm_of(file), at, team)
		j.face_way(heading(p.get("Rotation", [0, 0, 0])))
		j.health = Kinds.health_of(one["kind"], one["body"])
		if one["own"].get("Health", 0) > 0:                      # this one is wounded, or tougher than his like
			j.health = maxf(one["own"]["Health"] * 0.3, 1.0)
		j.full = j.health
		j.holy = file == "kull_" and mission.expects("supersoldier")   # to be lured somewhere: nobody shoots him before that
		j.squad_tag = String(q.get("SquadTag", q.get("Tag", "")))
		j.sight = 95.0 if String(one["kind"]).contains("Sniper") else 60.0
		var v := Kinds.voice_of(file, one["kind"])
		if v:
			j.voice = v
	j.kind = one["kind"]
	j.set_meta("came_by", String(p.get("Tag", "")).to_lower())      # guide.gd marks them by it
	if j.get("leads") != null:
		j.leads = String(group.get("class", ""))
	j.combat_event = String(q.get("CombatEvent", ""))
	j.death_event = String(q.get("DeathEvent", ""))
	j.own_event = String(one["own"].get("DeathEvent", ""))      # his alone, besides that of his squad
	if j.get("combat_script") != null:
		j.combat_script = String(one["own"].get("CombatAIScriptTag", ""))
	j.tag = tag
	if tag:
		people[tag.to_lower()] = j
	if file == "grey":
		people["grey"] = j
		people["gray"] = j
	if j.get("mates") != null:                                # before his script begins: it asks who leads
		mates.append(j)
		j.mates = mates
	if p.get("SuggestedSquadScript"):
		mission.give(j, String(p["SuggestedSquadScript"]))
	return j


## A script brings somebody of its own to where the script stands.
func spawn_one(a: Dictionary, p: Dictionary) -> void:
	var cls := Mission.object(p.get("actorClass")).get_extension().to_lower()
	var tag := String(p.get("ActorTag", ""))
	var who: Node3D = {"jackson": person("jackson"), "oneill": player, "carter": person("carter"), "tealc": person("tealc")}.get(cls)
	if who == null:
		return
	if tag:
		people[tag.to_lower()] = who
	var at: Vector3 = devices.where(a) if a["properties"].has("Location") else who.global_position
	who.put(at)
	if who == player:
		who.scripted = true
	mission.give(who, String(p.get("ScriptTag", "")))


## Rings let down from a ship.
func rings_under(p: Dictionary) -> void:
	var ship := person(String(p.get("PawnTag", "")))
	if ship == null:
		return
	var at := floor_under(ship.global_position + Vector3.DOWN * 4.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ship.global_position + Vector3.DOWN * 3.0, ship.global_position + Vector3.DOWN * 150.0, 1))
	if hit:
		at = hit["position"]
	var name_ := "rings_%d" % Time.get_ticks_usec()
	mission.state[name_] = {"on": true, "used": false, "count": 0}
	mission.ring_down({"name": name_, "class": "TransportRings", "properties": {"Location": [at.x * 100.0, at.z * 100.0, at.y * 100.0 + 90.0], "Height": 3000.0, "SpawnRoster": p.get("SpawnSquad"), "SpawnScript": p.get("SpawnScript", ""), "TeamIndex": 1}})


## Replicators come together, and the last of them fires the event of their squad.
func spawn_swarm(p: Dictionary, q: Dictionary, file: String, count: int) -> Array:
	var all := []
	for i in count:
		var x := CharacterBody3D.new()
		x.set_script(load("res://creature.gd"))
		x.main = self
		x.file = file
		x.model = copy_of(file)
		x.swarm = all
		x.team = 1 if p.get("TeamIndex", 1) == 1 else 0
		x.tag = String(q.get("PawnTag", ""))
		x.combat_event = String(q.get("CombatEvent", "")) if i == 0 else ""
		x.death_event = String(q.get("DeathEvent", ""))
		add_child(x)
		x.put(place(p["Location"]) + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (1.6 if file == "reetou" else 0.6) * sqrt(i))
		x.face_way(heading(p.get("Rotation", [0, 0, 0])))
		all.append(x)
		if later_map and x.tag:
			people[x.tag.to_lower()] = x
		if x.team == 0 and p.get("SuggestedSquadScript"):         # one of them who helps: he does what the map tells him
			mission.give(x, String(p["SuggestedSquadScript"]))
	if all and all[0].team == 1:
		all[0].awake = true                                     # and so all of them: they come looking, or the last one would sit behind a crate for ever
	say("reetoualert1" if file == "reetou" else "rep_alert1", place(p["Location"]), -4.0, 1.0, 0.0, 14.0)
	return all


func person(tag: String) -> Node3D:
	var who: Variant = people.get(tag.to_lower().replace("'", "").replace("jack oneill", "oneill"))
	return who if is_instance_valid(who) else null


func full_name(tag: String) -> String:
	return {"oneill": "O'Neill", "tealc": "Teal'c", "carter": "Carter", "jackson": "Daniel", "grey": "Grey", "gray": "Grey", "prime": "First Prime", "female_doctor": "Dr. Fraiser", "leader": "Haaken leader", "colonelganesford": "Colonel Ganesford"}.get(tag.to_lower(), tag.capitalize())


## A place on the ground beside the player for one of the squad.
## A way through the map takes some milliseconds to find. People do it one after the other, never two in neighbouring steps.
func may_search() -> bool:
	var now := Engine.get_physics_frames()
	if now < searched + 3:
		return false
	searched = now
	return true


func beside(i: int) -> Vector3:
	if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) == 0:
		return player.global_position + Vector3.UP * 0.6
	var map := get_world_3d().navigation_map
	var by := Vector3([-1.7, 1.7, 0.2][i % 3], 0, [1.6, 1.9, 3.2][i % 3])
	var first := NavigationServer3D.map_get_closest_point(map, player.global_position + Basis(Vector3.UP, player.yaw) * by)
	for more_ in [0.0, 1.5, 3.0, 4.5]:                        # beside the vehicle they got out of, not in it
		for turn in ([0.0] if more_ == 0.0 else [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]):
			var at := NavigationServer3D.map_get_closest_point(map, player.global_position + Basis(Vector3.UP, player.yaw + turn) * (by + by.normalized() * more_))
			if absf(at.y - player.global_position.y) < 3.0 and not cars.any(func(c): return c.covers(at)):
				return at + Vector3.UP * 0.6
	return first + Vector3.UP * 0.6


func in_view(at: Vector3) -> bool:
	var c := get_viewport().get_camera_3d()
	return c and c.is_position_in_frustum(at + Vector3.UP) and clear(c.global_position, at + Vector3.UP * 1.5)


func clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()


## Where a part is, as seen from something above it.
func under(m: Node3D, top: Node) -> Transform3D:
	var by := m.transform
	var up: Node = m.get_parent()
	while up != top and up is Node3D:
		by = up.transform * by
		up = up.get_parent()
	return by


func bounds(node: Node3D) -> AABB:
	var out := AABB()
	for m in meshes(node):
		var by: Transform3D = m.transform
		var up: Node = m.get_parent()
		while up != node and up is Node3D:
			by = up.transform * by
			up = up.get_parent()
		out = by * m.get_aabb() if out.size == Vector3.ZERO else out.merge(by * m.get_aabb())
	return out


## Where vehicles end, in the map's own units: the middle of a wall that only they meet, and half its size. A way that gets too low for them would wedge them in.
const CARS_END := {"M02D": [[[17920, 10420, -9150], [900, 20, 500]]]}


func place_cars() -> void:
	for w in CARS_END.get(MAP, []):
		var body := StaticBody3D.new()
		body.collision_layer = 64
		body.collision_mask = 0
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(w[1][0], w[1][2], w[1][1]) * 0.02
		c.shape = b
		body.add_child(c)
		add_child(body)
		body.global_position = place(w[0])
	for a in actors.values():
		if a["class"] in ["Hummvee", "Semektet"] and not waves and not (later_map and a["properties"].get("bHidden", false) and not a["properties"].has("Tag")):
			var c := CharacterBody3D.new()
			c.set_script(load("res://car.gd"))
			c.main = self
			c.kind = a["class"]
			c.model = copy_of("hummer" if a["class"] == "Hummvee" else "semektet")
			c.enter_event = a["properties"].get("EventEnterVehicle", "")
			c.exit_event = a["properties"].get("EventExitVehicle", "")
			add_child(c)
			for m in meshes(c.model):
				m.layers = 2 | 4
			c.global_position = place(a["properties"]["Location"])
			c.rotation.y = heading(a["properties"].get("Rotation", [0, 0, 0])) - PI / 2
			c.set_meta("tag", a["properties"].get("Tag", ""))
			c.set_meta("name", a["name"])
			cars.append(c)


func ride(on: bool) -> void:
	for i in squad.size():
		var who: Node3D = squad[i]
		who.visible = not on
		who.leave_cover()
		who.process_mode = PROCESS_MODE_DISABLED if on else PROCESS_MODE_INHERIT
		if on:
			who.remove_from_group("team0")
		else:
			who.add_to_group("team0")
			who.put(beside(i))


func bolt(who: Node3D, from: Vector3, way: Vector3, kind := "staff") -> Node3D:
	if not is_instance_valid(who):
		return null
	var b := Node3D.new()
	b.set_script(load("res://bolt.gd"))
	b.main = self
	b.owner_ = who
	b.kind = kind
	b.team = who.team
	b.way = way
	add_child(b)
	b.global_position = from
	if Kinds.BOLTS.has(kind):
		say(Kinds.BOLTS[kind]["fire"], from, -3.0, randf_range(0.95, 1.05), 0.0, 26.0 if Kinds.BOLTS[kind].has("blast") else 14.0)
		fx.flash(from, Kinds.BOLTS[kind]["glow"], 4.0, 0.12)
		return b
	say("zatfire" if kind == "zat" else "stafffire", from, -2.0, randf_range(0.96, 1.04), 0.0, 14.0)
	fx.flash(from, Color(0.4, 0.65, 1.0) if kind == "zat" else Color(1, 0.6, 0.2), 4.0, 0.15)
	return b


func bullet(who: Node3D, mouth: Vector3, from: Vector3, way: Vector3, damage: float, reach: float) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * reach, 1 | (4 if who.team == 0 else 2 | 16)))
	var end: Vector3 = hit["position"] if hit else from + way * reach
	fx.muzzle(mouth, way, who)
	fx.tracer(mouth, end)
	if hit and hit["collider"].has_method("hurt"):
		if "struck" in hit["collider"]:
			hit["collider"].struck = hit["position"]
		hit["collider"].hurt(damage, way, who)
	elif hit:
		fx.impact(hit)


# ---- what a script may do to things

func tagged(tag: String) -> Array:
	return mission.by_tag.get(tag.to_lower(), [])


## Everybody of that name: a squad may have one name for all.
func crowd(tag: String) -> Array:
	var low := tag.to_lower()
	var out := get_tree().get_nodes_in_group("people").filter(func(w): return w != player and String(w.get("tag")).to_lower() == low and low != "")
	var one := person(tag)
	if one and not one in out:
		out.append(one)
	return out


func car_by(tag: String) -> Node3D:
	for c in cars:
		if String(c.get_meta("tag", "")).to_lower() == tag.to_lower():
			return c
	return null


func has_sound(name_: String) -> bool:
	return heard_of.has(name_.to_lower())


## The ground under a place, or the place itself.
func floor_under(at: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 5.0, 1))
	return hit["position"] if hit else at


func remove(tag: String) -> void:
	drills = drills.filter(func(d): return d["tag"] != tag.to_lower())
	for a in tagged(tag):
		if nodes.has(a["name"]):
			shown(a["name"], false)
		stop_loop(a["name"])
	for who in crowd(tag) if later_map else [person(tag)]:
		if who and who != player and not who in squad:
			who.queue_free()


func show_tag(tag: String, on: bool) -> void:
	for who in crowd(tag) if later_map else []:
		who.visible = on
		if who in squad:                                        # away with him or here again, as the script wants it
			who.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	for a in tagged(tag):
		var s: Dictionary = mission.state.get(a["name"], {})
		if s.has("node") and is_instance_valid(s["node"]):
			s["node"].visible = on
		if devices.turrets.has(a["name"]):
			devices.turrets[a["name"]].visible = on
			devices.turrets[a["name"]].collision_layer = 1 if on else 0
		if nodes.has(a["name"]):
			shown(a["name"], on)


func stop_loop(name_: String) -> void:
	if loops.has(name_):
		loops[name_].queue_free()
		loops.erase(name_)


func ambience(tag: String, sound: String, by: Dictionary) -> void:
	for a in (tagged(tag) if tag else [by]):
		stop_loop(a["name"])
		if sound and a["properties"].has("Location"):
			loop_at(a["name"], sound, place(a["properties"]["Location"]), 9.0)


func loop_at(name_: String, sound: String, at: Vector3, reach: float, volume := -12.0) -> void:
	var s := sound_named(sound)
	if not s:
		return
	s = s.duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	var out := AudioStreamPlayer3D.new()
	out.stream = s
	out.volume_db = volume + evened(sound)
	out.max_db = clampf(out.volume_db, -24.0, 6.0)
	out.bus = "Effects"
	out.unit_size = reach / 3.0
	out.max_distance = reach * 5.0
	add_child(out)
	out.global_position = at
	out.play()
	loops[name_] = out


func sound_named(name_: String) -> AudioStreamWAV:
	var low := name_.to_lower()
	if not sounds.has(name_) and not sounds.has(low) and heard_of.has(low):
		sounds[low] = AudioStreamWAV.load_from_file(content.path_join("sounds/" + heard_of[low]))
	return sounds.get(name_, sounds.get(low))


func speech(name_: String) -> AudioStreamWAV:
	var file := content.path_join("speech/" + name_ + ".wav")
	return AudioStreamWAV.load_from_file(file) if FileAccess.file_exists(file) else null


## The map's fires, smokes and sprays, and the sounds that belong to places.
func fires() -> void:
	for a in actors.values():
		var p: Dictionary = a["properties"]
		if a["class"] == "Emitter" and p.get("Tag", "Emitter") == "Emitter":
			effect(a["name"])
		if p.get("AmbientSound") and p.has("Location") and not waves:
			loop_at(a["name"], Mission.object(p["AmbientSound"]).get_extension().to_lower(), place(p["Location"]), maxf(p.get("SoundRadius", 64.0) / 25.0, 6.0), -14.0)


func effect(name_: String) -> void:
	var p: Dictionary = actors[name_]["properties"]
	if burning(p):
		return
	for ref in p.get("Emitters", []):
		var e: Dictionary = actors.get(Mission.object(ref), {})
		var picture := String(more["effects"].get(Mission.object(ref), ""))
		if e.is_empty() or picture == "" or e["properties"].get("Disabled", false):
			continue
		if not pictures.has(picture):
			looks.need([picture])
			var file := content.path_join(MAP + "/textures/" + picture + ".png")
			if looks.textures.has(picture + "_c"):              # enlarged, by tools/enhance.py --effects
				pictures[picture] = looks.textures[picture + "_c"]
			elif FileAccess.file_exists(file):
				var i := Image.load_from_file(file)
				i.generate_mipmaps()
				pictures[picture] = ImageTexture.create_from_image(i)
		if pictures.has(picture):
			fx.source(e["properties"], pictures[picture], place(p["Location"]))


## Where the map has pictures of a fire there is a real one: in its basin, if it has one, and as big as the pictures are.
func burning(p: Dictionary) -> bool:
	var size := 0.0
	for ref in p.get("Emitters", []):
		var picture := String(more["effects"].get(Mission.object(ref), "")).to_lower()
		if picture.contains("gen_fire_") and actors.has(Mission.object(ref)):
			var e: Dictionary = actors[Mission.object(ref)]["properties"]
			if not e.get("Disabled", false):
				size = maxf(size, fx.span(e, "StartSizeRange", "X", Vector2(100, 100)).y / 100.0)
	if size == 0.0:
		return false
	var at := place(p["Location"])
	var space := get_world_3d().direct_space_state
	var floor_at := func(where: Vector3) -> float:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(where + Vector3.UP * 0.45, where + Vector3.DOWN * 0.5, 1))
		return hit["position"].y if hit else -INF
	var base: float = floor_at.call(at)
	var basin := 0.0
	if base > -INF:
		at.y = base
		var reach := []                                          # how far the basin goes, each way
		for i in 12:
			var r := 0.0
			while r < 0.5 and absf(floor_at.call(at + Vector3(r + 0.03, 0, 0).rotated(Vector3.UP, i * TAU / 12)) - base) < 0.03:
				r += 0.03
			reach.append(r)
		var middle := Vector3.ZERO                               # the pictures do not always stand in the middle of it
		for i in 12:
			middle += Vector3(reach[i], 0, 0).rotated(Vector3.UP, i * TAU / 12) / 6.0
			basin += reach[i] / 12.0
		if basin < 0.4:
			at += middle.limit_length(0.15)
	var fire := Node3D.new()
	fire.set_script(load("res://fire.gd"))
	fire.tall = size * 1.45
	fire.wide = clampf(basin * 0.9, size * 0.24, size * 0.36)
	add_child(fire)
	fire.global_position = at
	fire.build(minf(basin, 0.45))
	fire.take(get_children())
	print("fire at %s: %.2f high, %.2f wide, basin %.2f, %d lamps" % [at, fire.tall, fire.wide, basin, fire.lamps.size()])
	return true


## Volume is against one loudness that all recordings are brought to; `reach` is how far it goes before it gets quieter.
func say(name_: String, at: Vector3, volume := -8.0, pitch := 1.0, longest := 0.0, reach := 10.0, bus := "Effects") -> AudioStreamPlayer3D:
	if not sound_named(name_):
		return null
	var s := AudioStreamPlayer3D.new()
	s.stream = sound_named(name_)
	s.volume_db = volume + evened(name_)
	s.max_db = clampf(s.volume_db, -24.0, 6.0)               # else whatever is near comes at +3 dB, however quiet it was meant
	s.pitch_scale = pitch
	s.unit_size = reach
	s.bus = bus
	add_child(s)
	s.global_position = at
	s.play()
	s.finished.connect(s.queue_free)
	if longest > 0:
		var end := s.create_tween()                             # its own, so that it goes when the sound does
		end.tween_interval(longest)
		end.tween_callback(s.queue_free)
	return s


func evened(name_: String, said := false) -> float:
	var is_: float = loudness.get(("speech/" if said else "sounds/") + name_, loudness.get(("speech/" if said else "sounds/") + name_.to_lower(), -14.0))
	return clampf(-13.0 - is_, -8.0, 14.0) if said else clampf(-14.0 - is_, -9.0, 8.0)


## Effects step back while somebody speaks, and the whole never clips.
func mixer() -> void:
	if AudioServer.get_bus_index("Effects") >= 0:
		return
	for n in ["Voice", "Effects", "Music"]:
		if AudioServer.get_bus_index(n) >= 0:
			continue
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	var back := AudioEffectCompressor.new()
	back.sidechain = "Voice"
	back.threshold = -32.0
	back.ratio = 2.2
	back.attack_us = 20000.0
	back.release_ms = 350.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), back)
	var under := AudioEffectCompressor.new()                  # the music steps well back while someone speaks
	under.sidechain = "Voice"
	under.threshold = -40.0
	under.ratio = 3.5
	under.attack_us = 15000.0
	under.release_ms = 700.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), under)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	if OS.has_environment("SG1_STEMS"):                      # for tests: each bus is kept as a file of its own
		for n in ["Voice", "Effects", "Music"]:
			var r := AudioEffectRecord.new()
			AudioServer.add_bus_effect(AudioServer.get_bus_index(n), r)
			r.set_recording_active(true)
		get_tree().create_timer(float(OS.get_environment("SG1_STEMS")), true, false, true).timeout.connect(keep_stems)


func keep_stems() -> void:
	if OS.has_environment("SG1_STEMS"):
		for n in ["Voice", "Effects", "Music"]:
			var i := AudioServer.get_bus_index(n)
			for e in AudioServer.get_bus_effect_count(i):
				var r := AudioServer.get_bus_effect(i, e) as AudioEffectRecord
				if r and r.is_recording_active():
					var got := r.get_recording()
					r.set_recording_active(false)
					if got:
						got.save_to_wav(OS.get_environment("SG1_TEST").path_join(n + ".wav"))


## A cry of a Jaffa's voice ("attack", "wounded" or "dying"). None comes again before all the others of its kind have been heard.
func cry(voice: String, what: String) -> String:
	var key := voice + "_" + what
	var left: Array = cries.get(key, [])
	if left.is_empty():
		left = heard_of.keys().filter(func(k): return k.begins_with(key)) if voice in ["haaken", "kull"] else sounds.keys().filter(func(k): return k.begins_with(key))
		if voice == "lija" and what == "attack":                  # "Jaffa, kree!" is one cry among the many, in one of its three takes
			left.append("lija_spotenemy_ge_c_01" + ["a", "b", "c"].pick_random())
		left.shuffle()
		if left.size() > 1 and left.back() == cried.get(key):
			left.push_front(left.pop_back())
		cries[key] = left
	if left.is_empty():
		return ""
	cried[key] = left.pop_back()
	if OS.has_environment("SG1_TEST"):
		print("cry ", cried[key], "" if sound_named(cried[key]) else ", which is missing")
	return cried[key]


## A Jaffa has seen somebody. One calls for all who see them at the same moment, as in the original.
func shout(who: Node3D) -> void:
	if Time.get_ticks_msec() < shout_after:
		return
	shout_after = Time.get_ticks_msec() + 2500
	say(cry(who.voice, "attack"), who.global_position, -3.0, 1.0, 0.0, 12.0, "Voice")


## What the team calls out in a fight, in the original's words: one at a time, and never over the story.
func bark(who: Node3D, what: String, chance := 1.0, sure := false) -> void:
	if front or bark_wait > 0 and not sure or mission.talking > 0 or mission.scene_on or randf() > chance or not is_instance_valid(who):
		return
	var short := "on" if who == player else String({"carter": "ca", "tealc": "te", "teal'c": "te", "jackson": "ja", "daniel": "ja"}.get(String(who.tag).to_lower(), ""))
	if short == "":
		return
	var list := sounds.keys().filter(func(k): return k.begins_with(short + "_" + what))
	if list.is_empty():
		return
	bark_wait = randf_range(5.0, 9.0)
	var n: String = list.pick_random()
	var s := say(n, who.global_position + Vector3.UP * 1.6, 0.0, 1.0, 0.0, 14.0, "Voice")
	if s and who.face:
		who.speak(n, s.stream)
	if OS.has_environment("SG1_TEST"):
		print("bark ", n)


func next_wave() -> void:
	wave += 1
	var far := starts.filter(func(s): return s["at"].distance_to(player.global_position) > 14.0)
	far.shuffle()
	for i in mini(1 + wave, far.size()):
		spawn_jaffa(far[i]["at"], wave > 1)
	note("Wave %d" % wave)


func note(text: String, time := 3.0) -> void:
	var lines := [""]                                         # what is long goes on below, or its ends would lie outside the picture
	for w in text.split(" "):
		if lines[-1].length() + w.length() > 62:
			lines.append("")
		lines[-1] += ("" if lines[-1] == "" else " ") + w
	hud["note"].text = "\n".join(lines)
	hud["note"].modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(time)
	t.tween_property(hud["note"], "modulate:a", 0.0, 0.6)


# ---- the screen

func label(size: int, preset: Control.LayoutPreset, at: Vector2, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = align
	hud["layer"].add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	l.position += at
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	return l


func make_hud() -> void:
	hud["layer"] = CanvasLayer.new()
	add_child(hud["layer"])
	screen = Control.new()
	screen.set_script(load("res://screen.gd"))
	screen.main = self
	hud["layer"].add_child(screen)
	mini_map = Control.new()
	mini_map.set_script(load("res://minimap.gd"))
	mini_map.main = self
	screen.add_child(mini_map)
	team_view = Control.new()
	team_view.set_script(load("res://team.gd"))
	team_view.main = self
	screen.add_child(team_view)
	var boss_view := Control.new()
	boss_view.set_script(load("res://boss.gd"))
	boss_view.main = self
	boss_view.name = "Bosses"
	screen.add_child(boss_view)
	hud["use"] = label(24, Control.PRESET_CENTER_BOTTOM, Vector2(0, -250), HORIZONTAL_ALIGNMENT_CENTER)
	hud["use"].modulate.a = 0.0                              # drawn by the screen, with the key as a key
	hud["note"] = label(36, Control.PRESET_CENTER_TOP, Vector2(0, 110), HORIZONTAL_ALIGNMENT_CENTER)
	hud["rate"] = label(18, Control.PRESET_TOP_LEFT, Vector2(272, 28))
	var over := CanvasLayer.new()
	over.layer = 5
	over.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(over)
	lost = CanvasLayer.new()
	lost.set_script(load("res://lost.gd"))
	lost.main = self
	add_child(lost)
	options = Control.new()
	options.set_script(load("res://options.gd"))
	options.main = self
	options.changed.connect(apply)
	options.go_on.connect(menu.bind(false))
	over.add_child(options)
	options.hide()
	photo = Control.new()                                     # after the settings: it hears the keys first
	photo.set_script(load("res://photo.gd"))
	photo.main = self
	over.add_child(photo)
	if not brief:
		note("Esc or Start: controls and settings", 6.0)


func menu(on: bool) -> void:
	if not begun:                                            # still loading
		return
	if front:
		title.show_options(on)
		return
	if lost.on:                                              # that has a menu of its own
		return
	paused_by_menu = on
	get_tree().paused = on
	options.visible = on
	if on:
		options.resume.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not front and not OS.has_environment("SG1_TEST"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Session.close(get_tree())
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not front and player and options and not photo.on and not OS.has_environment("SG1_TEST"):
		menu(true)


func _process(delta: float) -> void:
	if not player or get_tree().paused:
		return
	keep_clear()
	keep_pace(delta)
	bark_wait -= delta
	hud["rate"].text = "%d" % Engine.get_frames_per_second()
	fx.dust.global_position = ears() if front else player.global_position + Vector3.UP * 1.5
	lamp_wait -= delta
	if lamp_wait <= 0:
		lamp_wait = 0.5
		choose_lamps()
	ease_shadows(delta)
	hud["use"].text = ""
	reach_for = ""
	if front:
		return
	if player.health > 0:
		serve_uses()
		serve_pickups(delta)
		serve_order(delta)
		serve_cover()
	if waves and get_tree().get_nodes_in_group("jaffa").all(func(j): return j.stunned):
		wait -= delta
		if wait <= 0:
			wait = 5.0
			next_wave()


## Whoever is so close to the camera that it would look into them, or stands between it and the player, fades.
var watch := OS.has_environment("SG1_TEST")                # for tests: how often someone hides the player
var in_way := 0
var hides := 0
var frames_seen := 0


func keep_clear() -> void:
	var c := get_viewport().get_camera_3d()
	if not c:
		return
	var own: bool = c == player.camera
	var eye := c.global_position
	var head: Vector3 = player.global_position + Vector3.UP * player.eyes
	for who in get_tree().get_nodes_in_group("people"):
		if who == player and player.inside > 0.0:             # on the way into his eyes he fades himself
			continue
		if who.global_position.distance_squared_to(eye) > 25.0:
			who.fade(0.0)
			continue
		var low: Vector3 = who.global_position
		var high := low + Vector3.UP * (1.15 if who.crouched else 1.7)
		var d := Geometry3D.get_closest_point_to_segment(eye, low, high).distance_to(eye)
		var gone := 1.0 - (smoothstep(0.45, 0.8, d) if who == player or not own else smoothstep(0.8, 1.5, d))
		if own and who != player and not player.car:
			var two := Geometry3D.get_closest_points_between_segments(low, high, eye, head)
			if two[1].distance_to(head) > 0.45:
				gone = maxf(gone, (1.0 - smoothstep(0.35, 0.7, two[0].distance_to(two[1]))) * 0.85)
		if watch and own and who != player and not player.car:
			var line := Geometry3D.get_closest_points_between_segments(low, high, eye, head)
			if line[0].distance_to(line[1]) < 0.35 and line[1].distance_to(head) > 0.45:
				in_way += 1
				hides += 1 if gone < 0.5 else 0
		who.fade(gone)
	if watch and own:
		frames_seen += 1
		if frames_seen % 600 == 0:
			print("piece view: in %d frames someone stood before the camera in %d and was not faded in %d" % [frames_seen, in_way, hides])


## A scene is skipped by holding the key for two seconds, so that nobody does it by accident; the screen shows how far it is. Let go, it begins again;
## held on, the next part of the scene is skipped in the same way.
const SKIP := 2.0
var skip_held := 0.0


func hold_to_skip() -> void:
	if mission.skip or not Input.is_action_pressed("jump"):
		skip_held = 0.0
		return
	skip_held += get_process_delta_time()
	if skip_held >= SKIP:
		skip_held = 0.0
		mission.skip = true


func serve_uses() -> void:
	if mission.scene_on:
		hold_to_skip()
		return
	skip_held = 0.0
	var press := Input.is_action_just_pressed("use")
	if player.car:
		hud["use"].text = "stopping" if player.wants_out else "E / Y   get out" if absf(player.car.speed) < 4.0 else ""
		if press:
			player.wants_out = true
		if player.wants_out and absf(player.car.speed) < 1.0:
			player.leave_car()
		return
	var a: Dictionary = mission.nearest_switch()
	if a:
		hud["use"].text = "E / Y   " + ("use the crystal" if waves else String(a["properties"].get("InteractionText", "to use it")))
		if press:
			mission.use(a)
		return
	if devices.work:
		return
	if player.post:
		hud["use"].text = "E / Y   leave the " + player.post.FORM[player.post.file]["name"]
		if press:
			player.leave_post()
		return
	var gun: Node3D = devices.near_turret(player.global_position)
	if gun:
		hud["use"].text = "E / Y   use the " + gun.FORM[gun.file]["name"]
		if press:
			player.take_post(gun)
		return
	for c in cars:
		if c.global_position.distance_to(player.global_position) < c.long * 0.5 + 1.9 and c.visible and not c.get_meta("locked", false):
			hud["use"].text = "E / Y   drive the " + ("Humvee" if c.kind == "Hummvee" else "Semekhtet")
			if press:
				player.enter_car(c)
			return
	serve_loose(press)


## Weapons that lie about: of a kind that he has he takes the rounds in passing, a new one with the key.
var loose := []
var reach_for := ""                                        # the one before him, for the screen


func let_lie(who: Node3D) -> void:
	var kind: String = {"staff": "staff", "p90": "p90"}.get(who.arm_kind, "")
	if kind and who.doll and who.doll.weapon:
		loose.append({"kind": kind, "node": who.doll.weapon, "doll": who.doll, "rounds": 25 if kind == "p90" else 0})
	if who.team == 1 and who.arm_kind == "staff" and who.set_ == "jaffa" and randf() < 0.35:      # some have a Zat at the belt
		lay_down("zat", who.global_position + Vector3.UP * 0.95 + who.global_basis.x * 0.3)


func lay_down(kind: String, at: Vector3) -> void:
	var b := RigidBody3D.new()
	b.mass = 1.5
	b.collision_layer = 0
	b.collision_mask = 1
	b.continuous_cd = true
	b.angular_damp = 1.5
	add_child(b)
	b.global_position = at
	var g := copy_of(kind)
	b.add_child(g)
	if kind == "zat":
		fold(g, 1.0)
	var box := AABB()
	var first_ := true
	for m in meshes(g):
		var one: AABB = b.global_transform.affine_inverse() * m.global_transform * m.mesh.get_aabb()
		box = one if first_ else box.merge(one)
		first_ = false
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = (box.size * 0.8).max(Vector3.ONE * 0.04)
	c.shape = s
	b.add_child(c)
	g.position -= box.get_center()
	b.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	b.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	loose.append({"kind": kind, "node": b, "doll": null, "rounds": Arsenal.ALL[kind].get("clip", 0) if not Arsenal.ALL[kind].has("refill") else 0})
	if loose.size() > 40:
		for l in loose:
			if l["doll"] == null and is_instance_valid(l["node"]) and l["node"] != b and not in_view(l["node"].global_position):
				l["node"].queue_free()
				break


func serve_loose(press: bool) -> void:
	reach_for = ""
	loose = loose.filter(func(l): return is_instance_valid(l["node"]) and not l["node"].is_queued_for_deletion())
	var best := {}
	var near_ := 1.9
	for l in loose:
		var d: float = l["node"].global_position.distance_to(player.global_position + Vector3.UP * 0.3)
		if player.kit.has(l["kind"]):
			if d < 1.3 and l["rounds"] > 0 and player.pick_up(l["kind"], l["rounds"]):
				gone(l)
		elif d < near_:
			near_ = d
			best = l
	var from_map := {}
	for p in pickups:
		if rail(p["on"]) and not movers[p["on"]][0]["open"]:
			continue
		if p["back"] <= 0 and Arsenal.LYING.has(p["kind"]) and not player.kit.has(Arsenal.LYING[p["kind"]]):
			var d: float = p["at"].distance_to(player.global_position + Vector3.UP * 0.8)
			if d < near_:
				near_ = d
				from_map = p
				best = {"kind": Arsenal.LYING[p["kind"]]}
	if best.is_empty():
		return
	reach_for = best["kind"]
	hud["use"].text = "E / Y   pick up the " + Arsenal.ALL[reach_for]["name"]
	if press and player.pick_up(reach_for, 0):
		if from_map:
			taken(from_map)
		else:
			gone(best)


## The weapon of a body that vanishes lies on, still to be picked up.
func leave(node: Node3D, doll: Node3D) -> void:
	node.reparent(self)
	for l in loose:
		if l["node"] == node:
			l["doll"] = null


func gone(l: Dictionary) -> void:
	if l["doll"] and is_instance_valid(l["doll"]):
		l["doll"].weapon = null
		l["doll"].held = null
	l["node"].queue_free()


func taken(p: Dictionary) -> void:
	p["node"].queue_free()
	p["node"] = null
	p["back"] = INF if p["on"] else 30.0
	mission.fire(p["event"])


func serve_pickups(delta: float) -> void:
	for d in drills:
		if rail(d["on"]):
			d["at"] = rail(d["on"]).global_position + d.get_or_add("off", d["at"] - rail(d["on"]).global_position)
	for p in pickups:
		if p["back"] > 0:
			p["back"] -= delta
			continue
		if not p["node"] and Arsenal.LYING.has(p["kind"]):
			var turn := Node3D.new()
			add_child(turn)
			var g := copy_of({"disruptor": "p90"}.get(Arsenal.LYING[p["kind"]], Arsenal.LYING[p["kind"]]))      # the original lays a P90 there
			if Arsenal.LYING[p["kind"]] == "zat":
				fold(g, 1.0)
			turn.add_child(g)
			for m in meshes(g):
				m.layers = 1
			var down_ := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p["at"] + Vector3.UP * 0.3, p["at"] + Vector3.DOWN * 3.0, 1))
			turn.global_position = p["at"] if p["on"] else (down_["position"] if down_ else p["at"]) + Vector3.UP * 0.75
			if p["kind"] == "StaffWeaponPickup":
				g.rotation.z = 0.35
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.86, 0.6)
			l.light_energy = 0.8
			l.omni_range = 2.2
			turn.add_child(l)
			l.position = Vector3(0, 0.5, 0)
			p["at"] = turn.global_position
			p["node"] = turn
		if not p["node"] and p["kind"] == "HealthPickup":
			var kit := copy_of("medkit")                             # tools/medkit.py; it stands on the ground, a little aslant, and shimmers so that one finds it
			add_child(kit)
			for m in meshes(kit):
				m.layers = 1
			var floor_ := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p["at"] + Vector3.UP * 0.3, p["at"] + Vector3.DOWN * 3.0, 1))
			kit.global_position = p["at"] if p["on"] or not floor_ else floor_["position"]
			kit.rotation.y = hash(p["at"]) % 628 / 100.0
			for side in [-1.0, 1.0]:
				var glow := OmniLight3D.new()
				glow.light_color = Color(1.0, 0.82, 0.74)
				glow.light_energy = 0.7
				glow.omni_range = 1.8
				kit.add_child(glow)
				glow.position = Vector3(0, 0.55, side * 0.6)
			p["at"] = kit.global_position + Vector3.UP * 0.3
			p["node"] = kit
		if not p["node"]:
			var ball := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.3, 0.2, 0.3)
			var m := StandardMaterial3D.new()
			m.emission_enabled = true
			m.emission = {"ShieldPickup": Color(0.2, 0.5, 1.0)}.get(p["kind"], Color(0.1, 0.9, 0.2))
			m.albedo_color = m.emission
			mesh.material = m
			ball.mesh = mesh
			add_child(ball)
			ball.global_position = p["at"]
			p["node"] = ball
		if rail(p["on"]):                                        # on its tray, as it lies there
			p["at"] = rail(p["on"]).global_position + p.get_or_add("off", p["at"] - rail(p["on"]).global_position)
			p["node"].global_position = p["at"]
			var along: Vector3 = Vector3.UP.cross(movers[p["on"]][0]["by"]).normalized()      # on its side, along the tray
			p["node"].global_position += Vector3.UP * 0.03
			p["node"].basis = Basis(along, Vector3.UP.cross(along), Vector3.UP)
			continue
		if p["kind"] != "HealthPickup":
			p["node"].rotate_y(delta)
		if p["at"].distance_to(player.global_position + Vector3.UP * 0.8) < 1.6 and (not Arsenal.LYING.has(p["kind"]) or player.kit.has(Arsenal.LYING[p["kind"]])) and player.take(p["kind"]):
			taken(p)

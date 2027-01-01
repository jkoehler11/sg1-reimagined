extends Control
const Session := preload("res://session.gd")
const Loading := preload("res://loading.gd")
## The main menu: the original's frame, window, places of the buttons and music. Behind it runs the original's own scene, the map
## `MainMenu`: the gate room, seen from the control room, and between its places, in an order of chance, the two scenes with ships of the prologue (menu_ships.gd). Without these
## exported, a plain list.

const PARTS := {"PROLOGUE": "Prologue: Anubis", "HOMECOMING": "Prologue: The way home", "M00": "Tutorial: Stargate Command", "SOS": "Mission 1: Thor's call for help", "M01A": "Mission 1: Replicator Attack", "BRIEFING": "Mission 2: Briefing", "M02A": "Mission 2: Poocha Pyramid", "M02B": "Mission 2: The second dig", "M02C": "Mission 2: Teopal", "M02D": "Mission 2: The artifact", "VISIONS": "Mission 2: Daniel's visions", "SHIFU": "Mission 2: Shifu", "AWAKE": "Mission 2: Back in the briefing", 
	"DEPART": "Mission 3: Through the gate", "M03A": "Mission 3: The Silent Ship", "M04A": "Mission 4: The second piece, part 1", "M04B": "Mission 4: The second piece, part 2", "TELTAK": "Mission 4: Jacob's ship",
	"INTRUDERS": "Mission 5: Home again", "M05A": "Mission 5: Reetou Infiltration", "SIGHT": "Mission 5: Through the walls",
	"M06A": "Mission 6: The Alpha Site", "M07A": "Mission 7: The third piece, part 1", "M07B": "Mission 7: The third piece, part 2", "M07C": "Mission 7: The third piece, part 3", "M07D": "Mission 7: The third piece, part 4", "M07E": "Mission 7: The third piece, part 5", "FORKHEB": "Mission 7: Two days later", "KHEB": "Mission 7: Kheb",
	"M08A": "Mission 8: Siege of Hebridan", "M09A": "Mission 9: The Free Jaffa", "M10A": "Mission 10: Kelowna Invasion, part 1", "M10B": "Mission 10: Kelowna Invasion, part 2", "M10C": "Mission 10: Kelowna Invasion, part 3", "M10D": "Mission 10: Kelowna Invasion, part 4", "JONAS": "Mission 10: Jonas Quinn",
	"M11A": "Mission 11: Aboard the Ha'tak", "M12A": "Mission 12: The Shipyard, part 1", "M12B": "Mission 12: The Shipyard, part 2", "M12C": "Mission 12: The Shipyard, part 3", "M12D": "Mission 12: The Shipyard, part 4", "M12E": "Mission 12: The Shipyard, part 5", "M12F": "Mission 12: The Shipyard, part 6", "AUTOPILOT": "Mission 12: On the Tel'tak",
	"M13A": "Mission 13: Attack on the Tok'ra Base, part 1", "M13B": "Mission 13: Attack on the Tok'ra Base, part 2", "M13C": "Mission 13: Attack on the Tok'ra Base, part 3", "M13D": "Mission 13: Attack on the Tok'ra Base, part 4", "ANOTHER": "Mission 13: Another vision",
	"M14A": "Mission 14: Looking for Grey, part 1", "M14B": "Mission 14: Looking for Grey, part 2", "M14C": "Mission 14: Looking for Grey, part 3", "MESSAGE": "Mission 14: A message from Grey",
	"M15A": "Mission 15: The Moon Base, part 1", "M15B": "Mission 15: The Moon Base, part 2", "M15C": "Mission 15: The Moon Base, part 3", "M15D": "Mission 15: The Moon Base, part 4", "M15E": "Mission 15: The Moon Base, part 5", "M15F": "Mission 15: The Moon Base, part 6",
	"M16A": "Mission 16: Beta Site Evacuation, part 1", "M16B": "Mission 16: Beta Site Evacuation, part 2", "M16C": "Mission 16: Beta Site Evacuation, part 3", "M16D": "Mission 16: Beta Site Evacuation, part 4", "M16E": "Mission 16: Beta Site Evacuation, part 5", "M16F": "Mission 16: Beta Site Evacuation, part 6", "M16G": "Mission 16: Beta Site Evacuation, part 7",
	"M17A": "Mission 17: Attack on the SGC, part 1", "M17B": "Mission 17: Attack on the SGC, part 2", "M17D": "Mission 17: Attack on the SGC, part 3", "CAUTION": "Mission 17: Hammond's orders",
	"M18A": "Mission 18: Countdown, part 1", "M18B": "Mission 18: Countdown, part 2", "M18D": "Mission 18: Countdown, part 3", "TARTARUS": "Mission 18: The plan for Tartarus",
	"M19A": "Mission 19: Assault on Tartarus, part 1", "M19B": "Mission 19: Assault on Tartarus, part 2", "M19C": "Mission 19: Assault on Tartarus, part 3", "M19D": "Mission 19: Assault on Tartarus, part 4", "M19E": "Mission 19: Assault on Tartarus, part 5",
	"M20A": "Mission 20: Retrieving the Artifact, part 1", "M20B": "Mission 20: Retrieving the Artifact, part 2", "M20C": "Mission 20: Retrieving the Artifact, part 3", "M20D": "Mission 20: Retrieving the Artifact, part 4", "AMULET": "Mission 20: The amulet",
	"M21A": "Mission 21: The Haaken Ship, part 1", "M21B": "Mission 21: The Haaken Ship, part 2", "M21C": "Mission 21: The Haaken Ship, part 3", "M21D": "Mission 21: The Haaken Ship, part 4", "FINALE": "Mission 21: The end of the Haaken", "FAREWELL": "Mission 21: Back with Thor", "CODA": "Mission 21: Goodbye, General Hammond"}
const Chosen := preload("res://chosen.gd")
const Setup := preload("res://setup.gd")
const CAVE := "DM-Subterranean"
# Of the original's page, in parts of its 4:3 screen: left edge and top of each button, which follow the curve of the window.
const PLACES := [[0.465, 0.07], [0.515, 0.135], [0.555, 0.2], [0.58, 0.265], [0.595, 0.33], [0.603, 0.395], [0.606, 0.46]]
const WINDOW_TOP := 0.173
const GATE := [2181.0, 879.0, -7242.0]                      # the middle of the ring, in the game's units
const EYE := [2181.0, 3300.0, -7370.0]                      # behind the desks of the control room
const TALL := 55.0                                         # degrees from the lower to the upper edge
# First the control room, then the four other places the original has its cameras at (it takes one of the five at random and stays there), all turned to
# the gate: place, angle, and how far it drifts while it is shown.
const VIEWS := [[EYE, TALL, [0.0, -90.0, 0.0]], [[2810.0, 2594.0, -7431.0], 60.0, [-70.0, -60.0, 0.0]], [[1879.0, 3122.0, -7324.0], 60.0, [50.0, -40.0, 0.0]],
	[[1836.0, 1974.0, -7512.0], 75.0, [-20.0, 60.0, 30.0]], [[2820.0, 3300.0, -7313.0], 60.0, [-35.0, -50.0, 0.0]]]
const STAY := 14.0                                         # seconds; not while the gate dials or bursts
const SKIES := 75.0                                        # seconds each of these lasts
var ships: Node3D                                          # menu_ships.gd, when the prologue is there
var bag := []                                              # what is still to be shown, in an order of chance: a place in the gate room, or VIEWS.size() and one more for the ships
var view := 0
var seen_for := 0.0
var between := ColorRect.new()                             # the dark between two views
var changing := false
var main: Node3D
var eye: Camera3D
var tried := []                                            # for tests: another place and angle
var content: String = preload("res://where.gd").content()
var page := Control.new()
var window := Control.new()
var heading := Label.new()
var hint: Label                                            # fill() makes one for each page
var dark := ColorRect.new()
var pressed_ := false
var music := AudioStreamPlayer.new()
var click := AudioStreamPlayer.new()
var sheet: Control                                         # the buttons of the page that is up
var glass: TextureRect                                     # the window they stand in
var bar := Panel.new()                                     # the light that goes from button to button
var shine := ShaderMaterial.new()
var chosen: Button
var moves_ := {}
const SHINE := """shader_type canvas_item;
uniform float flash = 0.0;
uniform float shown = 0.0;
varying vec2 at;
void vertex() { at = UV; }
void fragment() {
	float x = at.x;
	float y = abs(at.y - 0.5) * 2.0;
	float body = (1.0 - smoothstep(0.0, 1.0, x)) * (1.0 - y * y * 0.55) * 0.42;
	float line = smoothstep(0.86, 0.97, y) * (1.0 - smoothstep(0.35, 1.0, x)) * 0.75;
	float mark = (1.0 - smoothstep(0.004, 0.011, x)) * 1.2;
	float sweep = exp(-pow((x - fract(TIME * 0.32) * 1.7 + 0.25) * 9.0, 2.0)) * (1.0 - y * 0.6) * 0.33;
	float breath = 0.86 + 0.14 * sin(TIME * 2.4);
	vec3 gold = mix(vec3(1.0, 0.62, 0.22), vec3(1.0, 0.9, 0.7), clamp(sweep * 2.0 + flash + mark, 0.0, 1.0));
	float a = (body + line + mark) * breath + sweep + flash * 0.75 * (1.0 - x * 0.6);
	COLOR = vec4(gold, clamp(a, 0.0, 1.0) * shown);
}"""


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(between)
	between.color = Color(0.0, 0.0, 0.0, 0.0)
	between.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	between.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(page)
	add_child(dark)
	dark.color = Color.BLACK
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dark.mouse_filter = MOUSE_FILTER_IGNORE
	if main.front:
		picture("MM_main_menu", page).set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	page.add_child(window)
	window.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	click.bus = "Effects"
	add_child(click)
	add_child(music)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color.WHITE
	bar.add_theme_stylebox_override("panel", plain)
	shine.shader = Shader.new()
	shine.shader.code = SHINE
	bar.material = shine
	page.add_child(heading)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78))
	heading.add_theme_constant_override("outline_size", 8)
	heading.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	resized.connect(fit)
	fit()
	if FileAccess.file_exists(content.path_join("menu/music.wav")):
		var tune := AudioStreamWAV.load_from_file(content.path_join("menu/music.wav"))
		tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tune.loop_end = int(tune.get_length() * tune.mix_rate)
		music.stream = tune
		loud(0.8)
		music.process_mode = Node.PROCESS_MODE_ALWAYS         # it plays while the scene behind the menu is loaded
		music.play()
	if Chosen.offer != "":
		to_come(Chosen.offer)
		Chosen.offer = ""
	else:
		home()
	if not main.front:
		ready_to_show()


## The page keeps the original's 4:3 and stands at the right edge; a wider screen shows more of the room at the left.
func fit() -> void:
	page.size = Vector2(minf(size.y * 4.0 / 3.0, size.x), size.y)
	page.position = Vector2(size.x - page.size.x, 0)
	heading.add_theme_font_size_override("font_size", int(size.y * 0.055))
	heading.position = Vector2(page.size.x * 0.04, size.y * 0.055)
	heading.size = Vector2(page.size.x * 0.92, size.y * 0.09)
	aim()


## From the control room to the gate, which stands in the middle of what the menu leaves free, however wide the screen is.
func aim() -> void:
	if not eye:
		return
	var from: Array = VIEWS[view][0].duplicate()
	var tall: float = VIEWS[view][1]
	for i in 3:
		from[i] += VIEWS[view][2][i] * (1.0 - exp(-seen_for / 25.0)) * 1.6
	if tried:
		from = tried.slice(0, 3)
		tall = tried[3]
	eye.fov = tall
	eye.look_at_from_position(main.place(from), main.place(GATE))
	var free := (page.position.x + page.size.x * 0.42) / size.x
	eye.rotate_y(-atan((1.0 - free) * tan(deg_to_rad(tall) / 2.0) * size.x / size.y))


func picture(name_: String, into: Control) -> TextureRect:
	var r := TextureRect.new()
	var file := content.path_join("menu/%s_hd.png" % name_)
	var i := Image.load_from_file(file if FileAccess.file_exists(file) else content.path_join("menu/%s.png" % name_))
	if name_ == "MM_main_menu":                                # a 4:3 page in a square picture: its last quarter is empty
		i = i.get_region(Rect2i(0, 0, i.get_width(), i.get_height() * 3 / 4))
	i.generate_mipmaps()
	r.texture = ImageTexture.create_from_image(i)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = MOUSE_FILTER_IGNORE
	into.add_child(r)
	return r


func loud(how: float) -> void:
	music.volume_db = linear_to_db(maxf(how * 0.6, 0.0001))


func _process(delta: float) -> void:
	if not eye or tried or OS.has_environment("SG1_GATE"):
		return
	seen_for += delta
	if in_space():
		get_tree().paused = true                                 # the gate room waits; closing the options would wake it
		if seen_for > SKIES or not main.options.values["views"]:
			change(next() if main.options.values["views"] else 0)
		ships_aim()
		return
	var gate: Node3D = main.gates.values()[0] if main.gates else null
	var several: bool = main.options.values["views"]
	if seen_for > STAY and several and not (gate and gate.busy > 0.0) or (view > 0 and not several):
		change(next() if several else 0)
	aim()


## The next view, through the dark; the menu itself stands above it and stays as it is.
func change(to: int) -> void:
	if changing:
		return
	changing = true
	var t := create_tween()
	t.tween_property(between, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func():
		turn_to(to)
		if OS.has_environment("SG1_TEST"):
			print("piece view %s" % ("ships %d" % (to - VIEWS.size()) if to >= VIEWS.size() else str(to))))
	t.tween_interval(0.12)
	t.tween_property(between, "color:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): changing = false)


func turn_to(to: int) -> void:
	seen_for = 0.0
	if to < VIEWS.size():
		view = to
		if in_space():
			get_tree().paused = false
			eye.current = true
	if ships:
		ships.show_(to - VIEWS.size() if to >= VIEWS.size() else -1)


## All of them come before one comes again, and none twice in a row.
func next() -> int:
	if bag.is_empty():
		bag = range(VIEWS.size() + (2 if ships else 0))
		bag.shuffle()
		if bag.back() == (VIEWS.size() + ships.scene if in_space() else view):
			bag.push_front(bag.pop_back())
	return bag.pop_back()


## What the menu opens with. Called when all is loaded.
func first() -> void:
	if main.options.values["views"] and (OS.has_environment("SG1_SKIES") or not OS.has_environment("SG1_TEST")):
		turn_to(next())


func in_space() -> bool:
	return ships != null and ships.scene >= 0


## The middle of the picture is where the menu leaves room, as in the gate room.
func ships_aim() -> void:
	var e: Camera3D = ships.space.eye
	e.look_at(ships.space.to_global(ships.eye_at), Vector3.UP)
	var free := (page.position.x + page.size.x * 0.42) / size.x
	e.rotate_object_local(Vector3.UP, -atan((1.0 - free) * tan(deg_to_rad(e.fov) / 2.0) * size.x / size.y))


func ready_to_show() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS                    # the gate room stands still while the ships are seen
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE                # the loading screen hides it
	if main.front:
		eye = Camera3D.new()
		eye.near = 0.05
		main.add_child(eye)
		eye.current = true
		aim()
	create_tween().tween_property(dark, "color:a", 0.0, 1.2)
	if OS.has_environment("SG1_TITLE"):
		test()


func there(map: String) -> bool:
	return exported(map) and not Chosen.missing(map)


## Whether the maps are there. Its pictures may not be built yet.
func exported(map: String) -> bool:
	if map in [main.PROLOGUE, "HOMECOMING"]:
		return main.has_prologue()
	if map in [main.BRIEFING, "DEPART"]:
		return main.has_briefing()
	if map == "SOS":
		return main.has_sos()
	if main.STAGED.has(map):
		return main.has_talk(map)
	return FileAccess.file_exists(content.path_join(map + "/level.gltf"))


func home(back := false) -> void:
	var last := Session.last()
	var list := []
	if last and there(last):
		list.append(["Continue", "The part played last: " + PARTS.get(last, "Crystal cave").trim_prefix("Mission 2: "), start.bind(last)])
	list.append(["Campaign", "The story: the prologue, the tutorial at Stargate Command, then all the missions", campaign])
	if there(CAVE):
		list.append(["Crystal Cave", "Hold out against waves of Jaffa", start.bind(CAVE)])
	if main.front:
		list.append(["Options", "Graphics, view, brightness and controls", main.menu.bind(true)])
	list.append(["Quit", "Leave the game", func(): Session.close(get_tree())])
	if not main.front and Setup.can():                       # started beside the setup, before anything was built
		list = [list.back()]
		if Setup.there():
			list.push_front(["Open the Setup", "The game is not built yet", Setup.open.bind(get_tree())])
		else:
			list[0][1] = "The game is not built yet. The setup does that."
	fill("MAIN MENU", list, back)


func campaign(back := false) -> void:
	var skip: bool = main.options != null and main.options.values["skip"] or not there("M00")
	fill("CAMPAIGN", [["New Campaign", "From the briefing before mission 2" if skip else ("Begins with the prologue, then the tutorial. Options has a switch to skip both." if there("PROLOGUE") else "Begins with the tutorial. Options has a switch to skip it."), start.bind(("BRIEFING" if there("BRIEFING") else "M02A") if skip else "PROLOGUE" if there("PROLOGUE") else "M00")],
		["Choose a Part", "The prologue, the tutorial, or any part of the missions", chapters], ["Back", "To the main menu", home.bind(true)]], back)


## What each entry of the list of missions says below it.
const ABOUT := {"P": "Anubis takes another world, and SG-1 comes home under fire", "T": "O'Neill's check-up and weapons training", "1": "Made for this remake: a ship overrun by Replicators",
	"2": "The first piece of the artifact, in the desert of Teopal",
	"3": "Made for this remake: an Asgard laboratory that no longer answers", "6": "Made for this remake: the refuge has to be emptied before it falls",
	"8": "Made for this remake: a city of towers under a mothership", "9": "Made for this remake: a hidden camp of rebel Jaffa has been found",
	"11": "Made for this remake: through the inside of a Goa'uld mothership",
	"4": "Cover the Humvee from the heights and get the second piece out", "5": "Made for this remake: enemies that only the torch can show", "7": "An abandoned city, its catacombs, and what guards them",
	"10": "The depots and mines of Kelowna under attack", "12": "Into the shipyard of Anubis", "13": "The tunnels of the Tok'ra are falling", "14": "Grey is missing, and the Haaken are not far", "15": "Undo what Anubis has built on the moon", "16": "Get everybody out of the Beta Site",
	"17": "Anubis's troops are in the mountain", "18": "The base has to be won back before time runs out", "19": "Anubis's own fortress", "20": "Back on the shipyard's world for the whole artifact", "21": "The end of the Haaken"}


## The mission that comes next is not built: the setup can add it, or the next one that is there is played.
func to_come(map: String) -> void:
	var n := Chosen.number(map)
	var list := []
	if Setup.there():
		list.append(["Add Mission %d" % n, "Not built yet. Closes the game and opens the setup, which can add it.", Setup.open.bind(get_tree())])
	var keys := PARTS.keys()
	for m in keys.slice(keys.find(map)):
		if Chosen.number(m) > n and there(m):
			list.append(["Mission %d Instead" % Chosen.number(m), mission_name(m), start.bind(m)])
			break
	list.append(["Main Menu", "The setup can add mission %d at any time." % n, home.bind(true)])
	fill("NEXT MISSION", list)


## Without the number and the part; talks take the name of the mission's first map.
func mission_name(map: String) -> String:
	var first := "M%02dA" % Chosen.number(map)
	return String(PARTS.get(first, PARTS[map])).get_slice(": ", 1).get_slice(", part", 0)


## A list that is longer than the window: some at a time.
func pages(name_: String, list: Array, to: Callable, at := 0) -> void:
	var few := list.slice(at, at + (5 if list.size() > 6 else 6))
	if list.size() > 6:
		few.append(["More", "The next ones" if at + 5 < list.size() else "The first ones again", pages.bind(name_, list, to, at + 5 if at + 5 < list.size() else 0)])
	few.append(["Back", "", to])
	fill(name_, few)


func chapters() -> void:
	var list := []
	var seen := {}
	for map in PARTS:
		var group: String = PARTS[map].get_slice(":", 0)
		if map == "HOMECOMING" or seen.has(group) or not exported(map):      # the prologue goes on into it
			continue
		seen[group] = true
		if Chosen.missing(map):
			if Setup.there():
				list.append([mission_name(map), "%s, not built yet. Closes the game and opens the setup, which can add it." % group, Setup.open.bind(get_tree())])
			else:
				list.append([mission_name(map), "%s, not built yet. The setup can add it." % group, func(): pass])
			continue
		var parts := PARTS.keys().filter(func(m): return PARTS[m].begins_with(group + ":") and m != "HOMECOMING" and there(m))
		var key: String = group.get_slice(" ", 1) if group.begins_with("Mission") else group.left(1)
		var words: String = PARTS[map].get_slice(": ", 1).get_slice(", part", 0) if group.begins_with("Mission") and group != "Mission 2" else group
		list.append([words if group.begins_with("Mission") and group != "Mission 2" else "The first piece" if group == "Mission 2" else group, "%s. %s." % [group, ABOUT.get(key, "Made for this remake")], start.bind(map) if parts.size() == 1 else mission_parts.bind(group, parts)])
	if main.front:
		list.append(["Loading Screen", "Only to look at: it fills, starts again and loads nothing", sample])
	pages("CHOOSE A PART", list, campaign.bind(true))


func mission_parts(group: String, parts: Array) -> void:
	var list := []
	for i in parts.size():
		var own: String = PARTS[parts[i]].get_slice(": ", 1)
		list.append(["Part %d" % (i + 1) if own.contains(", part") else own, "%s, part %d of %d" % [group, i + 1, parts.size()], start.bind(parts[i])])
	pages(group.to_upper(), list, chapters)


## The loading screen to look at. It has music of its own, so the menu's waits meanwhile.
func sample() -> void:
	var t := create_tween()
	t.tween_property(music, "volume_db", -50.0, 0.33)
	t.tween_callback(func(): music.stream_paused = true)
	Loading.sample(get_tree()).tree_exited.connect(func():
		t.kill()
		music.stream_paused = false
		loud(main.options.values["music"]))


## A new page: the old one leaves to the left, its buttons one after the other; the new one comes along the curve of the window.
func fill(name_: String, list: Array, back := false) -> void:
	var from := -1.0 if back else 1.0
	title_to(name_)
	if sheet:
		var old := sheet
		var kids := old.get_children().filter(func(c): return c is Button)
		for i in kids.size():
			kids[i].focus_mode = FOCUS_NONE
			kids[i].mouse_filter = MOUSE_FILTER_IGNORE
			slide(kids[i], 0.0, -from * size.y * 0.09, 1.0, 0.0, i * 0.025, 0.17)
		create_tween().tween_property(hint, "modulate:a", 0.0, 0.12)
		get_tree().create_timer(0.17 + kids.size() * 0.025).timeout.connect(old.queue_free)
	elif main.front:
		glass = picture("MM_main_menu_window", window)
		glass.anchor_right = 1.0
		glass.anchor_top = WINDOW_TOP
		glass.anchor_bottom = WINDOW_TOP + 2.0 / 3.0
		window.position.x = page.size.x * 0.65                  # it slides in from the right as in the original
		create_tween().tween_property(window, "position:x", 0.0, 0.75).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	var wait_ := 0.12 if sheet else 0.45
	if not bar.get_parent():
		window.add_child(bar)
	shine.set_shader_parameter("shown", 0.0)
	chosen = null
	sheet = Control.new()
	window.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", int(size.y * 0.024))
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	sheet.add_child(hint)
	hint.anchor_left = 0.6
	hint.anchor_right = 0.96
	hint.anchor_top = WINDOW_TOP + 0.53
	hint.anchor_bottom = WINDOW_TOP + 0.64
	var first: Button
	for i in list.size():
		var b := Button.new()
		b.text = list[i][0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", int(size.y * 0.03))
		b.add_theme_color_override("font_color", Color(0.78, 0.75, 0.69))
		for n in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(n, Color(1.0, 0.97, 0.9))
		for n in ["normal", "focus", "hover", "pressed", "hover_pressed"]:
			var none := StyleBoxEmpty.new()
			none.content_margin_left = 14
			b.add_theme_stylebox_override(n, none)
		sheet.add_child(b)
		var at := spot(i, list.size())
		b.anchor_left = at.x
		b.anchor_right = 0.95
		b.anchor_top = WINDOW_TOP + at.y
		b.anchor_bottom = WINDOW_TOP + at.y + 0.052
		b.focus_entered.connect(choose.bind(b, String(list[i][1])))
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(take.bind(b, list[i][2]))
		slide(b, from * size.y * 0.16, 0.0, 0.0, 1.0, wait_ + i * 0.055, 0.42)
		if not first:
			first = b
	await get_tree().create_timer(wait_ + 0.05).timeout
	if is_instance_valid(first) and not chosen and first.get_parent() == sheet:
		first.grab_focus()


## More buttons than the original's page has places stand closer together, along the same curve.
func spot(i: int, many: int) -> Vector2:
	var at := i * minf(1.0, (PLACES.size() - 0.85) / maxf(many - 1, 1))
	var low := mini(int(at), PLACES.size() - 2)
	var a := Vector2(PLACES[low][0], PLACES[low][1])
	return a.lerp(Vector2(PLACES[low + 1][0], PLACES[low + 1][1]), at - low)


## A button moves sideways and appears or goes. What it did before is broken off.
func slide(b: Control, from: float, to: float, seen: float, will: float, wait_: float, time: float) -> void:
	if moves_.has(b) and moves_[b].is_valid():
		moves_[b].kill()
	var set_ := func(x: float):
		b.offset_left = x
		b.offset_right = x
	set_.call(from)
	b.modulate.a = seen
	var t := create_tween().set_parallel()
	moves_[b] = t
	t.tween_method(set_, from, to, time).set_delay(wait_).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT if will > 0 else Tween.EASE_IN)
	t.tween_property(b, "modulate:a", will, time * 0.7).set_delay(wait_)


## The light goes over to this button, which steps forward, and what it does is told below.
func choose(b: Button, words: String) -> void:
	if b == chosen or b.get_parent() != sheet:
		return
	var before := chosen
	chosen = b
	if before and is_instance_valid(before):
		sound("focussound", -16.0)
		slide(before, before.offset_left, 0.0, before.modulate.a, 1.0, 0.0, 0.25)
		slide(b, b.offset_left, size.y * 0.016, b.modulate.a, 1.0, 0.0, 0.25)
	else:
		slide(b, b.offset_left, size.y * 0.016, b.modulate.a, 1.0, 0.0, 0.4)
	for k in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom"]:
		if before:
			create_tween().tween_property(bar, k, b.get(k), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			bar.set(k, b.get(k))
	bar.offset_left = 0
	bar.offset_right = 0
	bar.offset_top = 0
	bar.offset_bottom = 0
	create_tween().tween_property(shine, "shader_parameter/shown", 1.0, 0.2)
	hint.text = words
	hint.modulate.a = 1.0
	hint.visible_ratio = 0.0
	create_tween().tween_property(hint, "visible_ratio", 1.0, 0.25)


## Pressed: the light flashes up, then it is done.
func take(b: Button, act: Callable) -> void:
	if pressed_ or b.get_parent() != sheet or b.modulate.a < 0.3:
		return
	b.grab_focus()
	sound("cancelsound" if b.text == "Back" else "acceptsound", -10.0)
	shine.set_shader_parameter("flash", 1.0)
	create_tween().tween_property(shine, "shader_parameter/flash", 0.0, 0.35)
	await get_tree().create_timer(0.09).timeout
	act.call()


func sound(name_: String, volume: float) -> void:
	click.stream = main.sound_named(name_)
	click.volume_db = volume + main.evened(name_)
	click.play()


func title_to(words: String) -> void:
	if heading.text == words:
		return
	var t := create_tween()
	if heading.text:
		t.tween_property(heading, "modulate:a", 0.0, 0.12)
	t.tween_callback(func(): heading.text = words; heading.visible_ratio = 0.0)
	t.tween_property(heading, "modulate:a", 1.0, 0.1)
	t.parallel().tween_property(heading, "visible_ratio", 1.0, 0.35)


## The settings come up in place of the page, their lines one after the other.
func show_options(on: bool) -> void:
	var o: Control = main.options
	if on:
		o.visible = true
		o.modulate.a = 0.0
		var t := create_tween().set_parallel()
		t.tween_property(page, "modulate:a", 0.0, 0.18)
		t.tween_property(page, "position:x", size.x - page.size.x + size.y * 0.06, 0.18)
		t.tween_property(o, "modulate:a", 1.0, 0.22)
		t.chain().tween_callback(func(): page.visible = not o.visible)
		o.first.grab_focus()
	else:
		sound("cancelsound", -10.0)
		page.visible = true
		var t := create_tween().set_parallel()
		t.tween_property(o, "modulate:a", 0.0, 0.15)
		t.tween_property(page, "modulate:a", 1.0, 0.25)
		t.tween_property(page, "position:x", size.x - page.size.x, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.chain().tween_callback(func(): o.visible = false; o.modulate.a = 1.0)
		home(true)


func start(map: String) -> void:
	if pressed_:
		return
	pressed_ = true
	Session.map = map
	Session.kit = {}
	if not OS.has_environment("SG1_TEST"):
		Session.keep()
	create_tween().tween_property(window, "position:x", page.size.x * 0.65, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	create_tween().tween_property(music, "volume_db", -50.0, 0.33)
	Loading.over(get_tree(), map).change()


## B or Esc goes a page back.
func _unhandled_input(event: InputEvent) -> void:
	if not sheet or pressed_ or main.options.visible or not event.is_action_pressed("ui_cancel"):
		return
	for b in sheet.get_children():
		if b is Button and b.text == "Back":
			b.pressed.emit()
			get_viewport().set_input_as_handled()
			return


## A run by itself: pictures of the menu as time goes, then a map as a click would start it. SG1_SAMPLE=1 looks at the loading screen of the list instead.
func test() -> void:
	var to := OS.get_environment("SG1_TEST")
	var shot := func(n: String): get_viewport().get_texture().get_image().save_jpg(to.path_join("m%s.jpg" % n))
	var clock := 0.0
	while main.front and not main.begun:
		await get_tree().process_frame
	for t in OS.get_environment("SG1_TIMES").split(",", false):
		await get_tree().create_timer(t.to_float() - clock).timeout
		clock = t.to_float()
		shot.call("%02d" % int(clock))
	if OS.has_environment("SG1_SKIES"):                      # both scenes with ships, as they follow each other
		main.options.put("views", true)
		var order := []
		for i in 14:
			order.append(next())
			if order.back() < VIEWS.size():
				view = order.back()
		print("piece ships: an order of chance: %s" % [order])
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		for n in ([1] if OS.get_environment("SG1_SKIES") == "2" else [0, 1]):
			change(VIEWS.size() + n)
			for i in 11 if OS.get_environment("SG1_SKIES") != "3" else 1:      # SG1_SKIES=2 only the second, 3 one picture of each
				await get_tree().create_timer(2.0 if i < 4 else 8.0).timeout
				shot.call("-sky%d-%02d" % [n, i])
				print("piece ships %d at %.0f s: %.1f ms on the graphics card, %d frames a second, %d MB" % [n, ships.clock, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6])
		change(0)
		await get_tree().create_timer(3.0).timeout
		shot.call("-sky-after")
		print("piece ships: the gate room goes on: %s, its camera %s" % [not get_tree().paused, eye.current])
		show_options(true)
		await get_tree().create_timer(0.8).timeout
		shot.call("-sky-options")
		get_tree().quit()
		return
	if OS.has_environment("SG1_IRIS"):                       # the gate opens, the iris closes and opens again, every frame of it
		var g: Node3D = main.gates.values()[0]
		g.to_dial = INF
		g.switch()
		await get_tree().create_timer(8.0).timeout
		for n in ["close", "open"]:
			g.switch_iris()
			var film_clock := 0.0
			var gone := false
			while film_clock < 5.0:
				await RenderingServer.frame_post_draw
				shot.call("-%s-%04d" % [n, film_clock * 1000])
				await get_tree().process_frame
				film_clock += get_process_delta_time()
				if n == "close" and film_clock > 2.5 and not gone:   # as the menu's own script has it
					gone = true
					g.switch()
		get_tree().quit()
		return
	if OS.has_environment("SG1_NEW"):                        # a new campaign, with (SG1_NEW=skip) and without the tutorial
		main.options.put("skip", OS.get_environment("SG1_NEW") == "skip")
		campaign()
		await get_tree().create_timer(1.5).timeout
		shot.call("-new")
		sheet.get_children().filter(func(c): return c is Button)[0].pressed.emit()
		print("piece new campaign: skip %s leads to %s" % [main.options.values["skip"], Session.map])
		return
	if OS.has_environment("SG1_MISSIONS"):                   # some missions are not built: the list, the question after a mission
		await get_tree().create_timer(2.0).timeout
		chapters()
		await get_tree().create_timer(1.4).timeout
		shot.call("-parts")
		for m in ["DEPART", "M03A", "M04A", "TELTAK", "M07A", "KHEB", "M21A", "M02A", "SHIFU"]:
			print("piece missions: %s of %d, there %s, exported %s" % [m, Chosen.number(m), there(m), exported(m)])
		var on := Chosen.hold("M07A", Session)
		print("piece missions: after mission 6 it leads to '%s' and asks for %s" % [on, Chosen.offer])
		to_come(Chosen.offer)
		await get_tree().create_timer(1.4).timeout
		shot.call("-next")
		get_tree().quit()
		return
	if OS.has_environment("SG1_SAMPLE"):                     # the loading screen to look at: opened from the list, twice round, and away with Esc
		await get_tree().create_timer(2.0).timeout
		chapters()
		await get_tree().create_timer(1.2).timeout
		shot.call("-parts")
		var one: Button = sheet.get_children().filter(func(c): return c is Button and c.text == "Loading Screen")[0]
		one.grab_focus()
		one.pressed.emit()
		await get_tree().create_timer(0.3).timeout
		var l: CanvasLayer = get_tree().root.get_children().filter(func(c): return c is Loading and c.sampling)[0]
		var rounds := 0
		var before := 0.0
		var since := Time.get_ticks_msec()
		while rounds < 2 and Time.get_ticks_msec() - since < 45000:
			await get_tree().process_frame
			if l.shown < before - 0.5:
				rounds += 1
				print("piece sample: starts again after %.1f s, now %s" % [(Time.get_ticks_msec() - since) / 1000.0, l.large.text])
			before = l.shown
		await get_tree().create_timer(1.0).timeout
		var heard := func(): return "effects muted %s, menu's music waits %s" % [AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")), music.stream_paused]
		print("piece sample: %s, its own plays %s" % [heard.call(), l.music.playing])
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.physical_keycode = KEY_ESCAPE
		esc.pressed = true
		Input.parse_input_event(esc)
		await get_tree().create_timer(1.0).timeout
		print("piece sample: gone after Esc %s, page %s, settings open %s" % [not is_instance_valid(l), heading.text, main.options.visible])
		print("piece sample: afterwards %s" % heard.call())
		shot.call("-after")
		await get_tree().process_frame
		get_tree().quit()
		return
	if OS.has_environment("SG1_MENU"):                       # the page as it moves, a picture every few hundredths of a second
		var film := func(n: String, time: float):
			var c := 0.0
			while c < time:
				await RenderingServer.frame_post_draw
				if not OS.has_environment("SG1_FILM"):
					shot.call("-%s-%04d" % [n, c * 1000])
				await get_tree().process_frame
				c += get_process_delta_time()
		var key := func(n: String):
			for on in [true, false]:
				if OS.has_environment("SG1_PAD"):                    # as a controller sends it
					var b := InputEventJoypadButton.new()
					b.button_index = {"ui_down": JOY_BUTTON_DPAD_DOWN, "ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B}[n]
					b.pressed = on
					Input.parse_input_event(b)
					continue
				var e := InputEventAction.new()
				e.action = n
				e.pressed = on
				Input.parse_input_event(e)
		key.call("ui_down"); await film.call("a-down", 0.6)
		key.call("ui_accept"); await film.call("b-parts", 1.1)
		if OS.has_environment("SG1_PAD"):
			var at_ := heading.text
			key.call("ui_cancel"); await film.call("b-back", 1.2)
			print("piece menu: B leads from %s to %s" % [at_, heading.text])
			show_options(true); await film.call("b-options", 1.0)
			key.call("ui_cancel"); await film.call("b-closed", 1.3)
			print("piece menu: B closes the options: %s" % [not main.options.visible])
			key.call("ui_down"); await film.call("b-down", 0.5)
			key.call("ui_accept"); await film.call("b-parts", 1.1)
		print("piece menu: now %s, at '%s'" % [heading.text if "heading" in self else "", get_viewport().gui_get_focus_owner().text if get_viewport().gui_get_focus_owner() is Button else "nothing"])
		key.call("ui_down"); await film.call("c-down", 0.5)
		for i in 3:
			key.call("ui_down"); await film.call("d-down", 0.3)
		key.call("ui_accept"); await film.call("e-back", 1.1)
		show_options(true); await film.call("f-options", 0.9)
		show_options(false); await film.call("g-home", 1.1)
		view = 2
		main.options.put("views", false)                      # one view only: back to the control room
		await get_tree().create_timer(2.5).timeout
		print("piece menu: with one view it shows %d" % view)
		print("piece menu: %s chosen, options %s, page %s" % [chosen.text if chosen else "nothing", main.options.visible, page.visible])
	if OS.has_environment("SG1_PAGES"):                      # every page of the settings
		get_viewport().disable_3d = true
		show_options(true)
		await get_tree().create_timer(1.2).timeout
		for i in 5:
			main.options.show_page(i)
			await get_tree().create_timer(0.7).timeout
			await RenderingServer.frame_post_draw
			shot.call("-page%d" % i)
		# by keys or controller: the first line of a page, changed and changed back, and each way of showing the game
		var press := func(n: String):
			for on in [true, false]:
				var e: InputEvent
				if OS.has_environment("SG1_PAD"):
					e = InputEventJoypadButton.new()
					e.button_index = {"ui_down": JOY_BUTTON_DPAD_DOWN, "ui_right": JOY_BUTTON_DPAD_RIGHT, "ui_left": JOY_BUTTON_DPAD_LEFT, "next": JOY_BUTTON_RIGHT_SHOULDER, "ui_cancel": JOY_BUTTON_B}[n]
				else:
					e = InputEventKey.new()
					e.keycode = {"ui_down": KEY_DOWN, "ui_right": KEY_RIGHT, "ui_left": KEY_LEFT, "next": KEY_PAGEDOWN, "ui_cancel": KEY_ESCAPE}[n]
					e.physical_keycode = e.keycode
				e.pressed = on
				Input.parse_input_event(e)
				await get_tree().create_timer(0.06).timeout
		var o: Control = main.options
		o.show_page(0)
		o.lines["size"].grab_focus()
		await press.call("ui_right")
		print("piece settings: right gives resolution %s" % o.values["size"])
		await press.call("ui_left")
		print("piece settings: left gives resolution %s" % o.values["size"])
		await press.call("ui_down")
		print("piece settings: down goes to '%s'" % get_viewport().gui_get_focus_owner().title)
		await press.call("next")
		print("piece settings: the next page is %s" % o.PAGES[o.page])
		o.show_page(1)
		o.lines["shadows"].grab_focus()
		await press.call("ui_left")
		print("piece settings: shadows %d, preset %d" % [o.values["shadows"], o.values["quality"]])
		for way in [[0, Vector2i(1280, 720)], [1, Vector2i(3840, 2160)], [2, Vector2i(1920, 1080)], [1, Vector2i.ZERO]]:
			o.put("mode", way[0]); o.put("size", way[1])
			await get_tree().create_timer(0.6).timeout
			print("piece settings: mode %d, size %s: window %s, mode of the window %d, scale %.2f" % [way[0], way[1], DisplayServer.window_get_size(), DisplayServer.window_get_mode(), get_viewport().scaling_3d_scale])
		await press.call("ui_cancel")
		await get_tree().create_timer(0.5).timeout
		print("piece settings: open after Esc or B: %s" % o.visible)
		get_tree().quit()
	if OS.has_environment("SG1_GATE"):                       # the gate opens and shuts, seen from the desks and, with "side", from beside the ramp
		var g: Node3D = main.gates.values()[0]
		await get_tree().create_timer(1.5).timeout
		if OS.get_environment("SG1_GATE") == "side":
			eye.fov = 68
			eye.look_at_from_position(g.global_position + g.global_basis * (Vector3(8.0, 0.3, 5.2) if not OS.has_environment("SG1_SIDE") else str_to_var("Vector3(%s)" % OS.get_environment("SG1_SIDE"))), g.global_position + g.global_basis * Vector3(3.9, 0, 0))
			hide()
		g.to_dial = INF
		if OS.has_environment("SG1_FILM"):
			await g.dial(5.6)
		else:
			await get_tree().create_timer(1.0).timeout
		if OS.has_environment("SG1_EYE"):
			tried = Array(OS.get_environment("SG1_EYE").split_floats(","))
			aim()
		var view := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(view, true)
		var loads := []
		for how in ["open", "shut"]:
			g.switch()
			var from := 0.0
			while from < (4.6 if how == "open" else 1.5):
				await RenderingServer.frame_post_draw
				if not OS.has_environment("SG1_FILM"):
					shot.call("-%s-%04d" % [how, from * 1000])
				await get_tree().process_frame
				from += get_process_delta_time()
				loads.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		loads.sort()
		print("piece gate: graphics card %.1f ms a frame, slowest twentieth %.1f ms, slowest %.1f ms" % [loads[loads.size() / 2], loads[loads.size() * 19 / 20], loads[-1]])
		get_tree().quit()
		return
	for e in OS.get_environment("SG1_EYE").split(";", false):   # other places for the camera, one after the other
		tried = Array(e.split_floats(","))
		aim()
		await get_tree().create_timer(0.7).timeout
		shot.call("eye-" + e.replace(",", "_"))
	tried = []
	aim()
	print("people in the room %d, gate open %s, iris closed %s, music %s" % [get_tree().get_nodes_in_group("people").size(), main.gates.values().map(func(g): return g.opened), main.gates.values().map(func(g): return g.closed_iris), get_children().any(func(c): return c is AudioStreamPlayer and c.playing)])
	show_options(true)
	await get_tree().create_timer(0.3).timeout
	shot.call("90-options")
	show_options(false)
	chapters()
	await get_tree().create_timer(0.8).timeout
	shot.call("91-parts")
	start(OS.get_environment("SG1_TITLE"))

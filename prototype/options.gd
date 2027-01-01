extends Control
const Setup := preload("res://setup.gd")
const Session := preload("res://session.gd")
const Choice := preload("res://choice.gd")
## The settings: pages at the left, their lines in the middle, what a line does below. Mouse, keys and controller all work. Kept in user://settings.cfg.

signal changed
signal go_on
static var FILE := Session.file("settings.cfg")
const LEVELS := ["Low", "Medium", "High", "Ultra"]
const PARTS := ["shadows", "lighting", "foliage"]          # what the preset sets
const SIZES := [Vector2i(0, 0), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]
var main: Node3D
var values := {"quality": 2, "shadows": 2, "lighting": 2, "foliage": 2, "textures": 1, "upscale": 3, "steady": 60, "size": Vector2i(0, 0), "mode": 1, "monitor": -1, "limit": 0,
	"view": 100.0, "bright": 1.0, "look": 1.0, "sync": true, "rate": false, "first": false, "fade": false, "map": true, "frames": true, "music": 0.8, "effects": 0.8, "voice": 1.0, "views": true, "captions": 2, "captions_plate": true, "skip": false}
var lines := {}                                            # the line of each setting
var pages := {}
var tabs: Array[Button] = []
var page := 0
var first: Control
var resume: Control                                        # where the pause menu begins: A goes on with the game
var hint := Label.new()
var box := Control.new()
var quiet := false
const PAGES := ["Display", "Graphics", "Game", "Sound", "Controls"]
const KEYS := [["Move", "W A S D", "Left stick"], ["Look", "Mouse", "Right stick"], ["Fire", "Left button", "RT"], ["Aim closer", "Right button", "LT"], ["Reload", "R", "X"],
	["Use, pick up, drive", "E", "Y"], ["Change weapon", "Z  X  or  1 to 5", "D-pad left, right"], ["Jump, skip a scene", "Space", "A"], ["Crouch", "Ctrl or C", "B"],
	["Torch", "F", "D-pad up"], ["Order the team to fire", "G", "LB"], ["Order the team into cover, and back", "T", "LB, held"], ["First or third person", "V", "Right stick, pressed"], ["Objective", "Tab", "D-pad down"],
	["Mini-map: near or far", "M", "RB"], ["Run", "Shift, held", "Left stick, pressed"], ["Camera distance", "Wheel", ""], ["Full screen or window", "F11", ""], ["Photo mode", "P", "Back / View"]]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var file := ConfigFile.new()
	if not OS.has_environment("SG1_TEST") and file.load(FILE) == OK:      # a test always runs with the same
		for k in values:
			values[k] = file.get_value("settings", k, values[k])
		if not file.has_section_key("settings", "shadows"):    # kept by an older version
			for k in PARTS:
				values[k] = values["quality"]
			values["mode"] = 1 if file.get_value("settings", "full", true) else 0
	add_child(box)
	resized.connect(fit)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 40)
	title.position = Vector2(0, 0)
	title.add_theme_color_override("font_color", Color(0.93, 0.98, 1.0))
	box.add_child(title)
	for i in PAGES.size():
		tabs.append(button(PAGES[i], Vector2(0, 92 + i * 52), show_page.bind(i)))
	tabs[0].focus_neighbor_top = NodePath(".")
	var y := 92 + PAGES.size() * 52 + 30
	resume = button("Back" if main.front else "Resume", Vector2(0, y), func(): go_on.emit())
	if not main.front:
		button("Main menu", Vector2(0, y + 52), func():
			Session.map = ""
			load("res://loading.gd").over(get_tree(), "").change())
		button("Photo mode", Vector2(0, y + 104), func():
			go_on.emit()
			main.photo.open())
	button("Quit the game", Vector2(0, y + (52 if main.front else 156)), func(): Session.close(get_tree()))
	hint.position = Vector2(290, 690)
	hint.size = Vector2(790, 60)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Color(0.75, 0.87, 0.95, 0.8))
	box.add_child(hint)
	for p in PAGES:
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 2)
		list.position = Vector2(290, 92)
		list.hide()
		box.add_child(list)
		pages[p] = list
	var screens := [["Current screen", -1]]
	for i in DisplayServer.get_screen_count():
		var s := DisplayServer.screen_get_size(i)
		screens.append(["%d:  %d x %d" % [i + 1, s.x, s.y], i])
	choice("Display", "mode", "Window mode", [["Window", 0], ["Full screen", 1], ["Exclusive full screen", 2]], "Exclusive can be a little faster. Full screen is better for switching to other programs. F11 switches between window and full screen.")
	choice("Display", "monitor", "Monitor", screens, "On which of your screens the game is shown.")
	choice("Display", "size", "Resolution", SIZES.map(func(s): return ["Same as screen" if s == Vector2i.ZERO else "%d x %d%s" % [s.x, s.y, "   (4K)" if s.y == 2160 else ""], s]),
		"The resolution the game is drawn at. In full screen the picture is fitted to your screen: a lower one runs faster, a higher one looks smoother but is much slower.")
	choice("Display", "upscale", "Upscaling (FSR 2)", [["Performance", 0], ["Balanced", 1], ["Quality", 2], ["Off", 3]], "Draws fewer pixels and fills in the rest. Quality looks almost the same as Off and runs a good deal faster.")
	choice("Display", "steady", "Dynamic resolution", [["Off", 0], ["Aim for 45 fps", 45], ["Aim for 60 fps", 60], ["Aim for 90 fps", 90], ["Aim for 120 fps", 120]], "Lowers the resolution for a moment when the graphics card cannot keep up. Menus and the display in the game stay sharp.")
	choice("Display", "limit", "Frame rate limit", [["No limit", 0], ["30 fps", 30], ["60 fps", 60], ["90 fps", 90], ["120 fps", 120], ["144 fps", 144]], "A lower limit keeps the PC cooler and quieter.")
	switch("Display", "sync", "V-sync", "Stops the picture from tearing.")
	slider("Display", "bright", "Brightness", 0.5, 2.0, 0.05, "", "How light the game is.")
	switch("Display", "rate", "Show the frame rate", "In the upper left corner.")
	choice("Graphics", "quality", "Preset", [["Low", 0], ["Medium", 1], ["High", 2], ["Ultra", 3], ["Custom", 4]], "Sets shadows, light and plants at once. Change one of them, and the preset becomes Custom.")
	choice("Graphics", "shadows", "Shadows", named(LEVELS), "How sharp they are, how far they are seen, and how many lamps cast them. This one costs the most speed.")
	choice("Graphics", "lighting", "Light and reflections", named(LEVELS), "Light that bounces off walls, reflections, dark corners and haze. This one costs a lot of speed.")
	choice("Graphics", "foliage", "Plants", named(LEVELS), "How much grass there is and how far it is seen.")
	choice("Graphics", "textures", "Textures", [["1K", 0], ["2K", 1], ["4K", 2]], "4K sharpens rock, ground, stone, bark, metal and cloth, and needs more graphics memory. Takes effect when the next map loads.")
	if main.front and Setup.there():
		var more := Button.new()
		more.text = "Open the setup"
		more.alignment = HORIZONTAL_ALIGNMENT_LEFT
		more.custom_minimum_size.y = 46
		dress(more)
		more.focus_entered.connect(func(): hint.text = "Closes the game and opens the setup, which can add missions and finer textures.")
		more.pressed.connect(func():
			click()
			Setup.open(get_tree()))
		pages["Graphics"].add_child(more)
	slider("Game", "view", "Field of view", 70, 120, 1, "\u00b0", "How much you see at the sides. A wide view is a little slower.")
	slider("Game", "look", "Look speed", 0.3, 3.0, 0.05, "", "For the mouse and the right stick.")
	switch("Game", "first", "First person", "V or the right stick changes it in the game too.")
	switch("Game", "map", "Mini-map", "In the upper left corner. M or RB shows more or less of it.")
	switch("Game", "frames", "Frames around the team", "The border of the original game around each face, name and health bar.")
	choice("Game", "captions", "Captions", [["Off", 0], ["Small", 1], ["Medium", 2], ["Large", 3]], "What people say, with their names.")
	switch("Game", "captions_plate", "Dark plate behind captions", "Easier to read before a bright background.")
	switch("Game", "fade", "Hide health and ammo when calm", "They come back when something happens.")
	switch("Game", "skip", "Skip the tutorial", "A new campaign then begins with mission 2.")
	switch("Game", "views", "Several views in the main menu", "Off: always from the control room.")
	slider("Sound", "effects", "Effects", 0.0, 1.0, 0.05, "", "Weapons, steps, vehicles and surroundings.")
	slider("Sound", "voice", "Voices", 0.0, 1.0, 0.05, "", "Everything that is said.")
	slider("Sound", "music", "Music", 0.0, 1.0, 0.05, "", "It steps back by itself while somebody talks.")
	controls()
	show_page(0)
	refresh()
	fit()


func named(list: Array) -> Array:
	var out := []
	for i in list.size():
		out.append([list[i], i])
	return out


## Everything is laid out on 1100 x 760 and fitted to the screen, in the middle.
func fit() -> void:
	var k := minf(minf(size.x / 1240.0, size.y / 840.0), 1.35)
	box.scale = Vector2.ONE * k
	box.position = (size - Vector2(1100, 760) * k) / 2.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.035, 0.78 if main.front else 0.7))
	var k := box.scale.x
	var at := box.position
	var r := Rect2(at + Vector2(-46, -34) * k, Vector2(1192, 828) * k)
	draw_rect(r, Color(0.02, 0.045, 0.07, 0.82))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(0.42, 0.82, 1.0, 0.7))
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color(0.42, 0.82, 1.0, 0.25))
	draw_line(at + Vector2(262, 92) * k, at + Vector2(262, 740) * k, Color(0.42, 0.82, 1.0, 0.18), 1.0)
	draw_line(at + Vector2(290, 678) * k, at + Vector2(1080, 678) * k, Color(0.42, 0.82, 1.0, 0.18), 1.0)


## How a button looks in every menu.
static func dress(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(0.75, 0.85, 0.92, 0.8))
	for n in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(n, Color.WHITE)
	for n in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.42, 0.82, 1.0, {"normal": 0.0, "hover": 0.1, "pressed": 0.3, "hover_pressed": 0.3, "focus": 0.16}[n])
		s.content_margin_left = 16
		s.border_width_left = 3
		s.border_color = Color(0.42, 0.82, 1.0, 0.0 if n in ["normal", "hover"] else 1.0)
		b.add_theme_stylebox_override(n, s)


func button(words: String, at: Vector2, act: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.position = at
	b.size = Vector2(238, 46)
	dress(b)
	b.pressed.connect(func(): click(); act.call())
	box.add_child(b)
	return b


func line(where: String, key: String, words: String, about: String) -> Control:
	var c := Choice.new()
	c.title = words
	c.about = about
	c.value = values[key]
	lines[key] = c
	c.picked.connect(func(v): put(key, v))
	c.focus_entered.connect(func(): hint.text = about)
	pages[where].add_child(c)
	return c


func choice(where: String, key: String, words: String, list: Array, about: String) -> void:
	var c := line(where, key, words, about)
	c.names = list.map(func(x): return x[0])
	c.kept = list.map(func(x): return x[1])


func slider(where: String, key: String, words: String, low: float, high: float, step: float, unit: String, about: String) -> void:
	var c := line(where, key, words, about)
	c.kind = "slider"
	c.low = low
	c.high = high
	c.step = step
	c.unit = unit


func switch(where: String, key: String, words: String, about: String) -> void:
	line(where, key, words, about).kind = "switch"


func controls() -> void:
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 30)
	table.add_theme_constant_override("v_separation", 3)
	pages["Controls"].add_child(table)
	for r in [["", "KEYBOARD AND MOUSE", "CONTROLLER"]] + KEYS:
		for i in 3:
			var l := Label.new()
			l.text = r[i]
			l.custom_minimum_size.x = [270, 220, 230][i]
			l.add_theme_font_size_override("font_size", 15 if r[0] == "" else 18)
			l.add_theme_color_override("font_color", Color(0.42, 0.82, 1.0, 0.9) if r[0] == "" else Color(0.88, 0.95, 1.0, 0.7 if i == 0 else 0.95))
			table.add_child(l)


func show_page(n: int) -> void:
	page = posmod(n, PAGES.size())
	for i in PAGES.size():
		pages[PAGES[i]].visible = i == page
		tabs[i].add_theme_color_override("font_color", Color(0.55, 0.88, 1.0) if i == page else Color(0.75, 0.85, 0.92, 0.7))
	first = tabs[page]
	hint.text = "LB and RB, or Page up and down, go to the next page." if page != 4 else "In the menus: arrow keys or stick, Enter or A to take, Esc or B to go back."
	var list: Control = pages[PAGES[page]]
	list.modulate.a = 0.0
	var t := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(list, "modulate:a", 1.0, 0.18)
	list.position.x = 306
	t.tween_property(list, "position:x", 290.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var kids := list.get_children().filter(func(c): return c is Choice)
	for i in tabs.size():
		tabs[i].focus_neighbor_right = tabs[i].get_path_to(kids[0]) if kids else NodePath(".")
	for c in kids:
		c.focus_neighbor_left = NodePath(".")
		c.focus_neighbor_right = NodePath(".")


func click() -> void:
	if main.front and main.title:
		main.title.sound("focussound", -16.0)


## Shows what holds, and what has no use now.
func refresh() -> void:
	for k in lines:
		lines[k].value = values[k]
		lines[k].queue_redraw()
	lines["monitor"].off = DisplayServer.get_screen_count() < 2


func flip(key: String) -> void:
	put(key, not values[key])


func put(key: String, value: Variant) -> void:
	if values[key] == value:
		return
	values[key] = value
	if key == "quality" and value < 4:
		for k in PARTS:
			values[k] = value
	elif key in PARTS:
		var all := PARTS.map(func(k): return values[k])
		values["quality"] = all[0] if all.count(all[0]) == all.size() else 4
	refresh()
	if not OS.has_environment("SG1_TEST"):                   # a test leaves the settings alone
		var file := ConfigFile.new()
		for k in values:
			file.set_value("settings", k, values[k])
		file.save(FILE)
	changed.emit()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		main.menu(not visible)
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		main.menu(false)
		get_viewport().set_input_as_handled()
	elif visible and (event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER] or event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]):
		var on: bool = event.button_index == JOY_BUTTON_RIGHT_SHOULDER if event is InputEventJoypadButton else event.keycode == KEY_PAGEDOWN
		show_page(page + (1 if on else -1))
		tabs[page].grab_focus()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		put("mode", 0 if values["mode"] > 0 else 1)

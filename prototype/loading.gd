extends CanvasLayer
## The loading screen: the gate is dialled while a map is read. Its ring turns and its seven chevrons lock as far as the loading has come, and when the
## map is there the water forms and the screen goes. It hangs at the root of the tree, so it stays while one map goes and the next comes.
## The gate is put together from pictures of the original's, which the first start takes (own_pictures.gd). Until then there is only the dark, and the gate
## comes when they are ready. Without an exported main menu a plain ring takes its place.
## `sample` shows it for ever without loading anything: Campaign, Choose a Part, Loading Screen.
## Its music is one of the original's quiet pieces (content/menu/loading*.wav and .ogg), never the same twice in a row; the main menu has its own,
## which plays while the menu is loaded. SG1_TUNE=loading3 picks one in a test.
## Tests are not covered by it, except with SG1_LOADING=1, which also prints how even it ran; SG1_LOADING=pictures takes one every half second (l*.jpg).

const Session := preload("res://session.gd")
const NAME := "Loading"
const ORDER := [1, 2, 3, 6, 7, 8, 0]                       # the chevrons as they lock, counted clockwise from the top; gate.gd has the same
const FAR := [9, 14, 7, 12, 10, 15, 8]                     # symbols the ring goes on for each
const GOLD := Color(1.0, 0.72, 0.36)
const HINTS := ["Hold Shift to run. On a controller, press the left stick once and he runs until he stops.", "Order the team with G, or LB on a controller.", "V, or a press on the right stick, changes between his own eyes and the view from behind.", "One hit of the Zat stuns. A second one kills.",
	"Forgotten what to do? Tab, or D-pad down, shows the objective again.", "The torch is on F, or D-pad up.", "Hold the right mouse button, or LT, to aim closer.",
	"P, or the Back button, opens the photo mode.", "M, or RB, shows more or less of the mini-map.", "Reload in a quiet moment: R, or X on a controller.", "Hold Space, or A, for two seconds to skip a part of a scene."]
const LOOK := """shader_type canvas_item;
uniform sampler2D body : source_color, filter_linear_mipmap;
uniform sampler2D ring : source_color, filter_linear_mipmap;
uniform sampler2D dark : source_color, filter_linear_mipmap;
uniform sampler2D lit : source_color, filter_linear_mipmap;
uniform sampler2D water : source_color, repeat_enable, filter_linear_mipmap;
uniform bool pictures = false;
uniform float gate_here = 1.0;       // the gate: 0 until the first start has taken its pictures
uniform vec2 size = vec2(1600.0, 900.0);
uniform vec2 middle = vec2(1000.0, 450.0);
uniform float radius = 400.0;    // of the pictures: half their side
uniform float turn = 0.0;
uniform float lights[9];         // clockwise from the top
uniform float formed = 0.0;      // the water, from the rim to the middle
uniform float flash = 0.0;
uniform float clock = 0.0;
const float RIM = 0.735;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float layers(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + 7.3; a *= 0.5; }
	return v;
}
vec4 over(vec4 low, vec4 high) { return vec4(mix(low.rgb, high.rgb, high.a), max(low.a, high.a)); }

void fragment() {
	vec2 p = (UV * size - middle) / radius;                      // the picture goes from -1 to 1
	float r = length(p);
	float angle = atan(p.x, -p.y);
	if (angle < 0.0) { angle += TAU; }
	int near = int(floor(angle / TAU * 9.0 + 0.5)) % 9;
	float on = lights[near];
	// the dark room, with haze that catches the light of the chevrons and of the water
	float haze = layers(p * 1.3 + vec2(clock * 0.03, -clock * 0.018)) * layers(p * 2.1 - vec2(clock * 0.022, clock * 0.01) + 4.0);
	vec3 c = mix(vec3(0.006, 0.009, 0.014), vec3(0.03, 0.044, 0.062), exp(-r * r * 0.55)) * (0.6 + 3.6 * haze);
	for (int i = 0; i < 9; i++) {
		float a = float(i) * TAU / 9.0;
		float d = length(p - vec2(sin(a), -cos(a)) * 0.92);
		c += vec3(1.0, 0.42, 0.1) * gate_here * lights[i] * (exp(-d * d * 28.0) * 0.16 + exp(-d * 3.2) * 0.05) * (0.45 + 2.0 * haze);
	}
	c += vec3(0.16, 0.42, 0.62) * formed * exp(-max(r - RIM, 0.0) * 2.6) * (0.2 + 1.1 * haze);
	// the water
	if (r < RIM + 0.02) {
		float q = r / RIM;
		vec2 at = p * 0.42 + normalize(p + 0.0001) * sin(q * 24.0 - clock * 3.4) * 0.012;
		vec3 w = pow((texture(water, at + vec2(clock * 0.021, clock * 0.013)).rgb + texture(water, at * 1.7 - vec2(clock * 0.017, -clock * 0.023)).rgb) * 0.5, vec3(1.35)) * vec3(0.55, 0.95, 1.15);
		w = w * (0.5 + 0.75 * smoothstep(0.6, 1.0, q)) + vec3(0.03, 0.09, 0.15) * smoothstep(0.7, 1.0, q);
		float torn = (layers(p * 5.0 + clock * 1.5) - 0.45) * 0.35;
		float front = 1.0 - formed * 1.35 + torn;
		float there = smoothstep(front, front + 0.05, q) * step(0.001, formed);
		w += vec3(0.7, 0.9, 1.0) * ((formed < 1.0 ? exp(-abs(q - front) * 9.0) : 0.0) * 1.2 + flash);
		c = mix(c, w, there);
	}
	// the gate: the ring lies behind the body, the chevrons before it
	{                                                            // everywhere: within an `if` the pictures get seams along its edge
		vec2 uv = p * 0.5 + 0.5;
		vec2 back = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * p * 0.5 + 0.5;
		vec4 g;
		float glow = 0.0;
		if (pictures) {
			vec4 one = texture(ring, back);
			one.rgb *= 0.85;
			g = over(one, texture(body, uv));
			vec4 d = texture(dark, uv);
			vec4 l = texture(lit, uv);
			g = over(g, d);
			glow = max(dot(l.rgb - d.rgb, vec3(0.4)), 0.0) * d.a * 2.2 + d.a * 0.16;
		} else {
			float edge = fwidth(r) * 1.5;
			float whole = smoothstep(RIM, RIM + edge, r) * (1.0 - smoothstep(0.97 - edge, 0.97, r));
			float a = atan(back.x - 0.5, 0.5 - back.y) / TAU * 39.0;
			float symbol = step(0.08, abs(fract(a) - 0.5) * 2.0) * step(0.78, r) * step(r, 0.88);
			g = vec4(vec3(0.17, 0.18, 0.2) + 0.09 * symbol, whole);
			float off = abs(angle - float(near) * TAU / 9.0);
			off = min(off, TAU - off) * r;
			float mark = step(off, 0.025 + (r - 0.86) * 0.45) * step(0.86, r) * step(r, 0.97);
			g.rgb = mix(g.rgb, vec3(0.24, 0.23, 0.22), mark);
			glow = mark;
		}
		vec3 lamp = vec3(0.5) + vec3(1.0, 0.45, 0.12) * on * 0.55 * exp(-pow((angle - float(near) * TAU / 9.0 + (near == 0 && angle > 3.0 ? -TAU : 0.0)) * 5.0, 2.0));
		lamp += vec3(0.2, 0.55, 0.8) * formed * exp(-max(r - RIM, 0.0) * 9.0) * 1.6;
		g.rgb = g.rgb * lamp + vec3(1.0, 0.45, 0.1) * glow * on * 1.5;
		c = mix(c, g.rgb, g.a * step(r, 1.02) * gate_here);
	}
	c += (hash(UV * size + fract(clock)) - 0.5) / 160.0;         // else the dark has steps
	COLOR = vec4(c, 1.0);
}"""
static var kept := {}                                      # the pictures, for the next time
var all := Control.new()
var sheet := ColorRect.new()
var skin := ShaderMaterial.new()
var small := Label.new()
var large := Label.new()
var hint := Label.new()
var way_out := Label.new()
var line := ColorRect.new()
var full := ColorRect.new()
var font := ThemeDB.fallback_font
var lights: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var goal := 0.0                                            # how far the loading is
var shown := 0.0                                           # and how far the picture is, which follows evenly
var clock := 0.0
var sampling := false
var going := false
var hidden := false                                        # in tests: it is there, but does not cover anything
var frames := []                                           # for tests: how long each took, in ms
var last := 0
var music := AudioStreamPlayer.new()
var full_volume := 0.8                                     # what the settings say
var loud := 0.0
var fading: Tween
var to_menu := false
var awaited := false                                       # the gate's pictures are still to be taken


## The one that is up, or a new one. `map` as in Session.map; "" is the main menu.
static func over(tree: SceneTree, map: String) -> CanvasLayer:
	var old := tree.root.get_node_or_null(NAME)
	if old and not old.going:
		return old
	var l: CanvasLayer = load("res://loading.gd").new()
	l.name = NAME
	l.names(map)
	tree.root.add_child.call_deferred(l)                     # the root is busy while a scene joins it
	return l


## For ever, one map's name after the other. It goes with Esc, B or a click.
static func sample(tree: SceneTree) -> CanvasLayer:
	var l: CanvasLayer = load("res://loading.gd").new()
	l.sampling = true
	l.hidden = false
	tree.root.add_child(l)
	l.hush(true)                                             # the gate of the menu goes on dialling below
	l.repeat()
	return l


func _exit_tree() -> void:
	hush(false)


## Music is all there is to hear: a map's fires and engines wait until it is seen.
func hush(on: bool) -> void:
	var bus := AudioServer.get_bus_index("Effects")
	if bus >= 0 and not hidden:                              # the first map makes it
		AudioServer.set_bus_mute(bus, on)


func _init() -> void:
	layer = 100
	process_mode = PROCESS_MODE_ALWAYS
	hidden = OS.has_environment("SG1_TEST") and not OS.has_environment("SG1_LOADING")


func _ready() -> void:
	add_child(music)                                         # also where it stays silent: outside the scene nothing would free it
	add_child(all)
	all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	all.mouse_filter = Control.MOUSE_FILTER_STOP
	all.visible = not hidden
	all.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin.shader = Shader.new()
	skin.shader.code = LOOK
	sheet.material = skin
	skin.set_shader_parameter("formed", 0.0)                 # a tween finds only what has been set once
	skin.set_shader_parameter("flash", 0.0)
	if not hidden:
		pictures()
		tune()
	for l in [[small, 20, GOLD, 7, 0.4], [large, 54, Color(0.94, 0.97, 1.0), 4, 0.0], [hint, 19, Color(0.8, 0.86, 0.92, 0.75), 0, 0.0], [way_out, 16, Color(1, 1, 1, 0.45), 0, 0.0]]:
		var f := FontVariation.new()
		f.base_font = font
		f.spacing_glyph = l[3]
		f.variation_embolden = l[4]
		l[0].add_theme_font_override("font", f)
		l[0].add_theme_font_size_override("font_size", l[1])
		l[0].add_theme_color_override("font_color", l[2])
		all.add_child(l[0])
	hint.text = HINTS[randi() % HINTS.size()]
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	way_out.text = "Esc, B or a click: back to the menu"
	way_out.visible = sampling
	line.color = Color(1, 1, 1, 0.14)
	full.color = GOLD
	all.add_child(line)
	all.add_child(full)
	all.resized.connect(fit)
	fit()
	if not hidden and not sampling:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if OS.get_environment("SG1_LOADING") == "pictures":
		film()
	all.modulate.a = 0.0
	create_tween().tween_property(all, "modulate:a", 1.0, 0.35)


func names(map: String) -> void:
	to_menu = map == ""
	var words: String = "Stargate Command" if map == "" else load("res://title.gd").PARTS.get(map, "Crystal Cave")
	small.text = words.get_slice(":", 0).to_upper() if words.contains(":") else "MAIN MENU" if map == "" else "WAVES OF JAFFA"
	large.text = words.get_slice(": ", 1) if words.contains(":") else words


func menu_folder() -> String:
	return preload("res://where.gd").content().path_join("menu")


## One stream that the sound's own thread plays: the bars of music.gd would run dry whenever the loading stalls.
func tune() -> void:
	var pieces := []
	for f in DirAccess.get_files_at(menu_folder()):
		if f.begins_with("loading") and f.get_extension() in ["wav", "ogg"]:
			pieces.append(f)
	if to_menu or pieces.is_empty():
		return
	if pieces.size() > 1:
		pieces.erase(kept.get("played", ""))
	var file: String = pieces.pick_random()
	for f in pieces:
		if f.get_basename() == OS.get_environment("SG1_TUNE"):
			file = f
	kept["played"] = file
	if OS.has_environment("SG1_TEST"):
		print("piece the loading screen plays ", file)
	var s: AudioStream
	if file.get_extension() == "ogg":
		s = AudioStreamOggVorbis.load_from_file(menu_folder().path_join(file))
		s.loop = true
	else:
		s = AudioStreamWAV.load_from_file(menu_folder().path_join(file))
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	var settings := ConfigFile.new()
	if not OS.has_environment("SG1_TEST") and settings.load(Session.file("settings.cfg")) == OK:
		full_volume = settings.get_value("settings", "music", full_volume)
	music.stream = s
	music.bus = "Music"
	if not sampling:
		sound(1.0, 1.2)


## The music comes from its beginning, or goes.
func sound(to_: float, time: float) -> void:
	if not music.stream:
		return
	if to_ > 0.0:
		loud = 0.0
		music.volume_db = -80.0
		music.play()
	if fading:
		fading.kill()
	fading = create_tween()
	fading.tween_method(func(v: float):
		loud = v
		music.volume_db = linear_to_db(maxf(v * full_volume * 0.85, 0.0001)), loud, to_, time)


func pictures() -> void:
	var folder := menu_folder()
	for one in [["body", "loading_body"], ["ring", "loading_ring"], ["dark", "loading_chevrons"], ["lit", "loading_lit"], ["water", "gate_water"]]:
		var k: String = one[0]
		var file := folder.path_join(one[1] + ".png")
		if not kept.has(k) and FileAccess.file_exists(file):
			var i := Image.load_from_file(file)
			i.generate_mipmaps()
			kept[k] = ImageTexture.create_from_image(i)
		if kept.has(k):
			skin.set_shader_parameter(k, kept[k])
	var all_there: bool = ["body", "ring", "dark", "lit"].all(func(k): return kept.has(k))
	skin.set_shader_parameter("pictures", all_there)
	if awaited and all_there:
		awaited = false
		create_tween().tween_property(skin, "shader_parameter/gate_here", 1.0, 1.2)
	elif not all_there and FileAccess.file_exists(folder.path_join("../MainMenu/level.gltf")):
		awaited = true
		skin.set_shader_parameter("gate_here", 0.0)


## The first start takes longer, and says why.
func only_once() -> void:
	hint.text = "Only at the first start: the gate and the portraits beside the captions are made. This takes about half a minute."


## The gate at the right, nearly as high as the screen; the words at the lower left.
func fit() -> void:
	var s := all.size
	var left := s.x * 0.06
	var wide := s.x * 0.36
	var low := s.y * 0.7
	skin.set_shader_parameter("size", s)
	skin.set_shader_parameter("radius", minf(s.y * 0.44, s.x * 0.27))
	skin.set_shader_parameter("middle", Vector2(s.x * 0.7, s.y * 0.5))
	small.position = Vector2(left, low - 104)
	large.position = Vector2(left - 3, low - 78)
	line.position = Vector2(left, low + 14)
	line.size = Vector2(wide, 2)
	full.position = line.position
	hint.position = Vector2(left, low + 34)
	hint.size = Vector2(wide, 60)
	way_out.position = Vector2(left, s.y * 0.06)


func _input(event: InputEvent) -> void:
	if hidden or event is InputEventMouseMotion and sampling:
		return
	if sampling and (event.is_action_pressed("ui_cancel") or event is InputEventMouseButton and event.pressed):
		leave()
	get_viewport().set_input_as_handled()                     # what lies below is not to be pressed by chance


func _process(delta: float) -> void:
	if OS.has_environment("SG1_LOADING"):
		var now := Time.get_ticks_msec()
		frames.append(now - last if last else 0)
		last = now
		if frames[-1] > 150:
			print("piece loading screen: stood still for %d ms at %.2f" % [frames[-1], goal])
	var step := minf(delta, 0.05)                              # after a stall it goes on where it was, instead of leaping
	clock += step
	shown = move_toward(shown, goal, step * maxf((goal - shown) * 2.6, 0.03))
	var at := shown * ORDER.size()
	var turned := 0.0
	var way := 1.0
	for k in ORDER.size():
		turned += way * TAU / 39.0 * FAR[k] * smoothstep(0.0, 0.82, at - k)
		way = -way
		lights[ORDER[k]] = move_toward(lights[ORDER[k]], 1.0 if at >= k + 0.9 else 0.0, step * 5.0)
	skin.set_shader_parameter("turn", turned)
	skin.set_shader_parameter("lights", PackedFloat32Array(lights))
	skin.set_shader_parameter("clock", clock)
	full.size = Vector2(line.size.x * shown, 2)


## How far the loading is, 0 to 1. Never back.
func to(part: float) -> void:
	goal = maxf(goal, minf(part, 1.0))
	if not going:
		hush(true)


## Until it is really on the screen and covers what lies below.
func up() -> void:
	if not is_inside_tree():
		await ready
	while not hidden and all.modulate.a < 1.0:
		await get_tree().process_frame


## The next map (Session.map), once this covers the old one. The scene goes right after everybody has had their frame: at any other moment what still
## waits in its scripts wakes up outside the tree.
func change() -> void:
	await up()
	await get_tree().process_frame
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


## The last chevrons, then the water.
func open() -> void:
	to(1.0)
	if hidden:
		return
	while shown < 0.995:
		shown = maxf(shown, goal - 0.35)                        # whatever is still missing goes quickly
		await get_tree().process_frame
	sound(0.0, 1.0)                                           # as the water forms and the screen goes
	var t := create_tween().set_parallel()
	t.tween_property(skin, "shader_parameter/formed", 1.0, 0.45).from(0.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(skin, "shader_parameter/flash", 0.9, 0.1).from(0.0).set_delay(0.35)
	t.tween_property(skin, "shader_parameter/flash", 0.0, 0.4).set_delay(0.45)
	await t.finished


func leave(time := 0.45) -> void:
	if going:
		return
	going = true
	name = "Gone"
	if frames.size() > 2:
		var sorted := frames.duplicate()
		sorted.sort()
		print("piece loading screen: %.1f s, %d frames, longest stalls %s ms" % [frames.reduce(func(a, b): return a + b) / 1000.0, frames.size(), sorted.slice(-6)])
	if not hidden:
		if sampling:
			sound(0.0, time)
		else:
			hush(false)
		await create_tween().tween_property(all, "modulate:a", 0.0, time).finished
	queue_free()


## The sample: as uneven as a real one, and again from the start.
func repeat() -> void:
	var maps: Array = load("res://title.gd").PARTS.keys()
	var n := 0
	while not going:
		names(maps[n % maps.size()])
		hint.text = HINTS[n % HINTS.size()]
		goal = 0.0
		shown = 0.0
		lights.fill(0.0)
		skin.set_shader_parameter("formed", 0.0)
		sound(1.0, 1.2)
		await up()
		while goal < 1.0 and not going:
			to(goal + randf_range(0.05, 0.13))
			await pause(randf_range(0.35, 0.8))
		if going:
			return
		await open()
		await pause(1.4)
		if going:
			return
		await create_tween().tween_property(all, "modulate:a", 0.0, 0.4).finished
		if going:
			return
		n += 1
		create_tween().tween_property(all, "modulate:a", 1.0, 0.35)


func pause(time: float) -> void:                            # a tween goes with the screen, a timer would come back to nothing
	var t := create_tween()
	t.tween_interval(time)
	await t.finished


func film() -> void:
	while true:
		await pause(0.5)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("l%05d.jpg" % Time.get_ticks_msec()), 0.9)

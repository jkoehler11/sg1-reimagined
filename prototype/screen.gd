extends Control
## Magazine, sights, captions and where a hit came from; health is in team.gd. Everything is placed from the edges, so any shape of screen will do.

const Arsenal := preload("res://arsenal.gd")
var main: Node3D
var font := ThemeDB.fallback_font
var hit_time := 0.0
var hit_head := false
var hurt := 0.0
var hurt_from: Array = []
var veil := ColorRect.new()
var dark := ColorRect.new()
var film := 0.0
var film_on := false
var words := ["", "", 0.0]
var word_pages := []
var word_time := 1.0
var word_seen := 0.0
var word_box := Vector2.ZERO
var word_loud := 0.0
var voice_font := FontVariation.new()
var name_font := FontVariation.new()
var glass := StyleBoxFlat.new()
var edge := StyleBoxFlat.new()
const VOICES := {"O'Neill": Color(1.0, 0.83, 0.47), "Carter": Color(0.52, 0.83, 1.0), "Daniel": Color(0.57, 0.94, 0.74), "Teal'c": Color(1.0, 0.66, 0.4), "Dr. Fraiser": Color(0.95, 0.72, 0.86), "Hammond": Color(0.78, 0.8, 1.0),
	"Grey": Color(0.76, 0.88, 0.6), "Walter": Color(0.66, 0.84, 0.94), "Siler": Color(0.70, 0.80, 0.98), "Jacob": Color(0.86, 0.80, 0.62), "Thor": Color(0.8, 0.93, 0.93), "Anubis": Color(0.72, 0.6, 0.86), "First Prime": Color(0.93, 0.7, 0.42)}
const FACES := {"O'Neill": "oneill", "Carter": "carter", "Daniel": "jackson", "Teal'c": "tealc", "Dr. Fraiser": "doctor", "Hammond": "hammond", "Grey": "grey", "Walter": "walter", "Thor": "thor", "Jacob": "selmak", "Siler": "siler"}
var portraits := {}
const LIGHT := Color(0.86, 0.94, 1.0, 0.95)
const DIM := Color(0.02, 0.04, 0.06, 0.5)
const BLUE := Color(0.45, 0.85, 1.0)
var goal := ""
var goal_time := 0.0
var news := []
var kill_time := 0.0
var kill_words := ""
var pad := false
var hint := ""
var calm := false
var rest := 1.0
var on_enemy := false
var pictures := {}
var changed_to := ""
var changed_for := 0.0
const EDGE := """shader_type canvas_item;
uniform float hurt = 0.0;
uniform float low = 0.0;
void fragment() {
	float r = length((UV - 0.5) * vec2(1.25, 1.35));
	float dark = smoothstep(0.45, 1.05, r) * 0.55;
	float red = smoothstep(0.25, 0.85, r) * clamp(hurt + low * (0.6 + 0.4 * sin(TIME * 5.0)), 0.0, 1.0);
	COLOR = vec4(vec3(0.55, 0.0, 0.0) * red, max(dark, red * 0.85));
}"""


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	voice_font.base_font = font
	voice_font.variation_embolden = 0.25
	name_font.base_font = font
	name_font.variation_embolden = 0.9
	name_font.spacing_glyph = 2
	glass.set_corner_radius_all(7)
	glass.shadow_size = 14
	glass.anti_aliasing = true
	edge.draw_center = false
	edge.set_border_width_all(2)
	edge.set_corner_radius_all(8)
	var s := Shader.new()
	s.code = EDGE
	veil.material = ShaderMaterial.new()
	veil.material.shader = s
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.show_behind_parent = true
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dark.color = Color(0, 0, 0, 0)
	dark.mouse_filter = MOUSE_FILTER_IGNORE
	dark.show_behind_parent = true
	add_child(dark)
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## He takes another weapon: the cross shows it for a moment.
func changed(kind: String) -> void:
	changed_to = kind
	changed_for = 1.2


func subtitle(who: String, what: String, time: float) -> void:
	if what == "":
		words[2] = minf(words[2], 0.0)                         # what is there still fades
		return
	words = [who, what.replace("  ", " ").replace("Teal'C", "Teal'c"), time]
	word_time = time
	word_pages = pages(String(words[1]), word_size())


func cinema(on: bool) -> void:
	film_on = on
	if not on:
		fade(0.0, 0.4)


func fade(to: float, time: float) -> void:
	create_tween().tween_property(dark, "color:a", to, time)


func word_size() -> int:
	return [0, 21, 26, 33][clampi(int(main.options.values.get("captions", 2)), 0, 3)]


## The words cut into pages of two lines, each about as long as the other; each page with its share of the letters.
func pages(what: String, high: int) -> Array:
	var most := minf(minf(size.x * 0.62, high * 25.0), size.x - 700.0 - high * 5.0)      # clear of the team at the right
	var out := []
	if high == 0:
		return out
	var lines := wrapped(what, high, most)
	var many := ceili(lines.size() / 2.0)
	var least := most
	while least > high * 6.0 and wrapped(what, high, least * 0.94).size() <= lines.size():
		least *= 0.94                                          # no single word alone on the last line
	lines = wrapped(what, high, least)
	var all := maxf(what.length(), 1.0)
	for i in many:
		var part := lines.slice(i * 2, i * 2 + 2)
		out.append([part, " ".join(PackedStringArray(part)).length() / all])
	return out


func wrapped(what: String, high: int, most: float) -> Array:
	var list := []
	var line := ""
	for w in what.split(" ", false):
		if line and voice_font.get_string_size(line + " " + w, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x > most:
			list.append(line)
			line = w
		else:
			line = (line + " " + w).strip_edges()
	list.append(line)
	return list


## The picture of who speaks, taken of the models by people.gd (SG1_ICONS=1). Nothing when there is none.
func portrait(who: String) -> Texture2D:
	if not portraits.has(who):
		var file: String = main.content.path_join("portraits/%s.png" % FACES.get(who, "-"))
		var i := Image.load_from_file(file) if FileAccess.file_exists(file) else null
		if i:
			i.generate_mipmaps()
		portraits[who] = ImageTexture.create_from_image(i) if i else null
	return portraits[who]


## What is said: a dark glass plate with the speaker's colour at its edge, their picture and name, and three bars that move with the voice.
func spoken() -> void:
	var high := word_size()
	if high == 0 or word_pages.is_empty():
		return
	var share := 1.0 - clampf((words[2] - 0.4) / maxf(word_time - 0.4, 0.1), 0.0, 1.0)
	var part: Array = word_pages[-1]
	for p in word_pages:
		if share < p[1]:
			part = p
			break
		share -= p[1]
	var lines: Array = part[0]
	var step := high * 1.32
	var wide := 0.0
	for l in lines:
		wide = maxf(wide, voice_font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x)
	var a := word_seen
	var who := String(words[0])
	var colour: Color = VOICES.get(who, Color(0.78, 0.87, 0.95))
	var small := int(high * 0.66)
	var top := high * 1.12 if who else 0.0
	var called := name_font.get_string_size(who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
	var picture := portrait(who) if who else null
	var side := high * 3.3 if picture else 0.0
	var box := Vector2(maxf(wide, called + high * 1.3) + high * 1.7, lines.size() * step + top + high * 0.75)
	if picture:
		box = Vector2(box.x + side + high * 0.05, maxf(box.y, side + high * 0.7))
	word_box = box if word_box == Vector2.ZERO or a < 0.05 else word_box.lerp(box, 1.0 - exp(-get_process_delta_time() * 16.0))
	var under := (46.0 if film > 0.5 else 104.0) - (1.0 - a) * 7.0
	var at := Vector2(size.x / 2 - word_box.x / 2, size.y - under - word_box.y)
	if main.options.values.get("captions_plate", true):
		glass.bg_color = Color(0.012, 0.022, 0.034, 0.66 * a)
		glass.shadow_color = Color(0, 0, 0, 0.34 * a)
		draw_style_box(glass, Rect2(at, word_box))
		draw_rect(Rect2(at + Vector2(0, 7), Vector2(3, word_box.y - 14)), Color(colour, 0.95 * a))
	var x := size.x / 2
	var down := at.y + (word_box.y - (lines.size() * step + top + high * 0.75)) / 2      # beside the picture the words stand in the middle
	var left := at.x + high * 0.45 + side + high * 0.62
	if picture:
		var r := Rect2(at + Vector2(high * 0.45, (word_box.y - side) / 2), Vector2(side, side))
		draw_texture_rect(picture, r, false, Color(1, 1, 1, a))
		edge.border_color = Color(colour, (0.4 + 0.6 * word_loud) * a)
		draw_style_box(edge, r)
	if who:
		var y := down + high * 0.42 + small
		var begin := left if picture else x - (called + high * 0.9) / 2
		var loud := clampf((AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Voice"), 0) + 42.0) / 36.0, 0.0, 1.0)
		word_loud = lerpf(word_loud, loud, 1.0 - exp(-get_process_delta_time() * 18.0))
		for i in 3:
			var t := Time.get_ticks_msec() / 1000.0
			var tall := small * (0.18 + 0.72 * word_loud * (0.55 + 0.45 * sin(t * (11.0 + i * 3.7) + i * 2.1)))
			draw_rect(Rect2(begin + i * high * 0.17, y - small * 0.36 - tall / 2, high * 0.09, tall), Color(colour, 0.9 * a))
		draw_string_outline(name_font, Vector2(begin + high * 0.72, y), who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, small, 4, Color(0, 0, 0, 0.5 * a))
		draw_string(name_font, Vector2(begin + high * 0.72, y), who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(colour, a))
	for i in lines.size():
		var l: String = lines[i]
		var from := Vector2(left if picture else x - voice_font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x / 2, down + top + high * 1.22 + i * step)
		draw_string(voice_font, from + Vector2(0, 1.5), l, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Color(0, 0, 0, 0.6 * a))
		draw_string_outline(voice_font, from, l, HORIZONTAL_ALIGNMENT_LEFT, -1, high, 4, Color(0, 0, 0, 0.5 * a))
		draw_string(voice_font, from, l, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Color(0.965, 0.975, 0.985, a))


## Where the aim is: a mark in the world, held at the edge with an arrow when it is out of sight, and its name for a while.
func target() -> void:
	var o: Dictionary = main.mission.objective()
	if o.is_empty():
		return
	if o["name"] != goal:
		goal = o["name"]
		goal_time = 9.0
	var a := clampf(goal_time, 0.0, 1.0)
	if a > 0:
		var wide := font.get_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		plate(Rect2(size.x - 44 - maxf(wide, 130) - 18, 30, maxf(wide, 130) + 34, 62), a)
		draw_rect(Rect2(size.x - 28, 30, 3, 62), Color(BLUE, a))
		text(Vector2(size.x - 44, 52), "OBJECTIVE", 14, Color(BLUE, a), HORIZONTAL_ALIGNMENT_RIGHT)
		text(Vector2(size.x - 44, 80), goal, 21, Color(LIGHT, a), HORIZONTAL_ALIGNMENT_RIGHT)
		if o.get("more"):
			text(Vector2(size.x - 44, 114), o["more"], 16, Color(LIGHT, a * 0.85), HORIZONTAL_ALIGNMENT_RIGHT)
	var camera := get_viewport().get_camera_3d()
	if o.has("stays"):
		if a < 1.0:                                            # smaller, but there as long as it holds
			text(Vector2(size.x - 44, 48), goal, 16, Color(LIGHT, 0.8 * (1.0 - a)), HORIZONTAL_ALIGNMENT_RIGHT)
			draw_rect(Rect2(size.x - 34, 34, 3, 18), Color(BLUE, 0.8 * (1.0 - a)))
		if camera and guided(o, camera):
			return
	var away: float = o["at"].distance_to(main.player.global_position)
	if not camera or away < 3.0:
		return
	var at := camera.unproject_position(o["at"])
	if camera.is_position_behind(o["at"]):
		at = size - at
		at.y = size.y
	var held := at.clamp(Vector2(70, 130), size - Vector2(70, 190))
	var clear_ := 0.4 if at.distance_to(size / 2) < 90 else 0.9       # out of the way of the sights
	draw_colored_polygon(diamond(held, 10), Color(0, 0, 0, 0.45 * clear_))
	draw_colored_polygon(diamond(held, 7), Color(BLUE, clear_))
	if held.distance_to(at) > 4:
		var to := (at - held).normalized()
		draw_colored_polygon(PackedVector2Array([held + to * 25, held + to * 15 + to.orthogonal() * 7, held + to * 15 - to.orthogonal() * 7]), Color(BLUE, 0.9))
	text(held + Vector2(0, 28), "%d m" % away, 15, Color(LIGHT, clear_), HORIZONTAL_ALIGNMENT_CENTER)


## Marks of guide.gd: red over everybody who has to fall, green on the Humvee. True when the place itself needs no mark: he stands where he has to shoot from.
func guided(o: Dictionary, camera: Camera3D) -> bool:
	var red := Color(1.0, 0.3, 0.18)
	var nearest: Node3D
	var best := INF
	var any := false
	for who in o["foes"]:
		if not is_instance_valid(who):
			continue
		var top: Vector3 = who.global_position + Vector3.UP * 2.15
		var far: float = camera.global_position.distance_to(top)
		if far < best:
			best = far
			nearest = who
		if camera.is_position_behind(top):
			continue
		var at := camera.unproject_position(top)
		if not Rect2(Vector2.ZERO, size).has_point(at):
			continue
		any = true
		at.y -= 9.0
		for k in [[8.5, Color(0, 0, 0, 0.5)], [6.0, Color(red, 0.95)]]:      # points down at his head
			draw_colored_polygon(PackedVector2Array([at + Vector2(-k[0], -k[0] * 1.1), at + Vector2(k[0], -k[0] * 1.1), at + Vector2(0, k[0] * 0.75)]), k[1])
		text(at + Vector2(0, -13), "%d m" % far, 12, Color(LIGHT, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	if nearest and not any:                                   # none of them is in the picture: which way to turn
		var held := edge_point(nearest.global_position + Vector3.UP * 1.5, camera)
		draw_colored_polygon(diamond(held[0], 9), Color(0, 0, 0, 0.45))
		draw_colored_polygon(PackedVector2Array([held[0] + held[1] * 15, held[0] + held[1].orthogonal() * 8, held[0] - held[1].orthogonal() * 8]), Color(red, 0.95))
	if o["foes"]:
		text(Vector2(size.x - 44, 70 if goal_time <= 0.0 else 138), "%d Jaffa left" % o["foes"].size(), 15, Color(red, 0.95), HORIZONTAL_ALIGNMENT_RIGHT)
	var car: Node3D = o["car"]
	if car:
		var top := car.global_position + Vector3.UP * 3.0
		var hit: bool = Time.get_ticks_msec() - main.mission.heard.get("hummvee_need_help_st", -99999) < 2600
		var colour := red if hit and fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.3 else Color(0.45, 0.95, 0.6)
		var held := edge_point(top, camera)
		draw_colored_polygon(diamond(held[0], 8), Color(0, 0, 0, 0.5))
		draw_colored_polygon(diamond(held[0], 5.5), colour)
		text(held[0] + Vector2(0, -14), "HUMVEE UNDER FIRE" if hit else "HUMVEE", 13, Color(colour, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	return not o["foes"].is_empty() and main.player.global_position.distance_to(o["at"]) < 16.0


## Where a place is on the screen, held inside its edges, and which way it lies from there.
func edge_point(place: Vector3, camera: Camera3D) -> Array:
	var at := camera.unproject_position(place)
	if camera.is_position_behind(place):
		at = size - at
		at.y = size.y
	var held := at.clamp(Vector2(70, 150), size - Vector2(70, 190))
	return [held, (at - held).normalized() if held.distance_to(at) > 1.0 else Vector2.DOWN]


func diamond(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])


## A dark strip that ends softly on both sides.
func plate(r: Rect2, a := 1.0) -> void:
	var c := Color(0.01, 0.03, 0.05, 0.42 * a)
	var none := Color(c, 0)
	var x := r.size.x * 0.25
	draw_polygon(PackedVector2Array([r.position, r.position + Vector2(x, 0), r.position + Vector2(x, r.size.y), r.position + Vector2(0, r.size.y)]), PackedColorArray([none, c, c, none]))
	draw_polygon(PackedVector2Array([r.position + Vector2(x, 0), r.end - Vector2(0, r.size.y), r.end, r.position + Vector2(x, r.size.y)]), PackedColorArray([c, c, c, c]))


## Which way he looks, with the aim, his own people and the enemies who are after him.
func compass(p: Node3D) -> void:
	var half := minf(290.0, size.x * 0.2)
	var mid := Vector2(size.x / 2, 44)
	var open := deg_to_rad(75.0)
	var place := func(angle: float) -> float: return wrapf(angle - p.yaw, -PI, PI) / open * -half
	var pale := func(x: float) -> float: return clampf((half - absf(x)) / 70.0, 0.0, 1.0)
	for i in 24:
		var x: float = place.call(-i * PI / 12)
		var a: float = pale.call(x)
		if absf(x) >= half:
			continue
		if i % 6 == 0:
			text(mid + Vector2(x, 5), "NESW"[i / 6], 19, Color(LIGHT, a), HORIZONTAL_ALIGNMENT_CENTER)
		elif i % 3 == 0:
			text(mid + Vector2(x, 4), ["NE", "SE", "SW", "NW"][i / 6], 13, Color(LIGHT, a * 0.75), HORIZONTAL_ALIGNMENT_CENTER)
		else:
			draw_line(mid + Vector2(x, -6), mid + Vector2(x, 2), Color(LIGHT, a * 0.5), 1.5)
	draw_line(mid + Vector2(-half, 13), mid + Vector2(half, 13), Color(LIGHT, 0.18), 1.0)
	draw_colored_polygon(PackedVector2Array([mid + Vector2(0, 14), mid + Vector2(5, 21), mid + Vector2(-5, 21)]), LIGHT)
	var show_ := func(at: Vector3, colour: Color, r: float) -> void:
		var d: Vector3 = at - p.global_position
		var x: float = clampf(place.call(atan2(-d.x, -d.z)), -half, half)
		draw_colored_polygon(diamond(mid + Vector2(x, 13), r + 2), Color(0, 0, 0, 0.5))
		draw_colored_polygon(diamond(mid + Vector2(x, 13), r), colour)
	for who in main.team_here():
		if who.visible and who.health > 0:
			show_.call(who.global_position, Color(0.45, 0.95, 0.6, 0.8), 3.0)
	for who in get_tree().get_nodes_in_group("team1"):
		if who.awake and who.visible and who.dead <= 0 and not who.stunned and who.global_position.distance_to(p.global_position) < 45:
			show_.call(who.global_position, Color(1, 0.28, 0.18, 0.95), 4.0)
	var o: Dictionary = main.mission.objective() if not main.waves else {}
	if o:
		show_.call(o["at"], Color(BLUE, 1.0), 6.0)


## An enemy who is about to notice him: an arc on that side that fills up.
func noticing(p: Node3D, middle: Vector2) -> void:
	for who in get_tree().get_nodes_in_group("team1"):
		if who.awake or not who.visible or who.stunned or who.dead > 0 or who.seen <= 0.03 or who.enemy != p:
			continue
		var d: Vector3 = Basis(Vector3.UP, p.yaw).inverse() * (who.global_position - p.global_position)
		var angle := atan2(d.x, -d.z) - PI / 2
		var full: float = clampf(who.seen / who.NOTICE, 0.0, 1.0)
		draw_arc(middle, 172, angle - 0.17, angle + 0.17, 14, Color(0, 0, 0, 0.45), 9.0, true)
		draw_arc(middle, 172, angle - 0.17 * full, angle + 0.17 * full, 14, Color(1, 1, 1).lerp(Color(1, 0.65, 0.1), full), 6.0, true)


## What just happened, over the weapon at the left: things picked up, checkpoints.
func feed(what: String, colour := LIGHT) -> void:
	news.push_front([what, 4.0, colour])
	if news.size() > 4:
		news.pop_back()


func stunned() -> void:
	kill_time = 0.6
	hit_head = false
	kill_words = "STUNNED"


func killed(head: bool) -> void:
	kill_time = 0.6
	hit_head = head
	kill_words = "HEADSHOT" if head else "ENEMY DOWN"


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.4:
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	if event.is_action_pressed("info"):
		goal_time = 6.0


## A key as it looks on the keyboard, or a round button on the controller; then what it does.
func prompt(at: Vector2, key: String, button: String, what: String, colour := LIGHT) -> void:
	var k := button if pad else key
	var wide := font.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var cap := maxf(wide + 18, 32)
	var all := cap + 12 + font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var from := at - Vector2(all / 2, 0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.04, 0.06, 0.75)
	box.border_color = colour
	box.set_border_width_all(2)
	box.set_corner_radius_all(16 if pad else 6)
	draw_style_box(box, Rect2(from - Vector2(0, 16), Vector2(cap, 32)))
	draw_string(font, from + Vector2((cap - wide) / 2, 7), k, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, colour)
	text(from + Vector2(cap + 12, 8), what, 22, colour)


## How a scene is skipped, and while the key is held a ring that fills, with the seconds that are left in it.
func skipping() -> void:
	var held: float = main.skip_held / main.SKIP
	var at := Vector2(size.x - 72, 58)
	if held <= 0.0:
		text(Vector2(size.x - 44, 44), "Hold %s to skip" % ("A" if pad else "Space"), 15, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_RIGHT)
		return
	draw_circle(at, 30.0, Color(0.02, 0.04, 0.06, 0.7))
	draw_arc(at, 25.0, 0, TAU, 64, Color(1, 1, 1, 0.22), 5.0, true)
	draw_arc(at, 25.0, -PI / 2, -PI / 2 + TAU * held, 64, Color(1.0, 0.82, 0.45), 5.0, true)
	text(at + Vector2(0, 8), str(ceili(main.SKIP - main.skip_held)), 22, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	text(at + Vector2(-44, 7), "Skipping", 18, LIGHT, HORIZONTAL_ALIGNMENT_RIGHT)


func hit(head: bool) -> void:
	hit_time = 0.22
	hit_head = head


func wounded(way: Vector3, strength: float) -> void:
	hurt = minf(hurt + strength, 0.9)
	if way:
		hurt_from.append([way, 1.2])


func _process(delta: float) -> void:
	hit_time -= delta
	kill_time -= delta
	goal_time -= delta
	changed_for -= delta
	for n in news:
		n[1] -= delta
	news = news.filter(func(n): return n[1] > 0)
	hint = main.hud["use"].text if main.hud.has("use") else ""
	words[2] -= delta
	word_seen = move_toward(word_seen, 1.0 if words[2] > 0.0 else 0.0, delta * (7.0 if words[2] > 0.0 else 4.0))
	film = move_toward(film, 1.0 if film_on else 0.0, delta * 2.5)
	hurt = move_toward(hurt, 0.0, delta * 0.9)
	for h in hurt_from:
		h[1] -= delta
	hurt_from = hurt_from.filter(func(h): return h[1] > 0)
	if main.player:
		veil.material.set_shader_parameter("hurt", hurt)
		veil.material.set_shader_parameter("low", clampf((300.0 - main.player.health) / 400.0, 0.0, 0.6) if main.player.health > 0 else 0.8)
	queue_redraw()


func text(at: Vector2, words: String, size_: int, colour := LIGHT, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	at.x -= wide if align == HORIZONTAL_ALIGNMENT_RIGHT else wide / 2 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, 5, Color(0, 0, 0, 0.6))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, colour)


func _draw() -> void:
	var p: CharacterBody3D = main.player
	if not p:
		return
	if film > 0:
		var band := size.y * 0.09 * film
		draw_rect(Rect2(0, 0, size.x, band), Color.BLACK)
		draw_rect(Rect2(0, size.y - band, size.x, band), Color.BLACK)
	if word_seen > 0.01:
		spoken()
	if film_on:
		skipping()
		return
	var middle := size / 2
	compass(p)
	if hint and main.reach_for:                              # the weapon that lies there, over the words
		var seen_ := picture(main.reach_for)
		draw_texture_rect(seen_, Rect2(Vector2(size.x / 2 - 90, size.y - 336), Vector2(180, 72)), false, Color(1, 1, 1, 0.95))
	if hint:
		prompt(Vector2(size.x / 2, size.y - 235), hint.get_slice(" / ", 0), hint.get_slice(" / ", 1).get_slice("   ", 0), hint.get_slice("   ", 1)) if hint.contains("   ") else text(Vector2(size.x / 2, size.y - 228), hint, 22, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	if main.waves:
		text(Vector2(size.x - 44, 48), "WAVE %d     JAFFA DOWN %d" % [main.wave, main.kills], 18, Color(LIGHT, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		target()
	for i in news.size():
		var a := clampf(news[i][1], 0.0, 1.0)
		text(Vector2(44, size.y - 126 - i * 28), news[i][0], 18, Color(news[i][2], a * 0.95))
	calm = main.options.values["fade"] and not p.car and p.since_shot > 7.0 and p.health >= p.FULL * 0.95 and hurt <= 0 and p.reloading <= 0
	rest = move_toward(rest, 0.0 if calm else 1.0, get_process_delta_time() * (0.8 if calm else 6.0))
	draw_set_transform(Vector2(0, (1.0 - rest) * 260.0))      # out of sight below while nothing happens, if he wants that
	if p.car:
		plate_left(Rect2(28, size.y - 92, 222, 70))
		text(Vector2(132, size.y - 42), "%d" % absf(p.car.speed * 3.6), 46, LIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
		text(Vector2(144, size.y - 42), "km/h", 18, Color(LIGHT, 0.7))
		draw_set_transform(Vector2.ZERO)
		return
	var w: Dictionary = Arsenal.ALL[p.arm_now]
	var few: bool = p.clip <= w["clip"] * 0.2 and not w.has("refill") and p.arm_now != "none"
	if p.arm_now != "none":
		armed(p, w, few)
	draw_set_transform(Vector2.ZERO)
	noticing(p, middle)
	var zoom := Input.is_action_pressed("zoom")
	if p.reloading > 0:
		draw_arc(middle, 24, 0, TAU, 40, Color(0, 0, 0, 0.35), 4.0, true)
		draw_arc(middle, 24, -PI / 2, -PI / 2 + TAU * (1.0 - p.reloading / p.reload_full), 40, Color(LIGHT, 0.9), 3.0, true)
	elif p.dead <= 0:
		var c := Color(1, 0.3, 0.2) if on_enemy else LIGHT
		var dim: float = 1.0 - p.view.aimed if p.view and p.view.visible and p.arm_now in ["p90", "pistol", "spas12"] else 1.0      # the sights do it then
		c.a = dim
		var gap: float = (3.0 if zoom else 6.0) + p.kick * 260.0 + Vector2(p.velocity.x, p.velocity.z).length() * (0.5 if zoom else 1.4)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(middle + d * gap, middle + d * (gap + 9), Color(0, 0, 0, 0.5 * dim), 4.0)
			draw_line(middle + d * gap, middle + d * (gap + 9), c, 2.0)
		if w.get("pellets", 1) > 1:                             # where the shot goes
			draw_arc(middle, gap + 22.0, 0, TAU, 48, Color(0, 0, 0, 0.35 * dim), 3.5, true)
			draw_arc(middle, gap + 22.0, 0, TAU, 48, Color(c, 0.7 * dim), 1.6, true)
		draw_circle(middle, 2.4, Color(0, 0, 0, 0.5 * dim))
		draw_circle(middle, 1.5, c)
		if few and p.pocket > 0:
			prompt(middle + Vector2(0, 92), "R", "X", "Reload", Color(1, 0.75, 0.35, 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.008)))
		elif p.clip + p.pocket == 0 and not w.has("refill") and p.arm_now != "none":
			text(middle + Vector2(0, 98), "NO AMMO", 20, Color(1, 0.35, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
	if hit_time > 0 or kill_time > 0:
		var dead_: bool = kill_time > 0
		var a := clampf(maxf(hit_time * 5, kill_time * 3), 0.0, 1.0)
		var c := Color(1, 0.22, 0.12, a) if hit_head or dead_ else Color(1, 1, 1, a)
		var far := 9.0 + (kill_time * 16.0 if dead_ else 0.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(middle + d * far, middle + d * (far + 9), Color(0, 0, 0, a * 0.5), 5.0, true)
			draw_line(middle + d * far, middle + d * (far + 9), c, 2.8, true)
		if dead_:
			text(middle + Vector2(0, 58), kill_words, 17, c, HORIZONTAL_ALIGNMENT_CENTER)
	for h in hurt_from:
		var here: Vector3 = Basis(Vector3.UP, p.yaw).inverse() * -h[0]
		var angle := atan2(here.x, -here.z) - PI / 2
		var a := minf(h[1], 0.85)
		var tip := Vector2.from_angle(angle)
		draw_arc(middle, 140, angle - 0.3, angle + 0.3, 18, Color(1, 0.16, 0.08, a), 8.0, true)
		draw_colored_polygon(PackedVector2Array([middle + tip * 164, middle + tip * 147 + tip.orthogonal() * 12, middle + tip * 147 - tip.orthogonal() * 12]), Color(1, 0.16, 0.08, a))


func plate_left(r: Rect2) -> void:
	var c := Color(0.01, 0.03, 0.05, 0.42)
	var x := r.size.x * 0.7
	draw_rect(Rect2(r.position, Vector2(x, r.size.y)), c)
	draw_polygon(PackedVector2Array([r.position + Vector2(x, 0), r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(x, r.size.y)]), PackedColorArray([c, Color(c, 0), Color(c, 0), c]))


## Bottom left, the weapon in hand, small: its picture and name, the rounds, and beside it the cross of the controller with what left and right would take.
func armed(p: Node3D, w: Dictionary, few: bool) -> void:
	var right := Vector2(208, size.y - 36)
	plate_left(Rect2(right.x - 180, right.y - 58, 420, 72))
	var warm := Color(1, 0.42, 0.28)
	var energy: bool = w.has("refill")
	draw_texture_rect(picture(p.arm_now), Rect2(right + Vector2(-166, -54), Vector2(92, 37)), false, Color(1, 1, 1, 0.5 if p.reloading > 0 or p.swapping > 0 else 1.0))
	text(right + Vector2(-164, 3), "RELOADING" if p.reloading > 0 else w["name"], 13, Color(1, 0.75, 0.35) if p.reloading > 0 else Color(LIGHT, 0.85))
	var share: float = p.kit[p.arm_now]["charge"] / w["clip"] if energy else float(p.clip) / w["clip"]
	if energy:                                               # it never runs dry, it only has to fill up again
		var bolt_ := PackedVector2Array([Vector2(5, -14), Vector2(-5, 2), Vector2(0, 2), Vector2(-4, 14), Vector2(7, -4), Vector2(1, -4)])
		for i in bolt_.size():
			bolt_[i] += right + Vector2(-34, -30)
		draw_colored_polygon(bolt_, Color(0.5, 0.75, 1.0) if p.arm_now == "zat" else Color(1.0, 0.72, 0.35))
		text(right + Vector2(0, -21), "%d" % p.clip, 26, LIGHT if p.clip > 0 else warm, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		text(right + Vector2(0, -21), "/%d" % p.pocket, 14, Color(LIGHT, 0.7), HORIZONTAL_ALIGNMENT_RIGHT)
		text(right + Vector2(-34, -21), "%d" % p.clip, 28, warm if few else LIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(right + Vector2(-62, -5), Vector2(62, 4)), Color(LIGHT, 0.18))
	draw_rect(Rect2(right + Vector2(-62, -5), Vector2(62 * clampf(share, 0.0, 1.0), 4)), warm if few or energy and p.clip == 0 else Color(0.5, 0.75, 1.0) if energy else Color(LIGHT, 0.9))
	cross(right + Vector2(116, -24), p)


func cross(at: Vector2, p: Node3D) -> void:
	var all: Array = p.carried()
	var many := all.size() > 1
	var arm := 9.0
	var long := 25.0
	var shape := PackedVector2Array([Vector2(-arm, -long), Vector2(arm, -long), Vector2(arm, -arm), Vector2(long, -arm), Vector2(long, arm), Vector2(arm, arm),
		Vector2(arm, long), Vector2(-arm, long), Vector2(-arm, arm), Vector2(-long, arm), Vector2(-long, -arm), Vector2(-arm, -arm)])
	for i in shape.size():
		shape[i] += at
	draw_colored_polygon(shape, Color(0.02, 0.04, 0.06, 0.62))
	shape.append(shape[0])
	draw_polyline(shape, Color(LIGHT, 0.6), 1.4, true)
	draw_circle(at, 3.5, Color(LIGHT, 0.18))
	for way in [-1, 1]:
		var lit: bool = Input.is_action_pressed("arm_next" if way > 0 else "arm_before")
		var tip := at + Vector2(way * (long - 5), 0)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-way * 8, -5), tip + Vector2(-way * 8, 5)]), Color(BLUE, 1.0) if lit else Color(LIGHT, 0.9 if many else 0.25))
		if not many:
			continue
		var kind: String = p.beside_arm(way)
		var wide := Vector2(50, 20)
		var spot := Rect2(at + Vector2(way * (long + 8) - (wide.x if way < 0 else 0.0), -wide.y / 2), wide)
		draw_texture_rect(picture(kind, true), spot, false, Color(BLUE, 1.0) if lit else Color(LIGHT, 0.88))
		if not pad:
			text(spot.get_center() + Vector2(0, 26), "Z" if way < 0 else "X", 12, Color(LIGHT, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	# up: the torch, down: the aim
	var up := at + Vector2(0, -long + 9)
	draw_rect(Rect2(up + Vector2(-2, -1), Vector2(4, 7)), Color(LIGHT, 0.9 if p.torch_on else 0.45))
	draw_colored_polygon(PackedVector2Array([up + Vector2(-2, -1), up + Vector2(-4.5, -5), up + Vector2(4.5, -5), up + Vector2(2, -1)]), Color(1, 0.9, 0.6, 1.0) if p.torch_on else Color(LIGHT, 0.45))
	draw_colored_polygon(diamond(at + Vector2(0, long - 9), 4.5), Color(BLUE, 0.9))
	if many and all.size() > 2:                              # which of all he has
		for i in all.size():
			draw_circle(at + Vector2((i - (all.size() - 1) / 2.0) * 8.0, long + 9), 2.4, Color(LIGHT, 1.0 if all[i] == p.arm_now else 0.35))


## The weapon from the side, with its muzzle to the left: as it looks, or as a plain shape for a sign. Made once each.
func picture(kind: String, plain := false) -> Texture2D:
	var key := kind + ("-" if plain else "")
	if not pictures.has(key):
		pictures[key] = photograph(kind, plain)
	return pictures[key]


func photograph(kind: String, plain: bool) -> Texture2D:
	var room := SubViewport.new()
	room.size = Vector2i(200, 80) if plain else Vector2i(500, 200)
	room.transparent_bg = true
	room.own_world_3d = true
	room.msaa_3d = Viewport.MSAA_8X
	room.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(room)
	var gun: Node3D = main.copy_of(kind)
	room.add_child(gun)
	var box := AABB()
	var start := true
	for m in main.meshes(gun):
		var one: AABB = m.global_transform * m.mesh.get_aabb()
		box = one if start else box.merge(one)
		start = false
		if plain:
			var white := StandardMaterial3D.new()
			white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			white.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.material_override = white
	var long := box.size.max_axis_index()
	var thin := box.size.min_axis_index()
	var tall := 3 - long - thin
	var mouth := box.get_center()
	for b in gun.find_children("*", "Skeleton3D", true, false):
		for i in b.get_bone_count():
			if b.get_bone_name(i).to_lower() == "muzzle_flash":
				mouth = b.global_transform * b.get_bone_global_rest(i).origin
	var up := Vector3.ZERO
	up[tall] = UPSIDE.get(kind, 1.0)
	var left := Vector3.ZERO
	left[long] = signf(mouth[long] - box.get_center()[long]) if absf(mouth[long] - box.get_center()[long]) > 0.01 else 1.0
	var axis := up.cross(left)                                # from there the muzzle is at the left
	var eye := Camera3D.new()
	room.add_child(eye)
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.look_at_from_position(box.get_center() + axis * (box.size.length() + 0.5), box.get_center(), up)
	eye.size = maxf(box.size[long] / 2.5, box.size[tall]) * 1.06
	if box.size[long] > 1.4:                                  # a staff would be a line: its head end is enough
		eye.size = box.size[long] * 0.24
		eye.global_position += left * (box.size[long] * 0.5 - eye.size * 2.5 * 0.49)
	eye.current = true
	if not plain:
		var around := WorldEnvironment.new()
		around.environment = Environment.new()
		around.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		around.environment.ambient_light_color = Color(0.75, 0.85, 1.0)
		around.environment.ambient_light_energy = 0.9
		around.environment.background_mode = Environment.BG_CLEAR_COLOR
		around.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		room.add_child(around)
		for l in [[axis * 0.7 + up * 1.0 + left * 0.5, 3.2, Color(1, 0.96, 0.9)], [up * 0.5 - left * 1.0 + axis * 0.4, 1.8, Color(0.6, 0.8, 1.0)]]:
			var sun := DirectionalLight3D.new()
			room.add_child(sun)
			sun.look_at_from_position(l[0], Vector3.ZERO, axis if absf(l[0].normalized().dot(axis)) < 0.9 else left)
			sun.light_energy = l[1]
			sun.light_color = l[2]
	if OS.has_environment("SG1_TEST"):
		print("piece picture of %s: %s, up %s, muzzle %s" % [kind, box.size, up, left])
	return room.get_texture()


const UPSIDE := {}                                           # whose own up is down

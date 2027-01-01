extends Control
## Bottom right: his health, and his people stacked upwards from just above it. Each has a picture, the name beside it and the health below the name.
## With "frames" on, each stands in the border of the original's display (HUD_Main), drawn anew from its corners so that it is sharp at any size.
const WIDE := 300.0                                        # he himself
const SLIM := 195.0                                        # each of the others
const EDGE := 28.0                                         # from the sides of the screen
const GAP := 8.0
const OWN := 84.0                                          # how high he is, and each of the others
const OTHER := 60.0
const RECOVERS := 8.0                                      # seconds one of the squad stays down (pawn.gd)
const LIGHT := Color(0.86, 0.94, 1.0)
const GOOD := Color(0.30, 0.80, 0.98)
const WARN := Color(1.0, 0.70, 0.26)
const BAD := Color(1.0, 0.27, 0.18)
const BAR := """shader_type canvas_item;
uniform float share = 1.0;
uniform float late = 1.0;
uniform float hit = 0.0;
uniform vec2 size = vec2(200.0, 12.0);
uniform vec3 tint : source_color = vec3(0.3, 0.8, 1.0);
float box(vec2 q, vec2 half_, float cut) {                 // a box without its corners
	q = abs(q) - half_;
	return max(max(q.x, q.y), (q.x + q.y + cut) * 0.7071);
}
void fragment() {
	vec2 p = UV * size;
	float px = max(fwidth(p.x), 0.001);
	vec2 q = p - size * 0.5;
	float outer = box(q, size * 0.5, size.y * 0.34);
	float inner = box(q, size * 0.5 - 2.5, size.y * 0.34 - 1.0);
	float in_ = clamp(0.5 - inner / px, 0.0, 1.0);
	float u = clamp((p.x - 2.5) / (size.x - 5.0), 0.0, 1.0);
	float v = (p.y - 2.5) / (size.y - 5.0);
	vec4 c = vec4(0.01, 0.025, 0.04, 0.78 * clamp(0.5 - outer / px, 0.0, 1.0));
	float rim = clamp(1.0 - abs(outer + 0.6) / max(px, 0.8), 0.0, 1.0);
	c = mix(c, vec4(mix(tint, vec3(0.85, 0.93, 1.0), 0.6), 0.55), rim * 0.8);
	c = mix(c, vec4(1.0, 0.86, 0.70, 0.92), in_ * step(share, u) * step(u, late));      // what the last hit took
	float to = (u - share) * (size.x - 5.0) / px;
	float full = in_ * clamp(0.5 - to, 0.0, 1.0) * step(0.001, share);
	vec3 fill = tint * mix(0.62, 1.0, u / max(share, 0.05));
	fill = mix(fill, vec3(1.0), 0.30 * (1.0 - smoothstep(0.0, 0.5, v)));
	fill *= 1.0 - 0.28 * smoothstep(0.5, 1.0, v);
	fill += vec3(0.5) * smoothstep(-4.0 / size.x, 0.0, u - share) * step(share, 0.995);      // a bright end
	c = mix(c, vec4(mix(fill, vec3(1.0), hit * 0.6), 1.0), full);
	float mark = clamp(1.0 - abs(fract(u * 4.0 + 0.5) - 0.5) * (size.x - 5.0) / 4.0 / max(px, 0.7), 0.0, 1.0) * step(0.1, u) * step(u, 0.9);
	c.rgb = mix(c.rgb, vec3(0.0, 0.02, 0.04), mark * in_ * 0.45);      // each quarter
	COLOR = vec4(c.rgb, c.a * COLOR.a);
}"""
var main: Node3D
var font := ThemeDB.fallback_font
var name_font := FontVariation.new()
var made := Shader.new()
var bars: Array[ColorRect] = []
var known := {}                                            # of each: the health shown, and what it was before the last hit


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	made.code = BAR
	name_font.base_font = font
	name_font.variation_embolden = 0.6
	name_font.spacing_glyph = 1


func _process(delta: float) -> void:
	visible = main.player != null and not main.screen.film_on
	if not visible:
		return
	var p: Node3D = main.player
	follow(p, p.health / p.FULL, delta)
	for who in main.team_here():
		follow(who, 1.0 - who.down / RECOVERS if out(who) else who.health / who.full, delta)
	position.y = (1.0 - main.screen.rest) * 480.0             # out of sight below while nothing happens, if he wants that
	queue_redraw()


func out(who: Node3D) -> bool:
	return who.dead > 0 or who.health <= 0


func follow(who: Node3D, to: float, delta: float) -> void:
	to = clampf(to, 0.0, 1.0)
	var k: Array = known.get_or_add(who.get_instance_id(), [to, to])
	k[0] = move_toward(k[0], to, delta * 0.7)
	k[1] = maxf(move_toward(k[1], k[0], delta * 0.35), k[0])


func _draw() -> void:
	var p: Node3D = main.player
	if not p:
		return
	var people: Array = main.team_here()
	while bars.size() < people.size() + 1:
		bars.append(new_bar())
	for i in bars.size():
		bars[i].visible = i <= people.size()
	var framed: bool = main.options.values.get("frames", true)
	var at := Vector2(size.x - EDGE - WIDE, size.y - EDGE - OWN)
	if not framed:
		var tall := people.size() * (OTHER + GAP)
		shade(Rect2(at.x - 70.0, at.y - 6.0, WIDE + 70.0 + EDGE, OWN + 6.0 + EDGE))
		if tall > 0:
			shade(Rect2(size.x - EDGE - SLIM - 70.0, at.y - tall - 10.0, SLIM + 70.0 + EDGE, tall + 4.0))
	row(Rect2(at, Vector2(WIDE, OWN)), p, "O'Neill", true, bars[0], framed)
	for i in people.size():
		at.y -= OTHER + GAP
		row(Rect2(Vector2(size.x - EDGE - SLIM, at.y), Vector2(SLIM, OTHER)), people[i], main.full_name(people[i].tag), false, bars[i + 1], framed)


func new_bar() -> ColorRect:
	var b := ColorRect.new()
	b.material = ShaderMaterial.new()
	b.material.shader = made
	b.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(b)
	return b


## The picture at the left, beside it the name, below the name the bar.
func row(r: Rect2, who: Node3D, called: String, own: bool, b: ColorRect, framed: bool) -> void:
	var k: Array = known.get(who.get_instance_id(), [1.0, 1.0])
	var share: float = k[0]
	var gone: bool = not own and out(who)
	var struck := clampf((k[1] - share) * 5.0, 0.0, 1.0)
	var tint := BAD if gone or share <= 0.3 else BAD.lerp(WARN, (share - 0.3) / 0.15) if share < 0.45 else WARN.lerp(GOOD, clampf((share - 0.45) / 0.2, 0.0, 1.0))
	var beat := 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.009) if share <= 0.3 or gone else 1.0
	var high := r.size.y
	var meant: bool = not own and not gone and is_instance_valid(main.chosen_one) and main.chosen_one == who      # the next order is for him
	if framed:
		border(r, Color(LIGHT, 0.85).lerp(Color(BAD, 0.95), maxf(struck, (1.0 - beat) * 2.0)), meant)
	elif meant:
		draw_colored_polygon(cut_box(r.grow(3.0), high * 0.16), Color(GOOD, 0.35))
	var inset := high * 0.085 if framed else 3.0
	var side := high - inset * 2.0
	face(Rect2(r.position + Vector2(high * 0.09 if framed else 0.0, inset), Vector2(side, side)), called, tint, gone, framed)
	var left := r.position.x + high * (1.07 if framed else 1.05)
	var right := r.end.x - (high * 0.13 if framed else 0.0)
	var big := 18 if own else 15
	var line := r.position.y + high * ((0.43 if own else 0.45) if framed else (0.42 if own else 0.44))
	words(name_font, Vector2(left, line), called.to_upper(), big, Color(LIGHT, 0.95) if not gone else Color(1.0, 0.55, 0.45))
	if gone:
		words(font, Vector2(right, line), "DOWN", big - 2, Color(BAD, beat), true)
	elif not own:
		var x := right - 18.0
		for s in [["F", fires(who)], ["C", who.covering]]:
			if s[1]:
				sign_(Vector2(x, line - 15.0), s[0])
				x -= 22.0
	else:
		words(name_font, Vector2(right, line + 1.0), "%d" % ceili(share * 100.0), 25, LIGHT if share > 0.3 else BAD, true)
		var x := right - 66.0
		if not who.car:
			stance(Vector2(x, line - 5.0), who.crouched)
		if who.torch_on and not who.car:
			torch(Vector2(x - 26.0, line - 6.0))
	var tall := 15.0 if own else 10.0
	b.position = Vector2(left, line + (8.0 if own else 7.0))
	b.size = Vector2(right - left, tall)
	b.modulate.a = 0.75 if gone else 1.0
	b.material.set_shader_parameter("size", b.size)
	b.material.set_shader_parameter("share", share)
	b.material.set_shader_parameter("late", k[1])
	b.material.set_shader_parameter("hit", struck * 0.8)
	b.material.set_shader_parameter("tint", tint * beat)


func face(r: Rect2, called: String, tint: Color, gone: bool, framed: bool) -> void:
	var cut := r.size.x * (0.24 if framed else 0.16)
	var shape := cut_box(r, cut)
	var seen: Texture2D = main.screen.portrait(called)
	draw_colored_polygon(shape, Color(0.03, 0.06, 0.09, 0.85))
	if seen:
		var uv := PackedVector2Array()
		for s in shape:
			uv.append((s - r.position) / r.size * 0.94 + Vector2.ONE * 0.03)      # its own round corners stay outside
		draw_colored_polygon(shape, Color(0.6, 0.38, 0.36) if gone else Color.WHITE, uv, seen)
	else:
		words(name_font, r.get_center() + Vector2(-r.size.x * 0.14, r.size.y * 0.17), called.left(1), int(r.size.y * 0.5), LIGHT)
	shape.append(shape[0])
	if not framed:
		draw_polyline(shape, Color(tint.lerp(LIGHT, 0.35), 0.8), 1.5, true)


func cut_box(r: Rect2, c: float) -> PackedVector2Array:
	var a := r.position
	var e := r.end
	return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(e.x - c, a.y), Vector2(e.x, a.y + c), Vector2(e.x, e.y - c), Vector2(e.x - c, e.y), Vector2(a.x + c, e.y), Vector2(a.x, e.y - c), Vector2(a.x, a.y + c)])


## The original's border: eight corners round the picture, and an arm to the right for what stands beside it. The arm is taller than there, because it also has the name.
func border(r: Rect2, colour: Color, meant := false) -> void:
	var h := r.size.y
	var w := r.size.x
	var outer := PackedVector2Array([Vector2(0.25, 0), Vector2(0.98, 0), Vector2(1.06, 0.07), Vector2(-0.14, 0.07), Vector2(0, 0.21), Vector2(0, 0.70), Vector2(-0.14, 0.84), Vector2(1.22, 0.84), Vector2(1.06, 1), Vector2(0.25, 1), Vector2(0, 0.75), Vector2(0, 0.25)])
	var inner := PackedVector2Array([Vector2(0.30, 0.055), Vector2(0.92, 0.055), Vector2(1.00, 0.13), Vector2(-0.16, 0.13), Vector2(-0.07, 0.22), Vector2(-0.07, 0.66), Vector2(-0.16, 0.75), Vector2(1.16, 0.75), Vector2(0.97, 0.945), Vector2(0.30, 0.945), Vector2(0.06, 0.72), Vector2(0.06, 0.28)])
	for list in [outer, inner]:
		for i in list.size():
			var at: Vector2 = list[i] * h
			if i in [3, 4, 5, 6]:                             # these are measured from the right end
				at.x += w
			list[i] = r.position + at
	draw_colored_polygon(outer, Color(0.10, 0.14, 0.18, 0.62))
	draw_colored_polygon(inner, Color(GOOD.darkened(0.45), 0.75) if meant else Color(0.01, 0.03, 0.05, 0.55))
	outer.append(outer[0])
	inner.append(inner[0])
	draw_polyline(outer, Color(colour, colour.a * 0.9), 1.6, true)
	draw_polyline(inner, Color(colour, colour.a * 0.6), 1.2, true)


## Dark behind all of it, and nothing at its left end.
func shade(r: Rect2) -> void:
	var c := Color(0.01, 0.03, 0.05, 0.46)
	var none := Color(c, 0.0)
	var x := r.position.x + 110.0
	draw_polygon(PackedVector2Array([r.position, Vector2(x, r.position.y), Vector2(x, r.end.y), Vector2(r.position.x, r.end.y)]), PackedColorArray([none, c, c, none]))
	draw_rect(Rect2(x, r.position.y, r.end.x - x, r.size.y), c)


func words(f: Font, at: Vector2, what: String, high: int, colour: Color, from_right := false) -> void:
	if from_right:
		at.x -= f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	draw_string_outline(f, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, high, 4, Color(0, 0, 0, 0.6))
	draw_string(f, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, high, colour)


## Whether he carries out the order to fire at something.
func fires(who: Node3D) -> bool:
	return who.drill != Vector3.INF or is_instance_valid(who.ordered) and who.ordered.health > 0 and not who.ordered.get("stunned")


## An order he carries out, as the original shows it: a letter in a small box.
func sign_(at: Vector2, letter: String) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.06, 0.08, 0.8)
	box.border_color = Color(LIGHT, 0.85)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	draw_style_box(box, Rect2(at, Vector2(18, 18)))
	var wide := name_font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(name_font, at + Vector2((19.0 - wide) / 2.0, 14.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.2, 1.0, 1.0))


func torch(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(-8, -2.5), Vector2(8, 5)), Color(LIGHT, 0.9))
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -2.5), at + Vector2(5, -5), at + Vector2(5, 5), at + Vector2(0, 2.5)]), Color(LIGHT, 0.9))
	for k in [-1, 0, 1]:
		draw_line(at + Vector2(7, k * 3), at + Vector2(12, k * 5.5), Color(1, 0.9, 0.6, 0.9), 1.5, true)


## How he stands.
func stance(at: Vector2, low: bool) -> void:
	var c := Color(LIGHT, 0.9)
	draw_set_transform(at, 0.0, Vector2.ONE * 0.72)
	if low:
		draw_circle(Vector2(3, -9), 3.6, c)
		draw_polyline(PackedVector2Array([Vector2(1, -4), Vector2(-3, 4), Vector2(5, 3), Vector2(4, 10)]), c, 4.0, true)
		draw_line(Vector2(-3, 4), Vector2(-7, 10), c, 4.0, true)
	else:
		draw_circle(Vector2(0, -18), 3.8, c)
		draw_line(Vector2(0, -12), Vector2(0, -1), c, 6.0, true)
		draw_line(Vector2(-1.5, -1), Vector2(-3, 10), c, 3.4, true)
		draw_line(Vector2(1.5, -1), Vector2(3, 10), c, 3.4, true)
	draw_set_transform(Vector2.ZERO)

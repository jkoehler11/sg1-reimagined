extends Control
## A round map at the upper left: where people can walk near O'Neill, what is steep or solid as edges, turned so that ahead is up. The shapes are the ways the
## game already knows for its people, drawn once as one mesh; the shader only moves, turns and cuts them. Other floors fade out.
const SPAN := [38.0, 85.0]                                 # metres from the middle to the rim: near and far
const R := 104.0
var main: Node3D
var ground := MeshInstance2D.new()
var look := ShaderMaterial.new()
var span := 38.0
var far := false
const LIGHT := Color(0.86, 0.94, 1.0)
const BLUE := Color(0.45, 0.85, 1.0)
const CODE := """shader_type canvas_item;
render_mode unshaded;
uniform vec3 here;                                        // where he is: x, z, and how high
uniform float turn;
uniform float scale_;
uniform float radius;
uniform float shown = 1.0;
varying vec2 at;
varying float up;
varying float edge;
void vertex() {
	vec2 d = VERTEX - here.xy;
	edge = UV.y;
	d += (COLOR.rg * 2.0 - 1.0) * edge * 1.15 / scale_;      // the edges are equally wide at any span
	at = vec2(d.x * cos(turn) - d.y * sin(turn), d.x * sin(turn) + d.y * cos(turn)) * scale_;
	VERTEX = at;
	up = UV.x - here.z;
}
void fragment() {
	float r = length(at);
	float level = 1.0 - smoothstep(2.2, 5.5, abs(up));
	float a = level * (1.0 - smoothstep(radius - 9.0, radius - 2.0, r)) * shown;
	vec3 c = mix(vec3(0.16, 0.30, 0.38), vec3(0.30, 0.48, 0.56), clamp(up * 0.12 + 0.4, 0.0, 1.0));
	COLOR = edge > 0.0 ? vec4(0.62, 0.86, 0.97, a * 0.8) : vec4(c, a * 0.62);
}"""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = false
	position = Vector2(44 + R, 44 + R)
	look.shader = Shader.new()
	look.shader.code = CODE
	ground.material = look
	ground.show_behind_parent = true
	add_child(ground)


## Once, when the ways of the map are there.
func draw_ways(nav: NavigationMesh) -> void:
	var v := nav.get_vertices()
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var sides := {}
	var none := Color(0.5, 0.5, 0.0)
	for i in nav.get_polygon_count():
		var p := nav.get_polygon(i)
		for k in range(1, p.size() - 1):
			for q in [p[0], p[k], p[k + 1]]:
				points.append(Vector2(v[q].x, v[q].z))
				uv.append(Vector2(v[q].y, 0.0))
				col.append(none)
		for k in p.size():                                     # an edge that two polygons share is none
			var a := v[p[k]].snapped(Vector3.ONE * 0.05)
			var b := v[p[(k + 1) % p.size()]].snapped(Vector3.ONE * 0.05)
			var key := [a, b] if a < b else [b, a]
			sides[key] = sides.get(key, 0) + 1
	var rims := 0
	for key in sides:
		if sides[key] > 1:
			continue
		rims += 1
		var a := Vector2(key[0].x, key[0].z)
		var b := Vector2(key[1].x, key[1].z)
		var n := (b - a).orthogonal().normalized()
		var c := Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, 0.0)
		var d := Color(-n.x * 0.5 + 0.5, -n.y * 0.5 + 0.5, 0.0)
		for q in [[a, c, key[0].y], [b, c, key[1].y], [b, d, key[1].y], [a, c, key[0].y], [b, d, key[1].y], [a, d, key[0].y]]:
			points.append(q[0])
			col.append(q[1])
			uv.append(Vector2(q[2], 1.0))
	if points.is_empty():
		return
	var d := []
	d.resize(Mesh.ARRAY_MAX)
	d[Mesh.ARRAY_VERTEX] = points
	d[Mesh.ARRAY_TEX_UV] = uv
	d[Mesh.ARRAY_COLOR] = col
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d)
	ground.mesh = mesh
	if OS.has_environment("SG1_TEST"):
		print("piece mini-map: %d polygons, %d edges" % [nav.get_polygon_count(), rims])


func _process(delta: float) -> void:
	var p: CharacterBody3D = main.player
	visible = p != null and main.options.values["map"] and not main.screen.film_on
	if not visible:
		return
	if Input.is_action_just_pressed("map"):
		far = not far
	var to: float = SPAN[1 if far or p.car else 0]
	span = lerpf(span, to, 1.0 - exp(-delta * 6.0))
	modulate.a = 1.0
	look.set_shader_parameter("here", Vector3(p.global_position.x, p.global_position.z, p.global_position.y))
	look.set_shader_parameter("turn", p.yaw)
	look.set_shader_parameter("scale_", R / span)
	look.set_shader_parameter("radius", R)
	queue_redraw()


## From the world onto the map.
func spot(at: Vector3) -> Vector2:
	var p: CharacterBody3D = main.player
	return Vector2(at.x - p.global_position.x, at.z - p.global_position.z).rotated(p.yaw) * R / span


func mark(at: Vector3, colour: Color, size_: float, held := false) -> void:
	var s := spot(at)
	var out := s.length() > R - 8.0
	if out and not held:
		return
	if out:
		s = s.normalized() * (R - 1.0)
	var high: float = at.y - main.player.global_position.y
	var faint := 0.55 if absf(high) > 4.0 else 1.0
	draw_circle(s, size_ + 1.8, Color(0, 0, 0, 0.55 * faint))
	draw_circle(s, size_, Color(colour, colour.a * faint))
	if absf(high) > 2.5:                                      # on another floor: which way
		var way := -signf(high)
		draw_colored_polygon(PackedVector2Array([s + Vector2(0, way * (size_ + 7)), s + Vector2(4, way * (size_ + 2.5)), s + Vector2(-4, way * (size_ + 2.5))]), Color(colour, 0.9))


func _draw() -> void:
	var p: CharacterBody3D = main.player
	if p == null:
		return
	var font := ThemeDB.fallback_font
	draw_arc(Vector2.ZERO, R, 0, TAU, 96, Color(0, 0, 0, 0.5), 6.0, true)
	draw_arc(Vector2.ZERO, R, 0, TAU, 96, Color(BLUE, 0.55), 1.6, true)
	for i in 4:                                              # a tick at each quarter
		var d := Vector2.from_angle(i * PI / 2)
		draw_line(d * (R - 7), d * (R + 3), Color(LIGHT, 0.6), 1.6, true)
	var n := Vector2(0, -1).rotated(p.yaw)
	draw_circle(n * R, 10.0, Color(0.02, 0.05, 0.08, 0.95))
	draw_string(font, n * R + Vector2(-5.5, 5.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, BLUE)
	for c in main.cars:
		if c != p.car:
			var s := spot(c.global_position)
			if s.length() < R - 9:
				draw_set_transform(s, p.yaw - c.global_rotation.y)
				draw_rect(Rect2(-4.5, -7.5, 9, 15), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(-3, -6, 6, 12), Color(1.0, 0.82, 0.4))
				draw_set_transform(Vector2.ZERO)
	for who in main.team_here():
		if who.visible and who.health > 0:
			mark(who.global_position, Color(0.45, 0.95, 0.6), 3.6)
	for who in get_tree().get_nodes_in_group("team1"):
		if who.awake and who.visible and who.dead <= 0 and not who.stunned:
			mark(who.global_position, Color(1, 0.28, 0.18), 4.2)
	var o: Dictionary = main.mission.objective() if not main.waves else {}
	if o:
		var s := spot(o["at"])
		var out := s.length() > R - 4.0
		if out:
			s = s.normalized() * R
		var size_ := 8.0
		for k in [[size_ + 2.5, Color(0, 0, 0, 0.6)], [size_, BLUE]]:
			draw_colored_polygon(PackedVector2Array([s + Vector2(0, -k[0]), s + Vector2(k[0], 0), s + Vector2(0, k[0]), s + Vector2(-k[0], 0)]), k[1])
	var open := deg_to_rad(p.camera.fov) * 0.7                 # what he sees, then he himself, who may look aside while he runs
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(-sin(open), -cos(open)) * 42, Vector2(0, -48), Vector2(sin(open), -cos(open)) * 42]), PackedColorArray([Color(LIGHT, 0.32), Color(LIGHT, 0), Color(LIGHT, 0), Color(LIGHT, 0)]))
	draw_set_transform(Vector2.ZERO, p.yaw - (p.car.global_rotation.y if p.car else p.facing))
	var arrow := PackedVector2Array([Vector2(0, -9), Vector2(6.5, 7), Vector2(0, 3.5), Vector2(-6.5, 7)])
	draw_colored_polygon(PackedVector2Array([Vector2(0, -12), Vector2(9, 9.5), Vector2(0, 6), Vector2(-9, 9.5)]), Color(0, 0, 0, 0.6))
	draw_colored_polygon(arrow, Color.WHITE)
	draw_set_transform(Vector2.ZERO)

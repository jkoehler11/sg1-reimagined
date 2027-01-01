extends Node3D
## Transport rings as in the series: five flat, ribbed rings shoot out one after the other and hang above each other; light climbs through them, blazes out of the gaps and hides whoever comes;
## then they go the way they came. Out of a ring platform they rise from the floor, the highest first; elsewhere they fall from the sky or a ship, the lowest first.
## How many there are, how far apart and how long the light lasts are the original's. SG1_RINGS=1 shows them (rings_test.gd).
const COUNT := 5
const APART := 0.6
const LOWEST := 0.27                                       # the middle of the lowest one: it hangs just clear of the floor
const LAG := 0.25
const RISE := 0.5                                         # seconds for one ring out of the floor, and from above
const FALL := 0.95
const LIGHT := 2.4
const OUTER := 2.15
const INNER := 1.64
const HALF := 0.16                                        # half as thick as a ring is
const RIBS := 36
const TOP := LOWEST + APART * (COUNT - 1) + HALF
const METAL := """
shader_type spatial;
uniform float lit = 0.0;         // the light inside, on the inner wall
varying vec3 at;
varying vec4 part;               // r: a recessed panel, g: a bright ridge, b: the inner wall, a: a dark block

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// engraved lines like those of a circuit: each cell has a line along one of its sides, some a second one
float engraved(vec2 p, float soft) {
	vec2 i = floor(p), f = fract(p);
	float h = hash(i);
	float a = h < 0.5 ? f.x : f.y, b = h < 0.5 ? f.y : f.x;
	float line = 1.0 - smoothstep(0.1, 0.1 + soft, abs(a - 0.5));
	line = max(line, step(0.55, hash(i + 7.0)) * (1.0 - smoothstep(0.1, 0.1 + soft, abs(b - 0.5))) * step(0.5, a));
	return line;
}
void vertex() { at = VERTEX; part = COLOR; }
void fragment() {
	float r = length(at.xz), a = atan(at.z, at.x);
	vec2 flat_ = abs(at.y) > 0.1 ? vec2(a * 1.9, r) : vec2(a * 1.9, at.y);
	vec2 cells = flat_ * vec2(38.0, 34.0);
	float far = clamp(length(fwidth(cells)), 0.0, 1.0);
	float cut = engraved(cells, 0.12 + far) * part.r * (1.0 - far * 0.8);
	float worn = noise(flat_ * 9.0) * 0.6 + noise(flat_ * 41.0) * 0.4;
	vec3 c = mix(vec3(0.17, 0.162, 0.15), vec3(0.27, 0.25, 0.215), worn);
	c = mix(c, vec3(0.56, 0.54, 0.49), part.g * (0.75 + 0.25 * worn));
	c = mix(c, vec3(0.085, 0.082, 0.078) + 0.05 * worn, part.a);
	c = mix(c, vec3(0.03), cut * 0.75);
	c *= 1.0 - 0.45 * smoothstep(0.012 + far * 0.01, 0.004, abs(abs(at.y) - 0.066)) * step(2.1, r);      // two seams round the rim
	ALBEDO = c;
	METALLIC = 0.35;                                       // there is no sky to mirror, a full metal would be black
	ROUGHNESS = mix(0.36, 0.6, worn) + cut * 0.2;
	SPECULAR = 0.6;
	// between the ribs the inner wall shines when the light is on
	float bars = smoothstep(0.72, 0.85, abs(fract(a * 36.0 / TAU) - 0.5) * 2.0);
	EMISSION = vec3(0.72, 0.82, 1.0) * lit * part.b * (0.35 + 0.65 * (1.0 - bars));
}
"""
## The column of light. `low` and `high` say how much of it there is, `far` how high it reaches beyond the rings.
const COLUMN := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float low = 0.0;
uniform float high = 0.0;
uniform float power = 0.0;
uniform float top = 2.8;
uniform float beam = 0.0;
uniform float clock = 0.0;
varying vec3 at;
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p, float around) {      // closes round the column
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, around), x1 = mod(i.x + 1.0, around);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), f.x), mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}
void vertex() { at = VERTEX + vec3(0.0, 30.0, 0.0); }      // from the floor up
void fragment() {
	float y = at.y, a = atan(at.z, at.x) / TAU + 0.5;
	float threads = noise(vec2(a * 90.0, y * 0.9 - clock * 7.0), 90.0) * 0.6 + noise(vec2(a * 210.0, y * 2.2 - clock * 12.0), 210.0) * 0.4;
	float drops = pow(noise(vec2(a * 160.0, y * 3.0 + clock * 16.0), 160.0), 7.0);
	float soft = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);           // round, so thin at its sides
	float inside = smoothstep(low - 0.5, low + 0.1, y) * (1.0 - smoothstep(high - 0.1, high + 0.5, y)) * (1.0 - smoothstep(top - 0.1, top + 0.5, y));
	float above = beam * smoothstep(top - 0.6, top + 0.2, y) * (0.25 + 1.1 * threads * threads + 3.0 * drops) * exp(-max(y - top, 0.0) * 0.045);
	vec3 cold = vec3(0.55, 0.72, 1.0), white = vec3(1.0, 0.97, 0.94);
	vec3 c = mix(cold, white, clamp(power * 0.6, 0.0, 1.0)) * inside * power * (0.35 + 0.9 * threads + 2.0 * drops) * 2.6;
	c += mix(cold, white, 0.4) * above * 0.8;
	ALBEDO = c * soft;
	ALPHA = 1.0;
}
"""
## What blazes out between the rings: a picture that always faces the camera and lies in front of the nearest rim, so that it also spills over the metal.
const GLARE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float gaps[6];           // from the floor to above the highest ring
uniform float lowest = 0.27;
uniform float apart = 0.6;
uniform float reach = 2.15;
uniform float clock = 0.0;
varying vec2 at;
varying float level;             // seen from high above there is nothing between the rings to look through
float hash(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float wave(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(hash(i), hash(i + 1.0), f); }
void vertex() {
	at = VERTEX.xy;
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - middle;
	to.y = 0.0;
	level = 1.0 - smoothstep(0.3, 0.62, abs(CAMERA_POSITION_WORLD.y - middle.y - 1.5) / max(distance(CAMERA_POSITION_WORLD, middle), 0.1));
	float away = length(to);
	to = away > 0.01 ? to / away : vec3(0.0, 0.0, 1.0);
	vec3 side = vec3(to.z, 0.0, -to.x);
	vec3 world = middle + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0) + to * min(reach + 0.08, max(away - 0.4, 0.0));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}
void fragment() {
	vec3 c = vec3(0.0);
	float x = at.x / reach;
	for (int i = 0; i < 6; i++) {
		float y = at.y - (lowest + apart * (float(i) - 0.5));
		float g = gaps[i];
		if (g <= 0.001) continue;
		float wide = exp(-pow(abs(x) * 1.18, 4.0));
		float blade = exp(-y * y / (0.003 + 0.007 * g)) * wide;
		float halo = exp(-y * y / (0.03 + 0.05 * g)) * exp(-x * x * 1.3);
		float angle = atan(y, at.x * 0.5);
		float rays = pow(wave(angle * 13.0 + float(i) * 9.0 + clock * 0.6), 2.0) * exp(-length(vec2(at.x * 0.55, y)) * 1.7);
		float far = exp(-abs(y) * 22.0) * exp(-abs(x) * 0.95) * 0.35;                       // a thin line far out to both sides
		c += g * (vec3(1.0, 0.96, 0.90) * blade * 0.9 + vec3(1.0, 0.52, 0.32) * halo * 0.10 + vec3(0.72, 0.80, 1.0) * (rays * 0.22 + far * 0.35));
	}
	float edge = smoothstep(0.02, 0.4, at.y) * (1.0 - smoothstep(3.4, 4.2, at.y)) * (1.0 - smoothstep(3.2, 4.4, abs(at.x)));
	ALBEDO = c * edge * level;
	ALPHA = 1.0;
}
"""
## A ring that moves too fast to be seen leaves this along its way.
const SMEAR := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float much = 0.0;
uniform float shine = 0.0;
varying vec3 at;
float hash(float x) { return fract(sin(x * 91.7) * 43758.5453); }
void vertex() { at = VERTEX; }
void fragment() {
	float a = atan(at.z, at.x) / TAU + 0.5;
	float line = mix(hash(floor(a * 36.0)), hash(floor(a * 252.0)), 0.6);
	ALBEDO = mix(vec3(0.05, 0.048, 0.045), vec3(0.16, 0.155, 0.15), line) + vec3(0.6, 0.72, 1.0) * shine * line * 0.5;
	ALPHA = much * (0.35 + 0.4 * line) * smoothstep(0.5, 0.2, abs(at.y));
}
"""
## The opening they come out of.
const SLOT := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float open = 0.0;
uniform float shine = 0.0;
uniform float inner = 1.6;
uniform float outer = 2.2;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float r = length(at.xz), middle = (inner + outer) * 0.5, half_ = (outer - inner) * 0.5 * open;
	float in_ = 1.0 - smoothstep(half_ - 0.02, half_ + 0.005, abs(r - middle));
	ALBEDO = vec3(0.006) + vec3(0.5, 0.68, 1.0) * shine * smoothstep(middle + half_ * 0.4, middle - half_, r);
	ALPHA = in_ * step(0.01, open);
}
"""
static var shape: ArrayMesh
static var shaders := {}
var main: Node3D
var height := 50.0                                         # how far above they come from
var rises := false                                         # out of the floor instead
var rings: Array[MeshInstance3D] = []
var smears: Array[MeshInstance3D] = []
var skins: Array[ShaderMaterial] = []
var glow := OmniLight3D.new()
var column: ShaderMaterial
var glare: ShaderMaterial
var slot: ShaderMaterial
var clock := 0.0
var was := PackedFloat32Array()
var on := -1.0                                             # seconds since the light began; below nothing it is out


static func made(code: String) -> ShaderMaterial:
	if not shaders.has(code):                                 # kept, so that nothing has to be compiled when the next ones come
		shaders[code] = Shader.new()
		shaders[code].code = code
	var m := ShaderMaterial.new()
	m.shader = shaders[code]
	return m


## Called while a map with rings is read: the first ones would otherwise cost a few frames.
static func prepare() -> void:
	ring()
	for code in [METAL, COLUMN, GLARE, SMEAR, SLOT]:
		made(code)


## A box with its corners given as [angle offset in metres, radius, height]; `skip` leaves out the side nobody sees.
static func block(s: SurfaceTool, turn: float, wide: float, r: Vector2, y: Vector2, colour: Color) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	var side := Vector3(-out.z, 0, out.x) * wide * 0.5
	var c := []
	for i in 8:
		c.append(out * (r.y if i & 1 else r.x) + side * (1.0 if i & 2 else -1.0) + Vector3.UP * (y.y if i & 4 else y.x))
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		var middle: Vector3 = (c[f[0]] + c[f[2]]) * 0.5
		var n: Vector3 = (c[f[1]] - c[f[0]]).cross(c[f[2]] - c[f[0]]).normalized()
		var heart: Vector3 = out * (r.x + r.y) * 0.5 + Vector3.UP * (y.x + y.y) * 0.5
		var order := [0, 1, 2, 0, 2, 3]
		if n.dot(middle - heart) > 0:                          # Godot's front faces go clockwise
			order = [0, 2, 1, 0, 3, 2]
		else:
			n = -n
		for k in order:
			s.set_color(colour)
			s.set_normal(n)
			s.add_vertex(c[f[k]])


## One ring: a flat band with sunken, engraved panels, across it ribs with three bright ridges, and heavy blocks where they grip the rim.
static func ring() -> ArrayMesh:
	if shape:
		return shape
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plain := Color(0, 0, 0, 0)
	var panel := Color(1, 0, 0, 0)
	var line := [                                             # radius, height, and what the strip to the next one is
		[INNER, -HALF * 0.75, Color(0, 0, 1, 0)], [INNER, HALF * 0.75, plain], [INNER + 0.04, HALF, plain], [INNER + 0.09, HALF, plain], [INNER + 0.1, HALF - 0.03, panel],
		[OUTER - 0.13, HALF - 0.03, plain], [OUTER - 0.12, HALF, plain], [OUTER - 0.05, HALF, plain], [OUTER, HALF * 0.65, plain], [OUTER, HALF * 0.45, plain], [OUTER - 0.02, HALF * 0.4, panel],
		[OUTER - 0.02, -HALF * 0.4, plain], [OUTER, -HALF * 0.45, plain], [OUTER, -HALF * 0.65, plain], [OUTER - 0.05, -HALF, plain], [OUTER - 0.12, -HALF, plain], [OUTER - 0.13, -HALF + 0.03, panel],
		[INNER + 0.1, -HALF + 0.03, plain], [INNER + 0.09, -HALF, plain], [INNER + 0.04, -HALF, plain]]
	const STEPS := 144
	for i in line.size():
		var a: Array = line[i]
		var b: Array = line[(i + 1) % line.size()]
		var n := Vector2(b[1] - a[1], -(b[0] - a[0])).normalized()      # outward, as the line runs from the inner wall over the top to the rim
		n = -n
		for k in STEPS:
			var u := Vector2.from_angle(k * TAU / STEPS)
			var v := Vector2.from_angle((k + 1) * TAU / STEPS)
			for c in [[a, u], [b, u], [b, v], [a, u], [b, v], [a, v]]:
				s.set_color(a[2])
				s.set_normal(Vector3(c[1].x * n.x, n.y, c[1].y * n.x))
				s.add_vertex(Vector3(c[1].x * c[0][0], c[0][1], c[1].y * c[0][0]))
	var dark := Color(0, 0, 0, 1)
	var bright := Color(0, 1, 0, 0)
	for i in RIBS:
		var turn := (i + 0.5) * TAU / RIBS
		block(s, turn, 0.15, Vector2(INNER - 0.025, OUTER - 0.04), Vector2(-HALF - 0.018, HALF + 0.018), Color(0, 0, 0, 0.35))
		block(s, turn, 0.13, Vector2(OUTER - 0.10, OUTER + 0.028), Vector2(HALF * 0.5, HALF + 0.03), dark)      # grips on the edges of the rim, with a seam between them
		block(s, turn, 0.13, Vector2(OUTER - 0.10, OUTER + 0.028), Vector2(-HALF - 0.03, -HALF * 0.5), dark)
		block(s, turn, 0.11, Vector2(INNER - 0.05, INNER + 0.07), Vector2(-HALF - 0.03, HALF * 0.6), dark)
		for k in [-1, 0, 1]:
			for up in [1.0, -1.0]:
				var y: float = up * (HALF + 0.018)
				block(s, turn + k * 0.045 / 1.9, 0.022, Vector2(INNER + 0.0, OUTER - 0.1), Vector2(minf(y, y + up * 0.016), maxf(y, y + up * 0.016)), bright)
	shape = s.commit()
	return shape


func _ready() -> void:
	for i in COUNT:
		var skin := made(METAL)
		skins.append(skin)
		var m := MeshInstance3D.new()
		m.mesh = ring()
		m.material_override = skin
		m.rotation.y = i * 0.7
		add_child(m)
		m.hide()
		rings.append(m)
		var tube := CylinderMesh.new()
		tube.top_radius = OUTER + 0.01
		tube.bottom_radius = OUTER + 0.01
		tube.height = 1.0
		tube.cap_top = false
		tube.cap_bottom = false
		var t := MeshInstance3D.new()
		t.mesh = tube
		t.material_override = made(SMEAR)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(t)
		t.hide()
		smears.append(t)
		was.append(0.0)
	add_child(glow)
	glow.position.y = 1.5
	glow.light_color = Color(0.86, 0.92, 1.0)
	glow.omni_range = 16.0
	glow.omni_attenuation = 1.3
	glow.light_energy = 0.0
	glow.light_volumetric_fog_energy = 2.0
	glow.shadow_enabled = main.level_now.get("lamps", 0) > 0      # the rings throw blades of light over the ground
	glow.shadow_bias = 0.04
	glow.hide()
	column = made(COLUMN)
	var pipe := CylinderMesh.new()
	pipe.top_radius = INNER - 0.1
	pipe.bottom_radius = INNER - 0.1
	pipe.height = 60.0
	pipe.rings = 1
	pipe.radial_segments = 48
	pipe.cap_top = false
	pipe.cap_bottom = false
	light_shape(pipe, column, 30.0)
	column.set_shader_parameter("top", TOP)
	glare = made(GLARE)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(9.0, 4.4)
	sheet.center_offset = Vector3(0, 2.1, 0)
	light_shape(sheet, glare, 0.0)
	glare.set_shader_parameter("lowest", LOWEST)
	glare.set_shader_parameter("apart", APART)
	glare.set_shader_parameter("reach", OUTER)
	if rises:
		slot = made(SLOT)
		slot.set_shader_parameter("inner", INNER - 0.09)
		slot.set_shader_parameter("outer", OUTER + 0.09)
		var disc := PlaneMesh.new()
		disc.size = Vector2.ONE * (OUTER + 0.2) * 2.0
		light_shape(disc, slot, 0.012).show()
	shine(0.0)


func light_shape(mesh: Mesh, skin: ShaderMaterial, up: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = skin
	m.position.y = up
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 6.0
	add_child(m)
	m.visible = false
	m.add_to_group("ring light")
	return m


func _process(delta: float) -> void:
	clock += delta
	column.set_shader_parameter("clock", clock)
	glare.set_shader_parameter("clock", clock)
	for i in COUNT:                                           # the blur of a fast ring, over the way it made in a thirtieth of a second
		var y := rings[i].position.y
		var way := (y - was[i]) / maxf(delta, 0.0001) / 30.0
		was[i] = y
		var t := smears[i]
		t.visible = rings[i].visible and absf(way) > 0.05
		if t.visible:
			var long := minf(absf(way), 3.0) + HALF * 2.0
			t.scale.y = long
			t.position.y = y - signf(way) * (long * 0.5 - HALF)
			t.material_override.set_shader_parameter("much", clampf(absf(way) * 2.0, 0.0, 1.0))
	if on >= 0.0:
		on += delta
		shine(on)


## The light at a moment: it climbs from the floor through the gaps, stands white between all of them, and goes out from below.
func shine(t: float) -> void:
	var gaps := PackedFloat32Array()
	for i in COUNT + 1:
		var come := smoothstep(0.1 + i * 0.11, 0.75 + i * 0.1, t)
		var go_ := 1.0 - smoothstep(1.4 + i * 0.08, 1.95 + i * 0.08, t)
		gaps.append((come * come * 0.75 + 0.7 * smoothstep(0.85, 1.1, t)) * go_ * (1.0 + 0.08 * sin(t * 47.0 + i * 2.0)))
	var full := smoothstep(0.3, 1.05, t) * (1.0 - smoothstep(1.35, 2.1, t))
	var some := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(1.6, LIGHT, t))
	glare.set_shader_parameter("gaps", gaps)
	column.set_shader_parameter("high", lerpf(-0.4, TOP + 0.6, smoothstep(0.0, 0.95, t)))
	column.set_shader_parameter("low", lerpf(-0.6, TOP + 0.6, smoothstep(1.5, 2.3, t)))
	column.set_shader_parameter("power", some * 0.25 + full * 2.2)
	column.set_shader_parameter("beam", smoothstep(0.65, 1.05, t) * (1.0 - smoothstep(1.5, 2.25, t)))
	glow.light_energy = some * 1.2 + full * 9.0
	glow.light_color = Color(0.72, 0.84, 1.0).lerp(Color(1.0, 0.94, 0.88), full)
	for s in skins:
		s.set_shader_parameter("lit", 0.35 + some * 1.2 + full * 3.0)


## Runs the whole thing; `bring` is called while the light is at its brightest.
func go(bring: Callable) -> void:
	var hum: AudioStreamPlayer3D = main.say("rings_down", global_position, 0.0, 1.0, 0.0, 30.0)
	if rises:
		create_tween().tween_method(func(v): slot.set_shader_parameter("open", v), 0.0, 1.0, 0.22)
		await get_tree().create_timer(0.16, false).timeout
	main.fx.cloud(global_position + Vector3.UP * 0.1, Vector3.UP * 0.4, Color(0.5, 0.45, 0.38, 0.12), 1.1, 14, 3.2, 1.6, 85.0)
	await slide(true)
	if is_instance_valid(hum):                                # the recording is longer than they take
		var t := hum.create_tween()
		t.tween_property(hum, "volume_db", hum.volume_db - 40.0, 0.9)
		t.tween_callback(hum.queue_free)
	main.say("rings_teleport", global_position + Vector3.UP, 0.0, 1.0, 0.0, 30.0)
	lights(true)
	on = 0.0
	await get_tree().create_timer(LIGHT / 2, false).timeout
	bring.call()
	await get_tree().create_timer(LIGHT / 2 - 0.15, false).timeout
	main.say("rings_up", global_position, 0.0, 1.0, 0.0, 30.0)
	await slide(false)
	lights(false)
	if rises:
		var t := create_tween()
		t.tween_method(func(v): slot.set_shader_parameter("open", v), 1.0, 0.0, 0.25)
		await t.finished
	queue_free()


func lights(yes: bool) -> void:
	glow.visible = yes
	for c in get_children():
		if c.is_in_group("ring light") and c.material_override != slot:
			c.visible = yes


func slide(come: bool) -> void:
	var t := create_tween().set_parallel()
	var time := RISE if rises else FALL
	for k in COUNT:
		var i := k if come == rises else COUNT - 1 - k        # rings[0] is the highest: first out of the floor, last from above
		var place := LOWEST + APART * (COUNT - 1 - i)
		var away := -HALF - 0.25 if rises else place + height
		var from := away if come else place
		if come:
			rings[i].position.y = from
			was[i] = from
			t.tween_callback(rings[i].show).set_delay(LAG * k)
		var way := t.tween_property(rings[i], "position:y", place if come else away, time).set_delay(LAG * k)
		if come:
			way.set_trans(Tween.TRANS_QUART if not rises else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			way.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			t.tween_callback(rings[i].hide).set_delay(LAG * k + time)
	await t.finished

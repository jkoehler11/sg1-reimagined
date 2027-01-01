extends Node3D
## What Daniel sees when the tablet glows (talks.gd, VISIONS): "One race slaughtering another." He does not know either of them, they are far ahead of us, and one of them
## enjoys it. The first are the Haaken, whom the team meets much later; of the others nothing is on the disc, so they are two of its figures in a skin of light (without robes: those tear when somebody falls).
## The city, the light and the order of the pictures are our own: a terrace high over burning streets, towers turned on a lathe with windows that go out and tops torn off,
## their sun low and red in the smoke. It is built while the screen is dark, high above the map, and stands still until show_it().

const HIGH := Vector3(0, 900, 0)
const SUN := Vector3(-0.32, 0.2, -0.93)                    # where their sun stands: behind those who come
const DEEP := 38.0                                        # so far below the terrace are the streets
const TOWER := """shader_type spatial;
render_mode cull_disabled;
uniform float lit = 1.0;
varying vec2 where;                                        // bays round it, floors up it
varying float high;
varying float broken;
varying float seed;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() {
	broken = step(0.6, INSTANCE_CUSTOM.x);
	seed = INSTANCE_CUSTOM.w;
	high = VERTEX.y + 0.5;
	where = vec2(UV.x * max(floor(INSTANCE_CUSTOM.z * 26.0 * 2.0), 8.0), high * INSTANCE_CUSTOM.y * 100.0 / 3.2);
}
void fragment() {
	// a broken one ends in a torn edge, and one looks into it
	float torn = 0.56 + 0.3 * n(vec2(UV.x * 7.0 + seed * 31.0, seed * 7.0)) - 0.07 * n(vec2(UV.x * 46.0, seed * 3.0));
	if (broken > 0.5 && high > torn) discard;
	float near_end = broken * smoothstep(torn - 0.2, torn, high);
	vec2 cell = floor(where);
	vec2 in_ = fract(where);
	float fine = clamp(1.0 - max(fwidth(where.x), fwidth(where.y)) * 1.6, 0.0, 1.0);      // far away the windows run into each other
	float deck = float(mod(cell.y, 11.0) < 0.5);                // a floor of plant between the others
	float pane = smoothstep(0.07, 0.13, in_.x) * smoothstep(0.93, 0.87, in_.x) * smoothstep(0.2, 0.27, in_.y) * smoothstep(0.9, 0.83, in_.y) * (1.0 - deck);
	float r = h(cell + seed * 13.0);
	float few = mix(0.66, 0.9, broken);                         // the city is dying: half of it is dark already
	float on = step(few, r) * (1.0 - near_end);
	float flick = r > 0.94 ? 0.55 + 0.45 * sin(TIME * (5.0 + 21.0 * h(cell.yx))) : 1.0;
	vec3 lamp = mix(vec3(1.0, 0.74, 0.46), vec3(0.42, 0.78, 1.0), step(0.45, h(cell * 1.7 + seed)));
	float plate = h(vec2(floor(where.x / 4.0), floor(where.y / 11.0)) + seed);
	vec3 skin = mix(vec3(0.05, 0.055, 0.068), vec3(0.11, 0.1, 0.095), deck) * (0.75 + 0.5 * plate);
	float rib = smoothstep(0.06, 0.0, in_.x) + smoothstep(0.94, 1.0, in_.x);
	skin *= 1.0 - 0.45 * rib * fine;
	ALBEDO = mix(skin, vec3(0.012, 0.016, 0.024), pane * fine);
	ALBEDO = mix(ALBEDO, vec3(0.006), near_end);                // charred
	METALLIC = mix(0.3, 0.8, pane * fine);
	SPECULAR = 0.3;
	ROUGHNESS = mix(0.55, 0.24, pane * fine) + 0.4 * near_end;
	vec3 shine = lamp * mix((1.0 - few) * 0.9, pane * on * flick, fine) * 0.7;
	shine += vec3(0.25, 0.62, 1.0) * deck * smoothstep(0.38, 0.5, in_.y) * smoothstep(0.62, 0.5, in_.y) * (1.0 - broken) * 0.9;
	shine += vec3(1.0, 0.1, 0.05) * smoothstep(0.988, 0.994, high) * (1.0 - broken) * step(0.0, sin(TIME * 2.0 + seed * 40.0)) * 3.0;      // a lamp for ships that no longer come
	vec3 fire = vec3(1.0, 0.3, 0.06) * (0.5 + 0.7 * n(vec2(UV.x * 34.0 + seed * 5.0, TIME * 0.9 + high * 30.0)));
	shine += fire * pow(near_end, 3.0) * 3.2;
	shine += vec3(0.6, 0.17, 0.04) * smoothstep(0.3, 0.0, high) * 0.16;      // the streets below burn
	if (!FRONT_FACING) {
		ALBEDO = vec3(0.004);
		shine = fire * smoothstep(torn - 0.3, torn, high) * 0.9;
	}
	EMISSION = shine * lit;
}"""
const FLOOR := """shader_type spatial;
varying vec3 at;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz;
	vec2 road = abs(fract(p / 46.0) - 0.5);
	float street = smoothstep(0.035, 0.015, min(road.x, road.y));
	float lamps = street * step(0.5, h(floor(p / 5.0))) * smoothstep(0.3, 0.5, n(p / 70.0 + 9.0));
	float burns = smoothstep(0.56, 0.8, n(p / 85.0 + TIME * 0.01)) * (0.6 + 0.4 * n(p / 9.0 + TIME * 0.6));
	ALBEDO = vec3(0.02, 0.02, 0.024);
	ROUGHNESS = 0.9;
	EMISSION = vec3(0.4, 0.75, 1.0) * lamps * 0.9 + vec3(1.0, 0.28, 0.05) * burns * 1.6;
}"""
const PLAZA := """shader_type spatial;
uniform sampler2D colour : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz;
	vec3 c = texture(colour, p * 0.3).rgb * vec3(0.5, 0.5, 0.56);
	vec2 q = p / 2.4;
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 slab = abs(fract(q) - 0.5);
	float seam = smoothstep(0.47, 0.495, max(slab.x, slab.y));
	c *= (0.8 + 0.35 * h(floor(q))) * (1.0 - 0.65 * seam);
	float burnt = smoothstep(0.5, 0.78, n(p * 0.33 + 3.0) * 0.7 + n(p * 1.7) * 0.3);
	c = mix(c, vec3(0.012, 0.011, 0.01), burnt * 0.85);
	float wet = smoothstep(0.6, 0.68, n(p * 0.21 + 11.0)) * (1.0 - burnt) * (1.0 - seam);
	c *= 1.0 - 0.55 * wet;
	// lines of light are let into the stone: two along the way, one across at each pair of pillars. Most have gone out.
	float line = smoothstep(0.03, 0.012, abs(abs(p.x) - 2.7)) + smoothstep(0.03, 0.012, abs(fract((p.y + 22.0) / 8.0 + 0.5) - 0.5) * 8.0) * step(abs(p.x), 6.9);
	float alive = step(0.5, n(vec2(floor(p.y / 2.4) * 3.1 + floor(p.x / 2.4) * 1.7, floor(TIME * 7.0) * 0.37))) * (1.0 - burnt);
	ALBEDO = c;
	NORMAL_MAP = texture(bumps, p * 0.3).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.1, wet);
	ROUGHNESS = mix(mix(0.78, 0.95, burnt), 0.06, wet);
	EMISSION = vec3(0.25, 0.65, 1.0) * clamp(line, 0.0, 1.0) * (0.03 + 0.4 * alive);
}"""
const HULL := """shader_type spatial;
render_mode cull_disabled;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float seams = smoothstep(0.08, 0.0, abs(fract(at.z * 0.11) - 0.5)) + smoothstep(0.03, 0.0, abs(fract(at.x * 0.3 + at.z * 0.05) - 0.5));
	ALBEDO = vec3(0.022, 0.024, 0.028) * (1.0 - 0.5 * clamp(seams, 0.0, 1.0));
	METALLIC = 0.7;
	ROUGHNESS = 0.42;
	float under = smoothstep(-0.2, -0.9, at.y);
	float vein = smoothstep(0.02, 0.0, abs(fract(at.z * 0.055) - 0.5)) + smoothstep(0.5, 0.0, abs(at.x)) * 0.5;
	EMISSION = vec3(0.2, 1.3, 0.42) * under * vein * (0.7 + 0.3 * sin(TIME * 3.0 + at.z * 0.2)) + vec3(0.3, 2.2, 0.7) * smoothstep(43.9, 44.0, at.z) * smoothstep(1.5, 1.1, length(vec2(mod(abs(at.x), 3.4) - 1.7, at.y - 0.6))) * step(abs(at.x), 6.8) * 3.0;      // its engines
}"""
const SKY := """shader_type sky;
uniform vec3 sun = vec3(0.0, 0.2, -1.0);
float h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y), mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
float f(vec3 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 6; i++) { s += a * n(p); p = p * 2.1 + 5.3; a *= 0.5; } return s; }
void sky() {
	vec3 d = EYEDIR;
	vec2 over = d.xz / max(d.y + 0.16, 0.05);
	float smoke = f(vec3(over * 1.3 + TIME * 0.02, TIME * 0.015));
	float thin = f(vec3(over * 3.1 - TIME * 0.03, 4.0 + TIME * 0.02));
	float low = pow(1.0 - clamp(d.y, 0.0, 1.0), 5.0);
	vec3 c = mix(vec3(0.025, 0.024, 0.032), vec3(0.12, 0.08, 0.068), smoothstep(0.35, 0.75, smoke));
	c = mix(c, vec3(0.2, 0.13, 0.1), smoothstep(0.5, 0.8, thin) * 0.35);
	c += vec3(1.0, 0.30, 0.07) * low * (0.35 + 0.9 * smoothstep(0.3, 0.7, smoke)) * 0.8;
	// their sun, low and red through the smoke
	float s = dot(normalize(d), normalize(sun));
	float veil = 1.0 - 0.75 * smoothstep(0.4, 0.7, smoke);
	c += vec3(1.0, 0.28, 0.08) * (smoothstep(0.9982, 0.9990, s) * 3.0 * veil + pow(max(s, 0.0), 60.0) * 0.6 * veil + pow(max(s, 0.0), 7.0) * 0.22);
	// columns of smoke stand over the city
	float column = smoothstep(0.52, 0.72, f(vec3(atan(d.x, d.z) * 2.6, d.y * 4.0 - TIME * 0.025, 3.0))) * smoothstep(0.42, 0.02, d.y) * step(0.0, d.y);
	c = mix(c, vec3(0.022, 0.018, 0.018) + vec3(0.35, 0.09, 0.02) * smoothstep(0.12, 0.0, d.y), column * 0.8);
	COLOR = c;
}"""
## They are drawn in their own colours and over that in this one: pale, with light along the edges and in fine lines.
const LIGHTFOLK := """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
varying vec3 at;
float h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y), mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float edge = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.8);
	float flows = n(vec3(at.x * 3.0, at.y * 2.2 - TIME * 1.1, at.z * 3.0)) * 0.7 + n(vec3(at.x * 8.0, at.y * 5.0 - TIME * 2.0, at.z * 8.0)) * 0.3;      // light that rises through them like warm air
	float core = smoothstep(0.0, 1.0, flows);
	ALBEDO = vec3(0.1, 0.2, 0.34) * (0.5 + 1.1 * core) + vec3(0.32, 0.75, 1.4) * edge * (0.9 + 0.7 * core);
	ALPHA = clamp(0.72 + edge * 0.4, 0.0, 1.0);                 // what they wear is theirs alone to see
}"""
const HALO := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 2.0);
	float d = length(p * vec2(1.0, 0.62));
	ALBEDO = vec3(0.16, 0.42, 0.85) * pow(max(1.0 - d * 2.0, 0.0), 2.4) * 0.22;
}"""
const WALL := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform float much = 1.0;
uniform vec3 struck = vec3(99.0);
varying vec3 at;
float hex(vec2 p) { p *= vec2(1.0, 1.1547); p.y += 0.5 * mod(floor(p.x), 2.0) ; p = abs(fract(p) - 0.5); return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0); }
void vertex() { at = vec3((UV.x - 0.5) * 7.4, (0.5 - UV.y) * 3.1, 0.0); }      // along the wall and up it, as if it were flat
void fragment() {
	float e = smoothstep(0.1, 0.0, hex(at.xy * 4.6));
	float far = distance(at, struck);
	float near = exp(-pow(far * 1.5, 2.0));
	float ring = smoothstep(0.12, 0.0, abs(far - fract(TIME * 2.8) * 2.2)) * exp(-far * 1.1);      // what strikes it runs outwards
	float side = smoothstep(1.0, 0.72, abs(UV.x - 0.5) * 2.0);      // it has no hard end
	float top = smoothstep(0.0, 0.3, UV.y);
	float foot = smoothstep(0.93, 1.0, UV.y);
	float glance = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.0);
	float sweep = smoothstep(0.06, 0.0, abs(fract(UV.y * 1.0 - TIME * 0.35) - 0.5)) * 0.25;
	ALBEDO = vec3(0.2, 0.52, 1.0) * (0.04 + e * (0.1 + sweep) + glance * 0.25 + foot * 0.9 + (near + ring) * (0.7 + e * 2.4)) * much * side * top * (0.85 + 0.15 * sin(TIME * 31.0));
}"""
var main: Node3D
var talks: Node                                            # whose camera it is
var env := Environment.new()
var foes := []
var folk := []
var brute: Node3D                                          # the one who takes his time
var wall := MeshInstance3D.new()
var wall_look := ShaderMaterial.new()
var wall_body := StaticBody3D.new()
var over := false
var seen := 0
var rng := RandomNumberGenerator.new()
var halos := []                                            # [who, the shine round them]
var smokes := []                                           # where broken towers burn


func made(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


func scan(name_: String, scale_: float, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	var free: String = main.content.path_join("free/")
	m.albedo_texture = load_picture(free + name_ + "_a.res")
	m.normal_enabled = true
	m.normal_texture = load_picture(free + name_ + "_n.res")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_
	m.roughness = 0.8
	return m


func load_picture(path: String) -> Texture2D:
	var it: Resource = load(path) if FileAccess.file_exists(path) else null
	return ImageTexture.create_from_image(it) if it is Image else it as Texture2D


func build() -> void:
	global_position = HIGH
	rng.seed = 11
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = SKY
	sky.set_shader_parameter("sun", SUN)
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.36, 0.42)
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY      # glass and wet stone show the burning sky
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.0
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.22, 0.085, 0.045)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.15
	env.fog_height = -6.0                                     # below the terrace the smoke lies thick, and the towers stand in it
	env.fog_height_density = 0.03
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.4, 0.3, 0.25)
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_emission = Color(0.03, 0.012, 0.006)
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.1
	env.adjustment_enabled = true                             # a vision, not a place: hard, and half without colour
	env.adjustment_saturation = 0.72
	env.adjustment_contrast = 1.14
	ground()
	city()
	ship()
	street()
	people()
	air()
	hide()
	process_mode = PROCESS_MODE_DISABLED


func box(at: Vector3, size: Vector3, look: Material, turn := Vector3.ZERO, solid := true) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = look
	m.mesh = b
	m.rotation = turn
	m.position = at
	add_child(m)
	if solid:
		var s := StaticBody3D.new()
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = size
		s.add_child(c)
		m.add_child(s)


func ground() -> void:
	var stone := made(PLAZA)
	var free: String = main.content.path_join("free/")
	stone.set_shader_parameter("colour", load_picture(free + "concrete_wall_006_a.res"))
	stone.set_shader_parameter("bumps", load_picture(free + "concrete_wall_006_n.res"))
	box(Vector3(0, -DEEP / 2, 0), Vector3(90, DEEP, 90), stone)      # a terrace high over the streets
	var far := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(2400, 2400)
	p.material = made(FLOOR)
	far.mesh = p
	far.position.y = -DEEP
	add_child(far)


## Turned on a lathe: [radius, height] from the foot (0) to the top (1), `sides` round it. Few sides stay edged.
func lathe(profile: Array, sides: int) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a: Array = profile[i]
		var b: Array = profile[i + 1]
		var lean := Vector2(b[1] - a[1], a[0] - b[0]).normalized()      # outwards, and up where it narrows
		for k in sides:
			var corner := []
			for e in [[a, k], [b, k], [b, k + 1], [a, k + 1]]:
				var w: float = TAU * e[1] / sides
				var mid: float = TAU * (k + 0.5) / sides
				var n := Vector3(sin(w if sides > 8 else mid) * lean.x, lean.y, cos(w if sides > 8 else mid) * lean.x)
				corner.append([Vector3(sin(w) * e[0][0] * 0.5, e[0][1] - 0.5, cos(w) * e[0][0] * 0.5), n, Vector2(float(e[1]) / sides, e[0][1])])
			for x in [0, 1, 2, 0, 2, 3]:
				t.set_normal(corner[x][1])
				t.set_uv(corner[x][2])
				t.add_vertex(corner[x][0])
	return t.commit()


## Towers as far as one sees## Towers as far as one sees; many are broken off and burn.
func city() -> void:
	var look := made(TOWER)
	var shapes := [
		lathe([[1.0, 0.0], [0.86, 0.1], [0.7, 0.32], [0.62, 0.6], [0.66, 0.62], [0.66, 0.64], [0.5, 0.66], [0.42, 0.86], [0.3, 0.93], [0.06, 0.96], [0.03, 1.0], [0.0, 1.0]], 40),      # a needle
		lathe([[1.0, 0.0], [1.0, 0.36], [1.08, 0.37], [1.08, 0.39], [0.74, 0.4], [0.74, 0.68], [0.8, 0.69], [0.8, 0.71], [0.5, 0.72], [0.5, 0.9], [0.56, 0.91], [0.56, 0.93], [0.2, 0.94], [0.04, 0.97], [0.03, 1.0], [0.0, 1.0]], 40),      # in steps
		lathe([[1.0, 0.0], [0.92, 0.5], [0.8, 0.8], [0.84, 0.81], [0.84, 0.83], [0.6, 0.86], [0.3, 0.95], [0.0, 1.0]], 6),      # edged
		lathe([[0.7, 0.0], [0.62, 0.3], [0.7, 0.55], [0.95, 0.78], [1.0, 0.86], [0.9, 0.9], [0.3, 0.96], [0.0, 1.0]], 40),      # a calyx
	]
	var places := []
	for i in 230:
		var a := rng.randf() * TAU
		var far := 62.0 + 520.0 * pow(rng.randf(), 1.15)
		var way := Vector3(sin(a) * far, 0, cos(a) * far)
		if absf(way.x) < 15.0 + absf(way.z) * 0.1:                 # the street stays open to both sides
			way.x += signf(way.x + 0.01) * (17.0 + absf(way.z) * 0.12)
		places.append(way)
	for kind in shapes.size():
		var mine := places.filter(func(v): return places.find(v) % shapes.size() == kind)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = shapes[kind]
		many.instance_count = mine.size()
		for i in mine.size():
			var way: Vector3 = mine[i]
			var broken := rng.randf()
			var tall := rng.randf_range(70, 190) * (1.25 if way.length() > 260 else 1.0)
			var wide := rng.randf_range(11, 24) * (0.7 if kind == 0 else 1.0)
			var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.02, 0.09) if broken > 0.85 else 0.0)
			many.set_instance_transform(i, Transform3D(turn * Basis.from_scale(Vector3(wide, tall, wide)), way + Vector3.UP * (tall * 0.5 - DEEP)))
			many.set_instance_custom_data(i, Color(broken, tall / 100.0, wide / 26.0, rng.randf()))
			if broken > 0.6 and way.length() < 300 and smokes.size() < 12:
				smokes.append(way + Vector3.UP * (tall * 0.72 - DEEP))
		var m := MultiMeshInstance3D.new()
		m.multimesh = many
		m.material_override = look
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 4                                              # the lamps of the street are not for them
		add_child(m)
	# between them the lower houses, down in the smoke
	var low := MultiMesh.new()
	low.transform_format = MultiMesh.TRANSFORM_3D
	low.use_custom_data = true
	low.mesh = lathe([[1.0, 0.0], [1.0, 0.9], [0.8, 0.92], [0.8, 1.0], [0.0, 1.0]], 4)
	low.instance_count = 700
	for i in low.instance_count:
		var a := rng.randf() * TAU
		var far := 56.0 + 640.0 * pow(rng.randf(), 0.9)
		var tall := rng.randf_range(8, 34)
		var wide := rng.randf_range(12, 30)
		low.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(wide, tall, wide * rng.randf_range(0.6, 1.4))), Vector3(sin(a) * far, tall * 0.5 - DEEP, cos(a) * far)))
		low.set_instance_custom_data(i, Color(rng.randf() * 0.59, tall / 100.0, wide / 26.0, rng.randf()))
	var l := MultiMeshInstance3D.new()
	l.multimesh = low
	l.material_override = look
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.layers = 4
	add_child(l)
	var dusk := DirectionalLight3D.new()                       # what is left of the sun on the towers: an edge, no more
	dusk.light_color = Color(1.0, 0.45, 0.2)
	dusk.light_energy = 0.5
	dusk.light_specular = 0.25
	dusk.light_cull_mask = 4
	dusk.look_at_from_position(Vector3.ZERO, -SUN)
	add_child(dusk)


## Theirs hangs over it: a dark blade with green light, and fires down.
func ship() -> void:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0, 0, -48)
	var back := Vector3(0, 5, 44)
	var ridge := Vector3(0, 6.5, 2)
	var keel := Vector3(0, -4.5, 6)
	var keel2 := Vector3(0, -3, 44)
	for side in [-1.0, 1.0]:
		var mid := Vector3(side * 9.5, 0, 12)
		var tail := Vector3(side * 6.5, 0, 48)
		var tip := Vector3(side * 34, -3, 44)                     # a wing swept far back
		var root := Vector3(side * 8, 0, 30)
		for tri in [[nose, ridge, mid], [mid, ridge, back], [mid, back, tail], [nose, keel, mid], [mid, keel, keel2], [mid, keel2, tail], [tail, back, keel2],
				[mid, tip, root], [mid + Vector3.UP * 0.9, tip, root + Vector3.UP * 0.9], [mid, tip, mid + Vector3.UP * 0.9]]:
			var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
			if n.dot(tri[0] + tri[1] + tri[2] - Vector3(0, 0, 45)) < 0.0:
				n = -n
			for v in tri:
				t.set_normal(n)
				t.add_vertex(v)
	var hull := t.commit()
	var dark := made(HULL)
	var green := StandardMaterial3D.new()
	green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	green.albedo_color = Color(0.5, 3.4, 1.1)
	for n in 3:
		var s := Node3D.new()
		s.name = "Ship" if n == 0 else "Ship%d" % n
		add_child(s)
		s.position = [Vector3(-46, 78, -170), Vector3(150, 120, -420), Vector3(-230, 100, -330)][n]
		s.rotation = [Vector3(0.12, 0.5, 0.05), Vector3(0.05, -0.4, -0.08), Vector3(0.08, 1.1, 0.1)][n]
		var m := MeshInstance3D.new()
		m.mesh = hull
		m.material_override = dark
		s.add_child(m)
		for i in 9:
			var g := MeshInstance3D.new()
			var b := SphereMesh.new()
			b.radius = 0.55
			b.height = 1.1
			b.material = green
			g.mesh = b
			g.position = Vector3([-1, 0, 1][i % 3] * 6.0, -3.6, -12 + 12 * (i / 3))
			s.add_child(g)


func street() -> void:
	var stone := scan("concrete_wall_006", 0.45, Color(0.5, 0.52, 0.58))
	var rock := scan("rock_face_03", 0.5, Color(0.4, 0.4, 0.44))
	var whole := lathe([[1.3, 0.0], [1.3, 0.05], [1.0, 0.07], [0.9, 0.5], [0.84, 0.93], [1.12, 0.95], [1.12, 1.0], [0.0, 1.0]], 8)
	var stump := lathe([[1.3, 0.0], [1.3, 0.08], [1.0, 0.12], [0.94, 0.9], [0.5, 1.0], [0.0, 0.94]], 8)
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color(0.3, 0.8, 1.5)
	var out := StandardMaterial3D.new()
	out.albedo_color = Color(0.02, 0.03, 0.04)
	for side in [-1.0, 1.0]:
		var edge := MeshInstance3D.new()                          # a line of light along the top of the wall
		var bar := BoxMesh.new()
		bar.size = Vector3(0.05, 0.05, 60)
		bar.material = shine
		edge.mesh = bar
		edge.position = Vector3(side * 9.97, 2.2, 0)
		add_child(edge)
		for k in 6:                                               # a row of pillars, one or the other fallen
			var at := Vector3(side * 7.5, 0, -22 + k * 8.0)
			var high := [7.0, 3.1, 7.0, 5.2, 1.6, 7.0][(k + int(side) + 1) % 6] as float
			var m := MeshInstance3D.new()                           # eight-sided, with a foot, a band of light and, where it still stands whole, a head
			m.mesh = whole if high > 6.0 else stump
			m.material_override = stone
			m.scale = Vector3(1.5, high, 1.5)
			m.position = at + Vector3.UP * high / 2
			add_child(m)
			var hard := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(1.3, high, 1.3)
			hard.add_child(shape)
			hard.position = m.position
			add_child(hard)
			var band := MeshInstance3D.new()
			var ring := CylinderMesh.new()
			ring.top_radius = 0.66
			ring.bottom_radius = 0.66
			ring.height = 0.05
			ring.radial_segments = 8
			ring.material = shine if (k + int(side)) % 3 else out
			band.mesh = ring
			band.position = at + Vector3.UP * 1.25
			band.rotation.y = PI / 8
			add_child(band)
			if high < 6.0:
				box(at + Vector3(side * -1.2, 0.55, 2.0 + high * 0.3), Vector3(1.1, 1.1, 3.4), stone, Vector3(0.05, side * 0.5, 0.12))
		box(Vector3(side * 10.5, 1.2, 0), Vector3(1.0, 2.4, 60), stone)
	for i in 34:
		var at := Vector3(rng.randf_range(3.4, 7.0) * [-1.0, 1.0][i % 2], 0.1, rng.randf_range(-24, 14))
		var s := rng.randf_range(0.2, 0.9)
		box(at, Vector3(s, s * 0.7, s * 1.3), rock if i % 3 else stone, Vector3(rng.randf() * 0.7, rng.randf() * TAU, rng.randf() * 0.7), false)
	for at in [Vector3(-5.6, 0, -9), Vector3(5.8, 0, -3.5), Vector3(-6.0, 0, 6.5), Vector3(5.2, 0, -16)]:
		var f := Node3D.new()
		f.set_script(load("res://fire.gd"))
		f.tall = 2.3
		f.wide = 0.62
		add_child(f)
		f.position = at
		f.build(0.45)
	wall_look = made(WALL)
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bent := 9.0                                            # the radius of its curve
	var cols := 40
	var rows := 12
	for i in cols:
		for k in rows:
			for e in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := float(i + e[0]) / cols
				var v := float(k + e[1]) / rows
				var w := (u - 0.5) * 7.4 / bent
				t.set_normal(Vector3(sin(w), 0, -cos(w)))
				t.set_uv(Vector2(u, v))
				t.add_vertex(Vector3(sin(w) * bent, (0.5 - v) * 3.1, bent - cos(w) * bent))
	wall.mesh = t.commit()
	wall.material_override = wall_look
	wall.position = Vector3(0, 1.55, 2.0)
	add_child(wall)
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(6.4, 2.6, 0.1)
	wall_body.add_child(c)
	wall.add_child(wall_body)
	var fire_light := DirectionalLight3D.new()                 # the burning sky behind those who come
	fire_light.light_color = Color(1.0, 0.52, 0.26)
	fire_light.light_energy = 1.5
	fire_light.shadow_enabled = true
	fire_light.directional_shadow_max_distance = 60.0
	fire_light.rotation = Vector3(-0.42, PI + 0.35, 0)
	fire_light.light_cull_mask = 0xFFFFF & ~4
	add_child(fire_light)
	var cold := DirectionalLight3D.new()
	cold.light_color = Color(0.5, 0.66, 1.0)
	cold.light_energy = 1.1
	cold.rotation = Vector3(-0.6, -0.55, 0)
	cold.light_cull_mask = 0xFFFFF & ~4
	add_child(cold)


func somebody(file: String, arm: String, at: Vector3, to: Vector3, team: int) -> Node3D:
	var p: Node3D = main.pawn(file, arm, global_position + at + Vector3.UP * 0.1, team)
	p.reparent(self)
	p.script_of = "briefing"
	p.gait = "walk"
	p.alertness = 2
	p.crouched = false
	p.look_point = global_position + to
	p.rotation.y = atan2(at.x - to.x, at.z - to.z)
	return p


func people() -> void:
	for i in 6:
		var x: float = [-3.4, 0.4, 3.2, -1.6, 1.9, -4.4][i]
		foes.append(somebody("haaken", "haaken", Vector3(x, 0, -15 - [0.0, 2.4, 0.8, 4.5, 5.2, 7.0][i]), Vector3(x * 0.5, 1, 4), 1))
	brute = somebody("warrior", "haaken", Vector3(-0.6, 0, -13), Vector3(0, 1, 4), 1)
	for p in foes + [brute]:                                   # what the others throw at them does nothing, or the last picture would be without him
		p.holy = true                                          # nor does it stun them
		p.health = 1000000.0
		p.full = p.health
	var light := made(LIGHTFOLK)
	var halo := made(HALO)
	for i in 9:
		var x: float = [-2.3, -0.9, 0.7, 2.2, -1.5, 1.4, 0.0, -2.6, 2.8][i]
		var z: float = [3.4, 3.9, 3.5, 4.0, 7.0, 7.6, 9.0, 8.4, 6.6][i]
		var p := somebody("oma" if i % 3 == 1 else "langaran", "", Vector3(x, 0, z), Vector3(x * 0.6, 1, -12) if i < 4 else Vector3(x, 1, 30), 0)
		p.health = 30.0
		p.full = 30.0
		if i == 3:
			p.health = 5000.0                                      # he is left for the last picture
		for m in main.meshes(p.model):
			m.material_overlay = light
		var glow := MeshInstance3D.new()                          # they shine a little into the smoke round them
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 3.4)
		glow.mesh = q
		glow.material_override = halo
		glow.position.y = 1.0
		p.add_child(glow)
		halos.append([p, glow])
		if i % 2 == 0:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(0.5, 0.75, 1.0)
			lamp.light_energy = 0.55
			lamp.omni_range = 3.2
			lamp.position.y = 1.1
			glow.add_child(lamp)
		folk.append(p)


## Ash, embers and smoke.
func air() -> void:
	for one in [[260, 0.035, Color(3.0, 0.9, 0.2), 0.5, 1.2, 6.0, true], [200, 0.05, Color(0.42, 0.4, 0.4, 0.8), -0.45, 0.6, 9.0, false], [46, 5.0, Color(0.11, 0.085, 0.08, 0.34), 0.25, 0.7, 11.0, false]]:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * one[1]
		quad.material = main.fx.sheet(one[2], one[6]) if one[1] < 1.0 else main.fx.dusty(one[2])
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.amount = one[0]
		p.lifetime = one[5]
		p.preprocess = one[5]
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(9, 2.6, 18) if one[1] < 1.0 else Vector3(13, 1.0, 22)
		p.direction = Vector3(0.6, one[3], 0.4)
		p.spread = 40.0
		p.initial_velocity_min = one[4] * 0.4
		p.initial_velocity_max = one[4]
		p.gravity = Vector3(0.05, one[3] * 0.12, 0)
		p.angle_max = 360.0
		p.position = Vector3(0, 2.2 if one[1] < 1.0 else 1.0, -5)
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0))
		fade.set_color(1, Color(1, 1, 1, 0))
		fade.add_point(0.3, Color.WHITE)
		fade.add_point(0.7, Color.WHITE)
		p.color_ramp = fade
		add_child(p)


	for at in smokes:                                          # a column of smoke over each tower that burns
		var quad := QuadMesh.new()
		quad.size = Vector2(26, 26)
		quad.material = main.fx.sheet(Color(0.05, 0.042, 0.04, 0.6), false)       # round puffs: a square one would show at this size
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.amount = 14
		p.lifetime = 16.0
		p.preprocess = 16.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 4.0
		p.direction = Vector3(0.35, 1, 0.2)
		p.spread = 8.0
		p.initial_velocity_min = 4.0
		p.initial_velocity_max = 6.5
		p.gravity = Vector3(0.25, 0, 0.1)
		p.angle_max = 360.0
		var grow := Curve.new()
		grow.max_value = 3.0
		grow.add_point(Vector2(0, 0.5))
		grow.add_point(Vector2(1, 3.0))
		p.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.set_color(0, Color(1.0, 0.5, 0.25, 0))
		fade.set_color(1, Color(1, 1, 1, 0))
		fade.add_point(0.12, Color(1.0, 0.75, 0.6, 1))
		fade.add_point(0.6, Color(1, 1, 1, 0.8))
		p.color_ramp = fade
		p.position = at
		p.visibility_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 160, 120))
		add_child(p)


func _process(_delta: float) -> void:
	for h in halos:                                            # who has fallen shines no more
		h[1].visible = is_instance_valid(h[0]) and h[0].health > 0 and not is_instance_valid(h[0].doll)


# ---- what happens

func to_(who: Node3D, at: Vector3, gait := "walk") -> void:
	if is_instance_valid(who) and who.health > 0:
		who.gait = gait
		who.path = PackedVector3Array([global_position + at])      # there is no walking net up here


## The camera: from, at what, angle, how far it drifts.
func see(from: Vector3, at: Vector3, angle: float, drift: Vector3) -> void:
	seen += 1
	talks.shot = "vision%d" % seen
	talks.shot_for = 0.0
	talks.key.light_energy = 0.0
	talks.from = global_position + from
	talks.to = global_position + at
	talks.drift = drift
	talks.camera.fov = angle
	talks.look()


func volley(time: float, aim: Array, miss := 0.25) -> void:
	while time > 0 and not over:
		var who: Node3D = foes.pick_random()
		var left := aim.filter(func(v): return is_instance_valid(v) and v.health > 0)
		if who.health > 0 and who.firing <= 0:
			var at: Vector3 = left.pick_random().global_position + Vector3.UP * 1.1 if left else global_position + Vector3(rng.randf_range(-3, 3), 1.0, 9)
			who.shoot(at, miss)
		var wait := rng.randf_range(0.1, 0.28)
		time -= wait
		await main.mission.pause(wait)
		if main.mission.skip:
			return


## They have weapons too, of light, out of the open hand. It does not help them.
func answer(time: float) -> void:
	while time > 0 and not over and not main.mission.skip:
		var left := folk.slice(0, 4).filter(func(v): return is_instance_valid(v) and v.health > 0)
		if left.is_empty():
			return
		var who: Node3D = left.pick_random()
		who.gesture("P90_signal_stop", 1.6)
		var from: Vector3 = who.global_position + Vector3.UP * 1.35 - who.global_basis.z * 0.55
		var to: Vector3 = global_position + Vector3(rng.randf_range(-5, 5), rng.randf_range(0.0, 2.6), -16)
		main.bolt(who, from, (to - from).normalized(), "zat")
		var wait := rng.randf_range(0.3, 0.6)
		time -= wait
		await main.mission.pause(wait)


## From the ship down into the city.
func rain(time: float) -> void:
	var s: Node3D = get_node("Ship")
	while time > 0 and not over and not main.mission.skip:
		var from: Vector3 = s.global_transform * Vector3(rng.randf_range(-9, 9), -4, rng.randf_range(-12, 12))
		var to := global_position + Vector3(rng.randf_range(-90, 60), 0, rng.randf_range(-190, -70))
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.35
		c.bottom_radius = 0.35
		c.height = from.distance_to(to)
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		look.albedo_color = Color(0.6, 3.6, 1.2)
		look.disable_fog = true
		c.material = look
		m.mesh = c
		add_child(m)
		m.global_position = (from + to) / 2
		m.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
		create_tween().tween_property(look, "albedo_color", Color(0, 0, 0, 0), 0.5)
		main.fx.flash(to + Vector3.UP * 5, Color(1, 0.6, 0.3), 30.0, 0.6, 45.0)
		main.fx.cloud(to + Vector3.UP * 3, Vector3.UP, Color(0.5, 0.2, 0.08, 0.6), 9.0, 10, 14.0, 2.2, 60.0)
		var wait := rng.randf_range(0.2, 0.55)
		time -= wait
		await main.mission.pause(wait)


func sound(name_: String, at: Vector3, loud: float, pitch := 1.0, reach := 30.0) -> void:
	main.say(name_, global_position + at, loud, pitch, 0.0, reach)


func fell(who: Node3D, way: Vector3) -> void:
	if is_instance_valid(who) and who.health > 0:
		who.hurt(60.0, way, null)                              # more would tear the joints apart


## Runs from the first picture to the last, unless it is skipped.
func show_it() -> void:
	var away := []                                             # the map has a sky of its own, a box that would stand round this
	for v in main.find_children("*", "GeometryInstance3D", true, false):
		if v.visible and not is_ancestor_of(v) and not main.player.is_ancestor_of(v) and not main.fx.is_ancestor_of(v):
			away.append(v)
			v.hide()
	show()
	process_mode = PROCESS_MODE_INHERIT
	talks.camera.environment = env
	await acts()
	over = true
	for v in away:
		if is_instance_valid(v):
			v.show()
	talks.camera.environment = null
	for who in folk + foes + [brute]:
		if is_instance_valid(who) and is_instance_valid(who.doll):
			who.doll.queue_free()
	queue_free()


func cut(time := 0.5) -> void:
	talks.flash(time)
	await main.mission.pause(time * 0.3)


func acts() -> void:
	var m: Node = main.mission
	# the city
	see(Vector3(9, 15, 34), Vector3(-9, 21, -60), 58.0, Vector3(-3.0, -1.2, -3.0))
	sound("explosion_ambience_m08_loop_mono", Vector3(0, 5, 10), -8.0, 0.8, 60.0)
	sound("m20b_distanthaakenfire", Vector3(0, 5, 10), -6.0, 0.9, 60.0)
	rain(5.0)
	await m.pause(4.2)
	if m.skip: return
	# they come
	await cut()
	for i in foes.size():
		to_(foes[i], foes[i].position + Vector3(0, 0, 9.5))
	to_(brute, brute.position + Vector3(0, 0, 9.5))
	see(Vector3(1.5, 0.75, -3.6), Vector3(-0.5, 1.6, -13), 46.0, Vector3(-0.5, 0.05, 0.5))
	volley(12.0, folk.slice(0, 3), 0.4)
	await m.pause(3.4)
	if m.skip: return
	# the others behind their wall of light
	await cut()
	answer(3.4)
	see(Vector3(-3.6, 1.7, 6.4), Vector3(0.9, 1.15, 0.2), 52.0, Vector3(0.5, 0.0, -0.3))
	var t := create_tween()
	for i in 6:
		t.tween_callback(func(): wall_look.set_shader_parameter("struck", Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(-0.7, 0.8), 0)))
		t.tween_interval(0.36)
	await m.pause(2.3)
	if m.skip: return
	wall_body.collision_layer = 0
	sound("haakenshieldexplode", Vector3(0, 1.3, 2), 0.0, 0.9)
	main.fx.flash(global_position + Vector3(0, 1.4, 2.4), Color(0.5, 0.75, 1.0), 14.0, 0.45, 12.0)
	main.fx.streaks(global_position + Vector3(0, 1.4, 2.2), Vector3(0, 0.3, 1), 70, 9.0, 0.7, Color(0.7, 1.5, 3.4))
	create_tween().tween_method(func(v: float): wall_look.set_shader_parameter("much", v), 3.0, 0.0, 0.35)
	for i in 3:
		await m.pause(0.3)
		fell(folk[i], Vector3([-0.4, 0.2, 0.5][i], 0.15, 1.0))
	await m.pause(0.9)
	if m.skip: return
	# who runs is shot from behind
	await cut()
	for i in range(4, 9):
		to_(folk[i], Vector3(folk[i].position.x * 0.8, 0, 24), "run")
	see(Vector3(-1.2, 0.9, 17.5), Vector3(0.2, 1.3, 6.0), 44.0, Vector3(0.3, 0, 0.6))
	for i in 5:
		await m.pause(0.42)
		fell(folk[[5, 7, 4, 8, 6][i]], Vector3(rng.randf_range(-0.3, 0.3), 0.2, 1.0))
	await m.pause(0.8)
	if m.skip: return
	# the last one, and the one who enjoys it
	over = true
	brute.put(global_position + Vector3(0.0, 0.1, 1.9))
	brute.look_point = folk[3].global_position + Vector3.UP
	await cut()
	var last: Node3D = folk[3]
	last.health = 30.0
	last.put(global_position + Vector3(1.5, 0.1, 3.5))
	last.crouched = true
	last.look_point = brute.global_position + Vector3.UP * 2.0
	to_(brute, last.position + Vector3(-1.1, 0, -0.9))
	see(Vector3(4.3, 0.95, 5.6), Vector3(1.35, 1.35, 3.2), 42.0, Vector3(-0.35, 0.1, -0.2))
	sound("m21_haakencrystal_loop", Vector3(1, 1, 3), -14.0, 0.7, 8.0)
	await m.pause(1.9)
	if m.skip: return
	brute.gesture("haaken_com_melee01")
	await m.pause(0.55)
	fell(last, Vector3(0.6, 0.3, 0.45))
	sound("haakenimpact", Vector3(1, 1, 3), -4.0, 0.7)
	await m.pause(1.0)
	if m.skip: return
	await cut(0.35)
	var there := brute.global_position - global_position
	see(there + Vector3(0.75, 1.55, 2.7), there + Vector3.UP * 1.95, 40.0, Vector3(-0.1, 0.05, -0.3))
	brute.look_point = talks.camera.global_position
	brute.gesture("haaken_com_roar")
	sound("m10_scream", Vector3(1, 1, 3), -12.0, 0.55, 14.0)
	await m.pause(1.8)
	if m.skip: return
	await cut(1.5)

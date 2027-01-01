extends Node3D
## Space as the Prologue shows it: a world with its air and clouds, a moon, stars and a nebula, and the ships of Anubis. It hangs far above the map, everything a
## tenth of its size, with a sun of its own that shines on nothing else.
## The pictures are painted by tools/planet.py, the large ships built by tools/fleet.py; gliders and Al'kesh are the original's.
## Test: SG1_MAP=PROLOGUE SG1_SHIPS=1 photographs every ship from near, and the world (ships_test.gd).

const Pictures := preload("res://pictures.gd")
const SUN := Vector3(0.86, 0.36, 0.22)
const OURS := 1 << 18                                      # the layer of what hangs here
const REACH := 1.308997                                    # the pictures of planet, moon and nebula cover 75 degrees round their middle
const MAP := """
const float REACH = 1.308997;
vec2 place(vec3 p) { float a = acos(clamp(p.z, -1.0, 1.0)); vec2 d = p.xy / max(length(p.xy), 1e-6); return 0.5 + 0.5 * vec2(d.x, -d.y) * min(a / REACH, 1.0); }
"""
const NOISE := """
float h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float f(vec3 p, int many) { float s = 0.0, a = 0.5; for (int i = 0; i < many; i++) { s += a * n(p); p = p * 2.03 + 7.1; a *= 0.5; } return s; }
"""
const GROUND := """
uniform sampler2D fires : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;      // fires, smoke, towns, how late
uniform float war = 0.0;
uniform float wild = 1.0;                                  // 1: the world of the Prologue, with towering clouds, fiery dusk and glaring lakes; less: the Earth as it is on photos
// what one sees of a world: `up` is the place on it, `look` the way from there to the eye, `sun` where the sun is, all as the ball itself is turned; air 0 is a moon, ice 1 lies under snow
vec3 ground_of(sampler2D colour_, sampler2D data_, sampler2D cover_, vec3 up, vec3 look, vec3 sun_, float air_, float ice_) {
	vec2 uv = place(up);
	vec3 d = texture(data_, uv).rgb;
	vec2 k = texture(cover_, uv).rg;                       // cloud, water
	// the ground, tilted as its hills are
	vec2 flat_ = up.xy / max(length(up.xy), 1e-6);
	vec3 away = normalize(vec3(flat_ * up.z, -length(up.xy))), round_ = vec3(-flat_.y, flat_.x, 0.0);
	vec2 s = d.rg * 2.0 - 1.0;
	vec3 tilted = normalize(up - (away * dot(s, flat_) + round_ * dot(s, vec2(-flat_.y, flat_.x))) * 0.9);
	float day = dot(up, sun_);
	// which way the sun is on the picture, for the shadows of the clouds
	vec3 there = sun_ - up * day;
	vec2 to = vec2(dot(there, away), dot(there, round_));
	vec2 step_ = (flat_ * to.x + vec2(-flat_.y, flat_.x) * to.y) * vec2(1.0, -1.0) / (2.0 * REACH);
	float low = clamp(1.0 / max(day + 0.15, 0.2), 1.0, 4.0);
	float over = texture(cover_, uv + step_ * 0.0055 * low).r;
	float ahead = texture(cover_, uv + step_ * 0.0022 * low).r, ahead2 = texture(cover_, uv + step_ * 0.010 * low).r;
	float lit = smoothstep(-0.05, 0.22, day);
	vec3 light = mix(mix(vec3(0.95, 0.66, 0.50), vec3(1.35, 0.50, 0.20), wild), vec3(1.0, 0.965, 0.92), smoothstep(0.0, 0.34, day)) * lit * (0.35 + 0.95 * max(day, 0.0));
	vec3 c = mix(texture(colour_, uv).rgb, vec3(0.60, 0.66, 0.74) * (0.72 + 0.5 * d.b), ice_ * (1.0 - k.g));
	float hills = clamp(dot(tilted, sun_) / max(day, 0.18), 0.0, 1.9);
	float water = k.g * air_;
	vec3 half_ = normalize(sun_ + look);
	vec3 g = c * light * mix(hills, 1.0, water) * mix(1.55, 0.8, water);
	g += light * vec3(1.0, 0.86, 0.68) * pow(max(dot(up, half_), 0.0), 220.0) * water * 2.2 * wild * wild;
	g *= 1.0 - 0.62 * wild * over * air_ * smoothstep(0.0, 0.1, day);
	// war: fires on the dark side, smoke that drifts off them, and flashes
	vec4 w = texture(fires, uv);
	float begun = smoothstep(w.a * 0.75, w.a * 0.75 + 0.25, war) * air_;      // not everywhere at once
	float beat = 0.8 + 0.2 * sin(TIME * (2.0 + 5.0 * h(floor(up * 60.0))) + 40.0 * h(floor(up * 47.0)));
	float fire = w.r * begun, smoke = w.g * begun;
	g = mix(g, vec3(0.050, 0.040, 0.036) * light, smoke * 0.82);
	g += (vec3(4.2, 1.05, 0.14) * fire + vec3(3.0, 2.2, 1.2) * pow(fire, 4.0)) * beat * mix(1.0, 0.75, lit) * (1.0 - 0.45 * smoke);
	float when = floor(TIME * 3.0);
	vec3 spot = floor(up * 34.0);
	float flash = step(0.9945, h(spot + when * 0.37)) * exp(-pow(length(fract(up * 34.0) - 0.5) * 3.4, 2.0)) * (1.0 - fract(TIME * 3.0)) * w.g;
	g += vec3(5.0, 3.3, 1.7) * flash * begun;
	// towns, while there are any
	g += vec3(1.0, 0.62, 0.26) * w.b * (1.0 - lit) * 1.1 * air_ * (1.0 - begun * 0.9);
	// clouds: thick ones white, their far sides grey, thin ones let the ground through
	float cloud = k.r * air_;
	float thick = smoothstep(0.03, 0.62, cloud);
	float shade = clamp(1.0 + ((cloud - ahead) * 3.2 + (cloud - ahead2) * 1.5) * wild, 0.30, 1.6);
	vec3 white = vec3(0.86, 0.85, 0.86) * light * shade * (1.05 + 0.25 * wild);
	white += vec3(1.6, 0.5, 0.12) * fire * 0.35 * (1.0 - lit);
	g = mix(g, white, thick * 0.93);
	// the air over it all: more of it towards the edge
	float edge = 1.0 - clamp(dot(up, look), 0.0, 1.0);
	vec3 haze = mix(mix(vec3(0.34, 0.24, 0.26), vec3(0.95, 0.34, 0.12), wild), vec3(0.30, 0.56, 0.86), smoothstep(-0.02, 0.30, day)) * smoothstep(-0.16, 0.25, day);
	g = mix(g, haze * 0.85, air_ * (0.018 + 0.62 * pow(edge, 3.2)) * smoothstep(-0.2, 0.2, day));
	g += haze * air_ * pow(edge, 7.0) * 1.1;
	return g;
}
"""
const WORLD := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D data : filter_linear_mipmap_anisotropic, repeat_disable;      // slope, height
uniform sampler2D cover : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;      // cloud, water; a moon has none
uniform vec3 sun;                                          // as the ball itself is turned
uniform float air = 1.0;                                   // 0: a moon
varying vec3 at;
varying vec3 look_;
""" + MAP + NOISE + GROUND + """
void vertex() { at = normalize(VERTEX); look_ = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX; }
void fragment() { ALBEDO = ground_of(colour, data, cover, normalize(at), normalize(look_), sun, air, 0.0); }"""
const GLOW := """
// the air beside a world, so high over its ground (in radii), where the sun stands so
vec3 air_of(float high, float day) {
	float thin = exp(-high / 0.0042), veil = exp(-high / 0.013);
	vec3 c = mix(vec3(1.2, 0.36, 0.10), vec3(0.42, 0.72, 1.0), smoothstep(-0.05, 0.28, day)) * thin * 1.25 + mix(vec3(0.5, 0.15, 0.10), vec3(0.14, 0.30, 0.75), smoothstep(-0.05, 0.3, day)) * veil * 0.5;
	return c * smoothstep(-0.22, 0.22, day);
}
"""
const AIR := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, cull_front, depth_draw_never;
uniform vec3 sun;
uniform float outer = 1.06;
varying vec3 at;
varying vec3 eye_;
""" + GLOW + """
void vertex() { at = VERTEX; eye_ = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 way = normalize(at - eye_);
	vec3 near = (eye_ - way * dot(eye_, way)) * outer;       // where this look passes closest to the middle; the ball under it has the radius 1
	float high = max(length(near) - 1.0, 0.0);
	ALBEDO = air_of(high, dot(normalize(near), sun)) * smoothstep(outer - 1.0, (outer - 1.0) * 0.6, high);
}"""
const FAR := """
uniform sampler2D nebula : source_color, filter_linear_mipmap, repeat_disable;
float star(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
// stars and the nebula, in a direction as the picture is turned
vec3 far_of(vec3 d) {
	vec4 mist = texture(nebula, place(d));
	mist.rgb *= smoothstep(1.30, 1.05, acos(clamp(d.z, -1.0, 1.0)));
	vec3 c = mist.rgb * 0.62;
	float band = clamp(dot(mist.rgb, vec3(2.4)), 0.0, 1.0);
	float wide = length(fwidth(d));                          // one point of the screen: no star is smaller, else it would twinkle as the camera moves
	for (int k = 0; k < 3; k++) {
		float grid = k == 0 ? 70.0 : k == 1 ? 150.0 : 290.0;
		vec3 p = d * grid, i = floor(p);
		float r = star(i + float(k) * 31.0);
		vec3 mid = normalize(i + 0.25 + 0.5 * vec3(star(i + 3.0), star(i + 5.0), star(i + 9.0)));
		float size = max(wide * 0.75, 0.00042);
		float far = length(d - mid) / size;
		float blaze = pow(star(i + 23.0), k == 0 ? 7.0 : 4.0);
		float much = step((k == 0 ? 0.975 : k == 1 ? 0.95 : 0.90) - 0.07 * band, r) * (0.06 + (k == 0 ? 3.2 : k == 1 ? 0.75 : 0.28) * blaze);
		float glare = k == 0 ? 0.05 * blaze * exp(-far * 0.33) : 0.0;
		c += (exp(-far * far) + glare) * much * mix(vec3(1.0, 0.78, 0.58), vec3(0.66, 0.80, 1.0), star(i + 17.0)) * mist.a * 1.3;
	}
	return c;
}
"""
const STARS := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying vec3 at;
""" + MAP + FAR + """
void vertex() { at = VERTEX; }
void fragment() { ALBEDO = far_of(normalize(at)); }"""
const GLOBE := """
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D data : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cover : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
// a world somewhere far out, in the direction e; `world` is where it is, its length the sine of half the angle it takes, `turn` turns the view as its picture is turned.
// a: how much of the place it covers. Beside it is its air.
vec4 globe(sampler2D colour_, sampler2D data_, sampler2D cover_, vec3 e, vec3 world_, mat3 turn_, vec3 sun_, float air_, float ice_) {
	float s = length(world_);
	if (s < 0.004) return vec4(0.0);
	vec3 w = world_ / s;
	float b = dot(e, w), miss = length(e - w * b);
	vec3 up = normalize(e * (b - sqrt(max(s * s - miss * miss, 0.0))) - w);      // beside it the place next to it, so that the picture goes on past the edge
	float over = clamp((s - miss) / max(fwidth(miss), 1e-6) + 0.5, 0.0, 1.0);
	vec3 c = ground_of(colour_, data_, cover_, turn_ * up, turn_ * -e, turn_ * sun_, air_, ice_) * over;
	c += air_of(max(miss / s - 1.0, 0.0), dot(up, sun_)) * (1.0 - over) * air_;
	return vec4(c, over) * step(0.0, b);
}
"""
## What lies outside a ship, for the panes of its windows and for the walls of its sky: all of it so far away that only the direction counts.
const VIEW := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D moon_colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D moon_data : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 world;
uniform mat3 world_turn;
uniform vec3 moon;
uniform mat3 moon_turn;
uniform mat3 far_turn;
uniform vec3 sun;
uniform float gas = 1.0;
uniform float bright = 1.0;
varying vec3 at;
""" + MAP + NOISE + GROUND + GLOW + FAR + GLOBE + """
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 e = normalize(at - CAMERA_POSITION_WORLD);
	vec3 c = far_of(far_turn * e) * gas;
	vec4 m = globe(moon_colour, moon_data, cover, e, moon, moon_turn, sun, 0.0, 0.0);
	c = c * (1.0 - m.a) + m.rgb;
	vec4 g = globe(colour, data, cover, e, world, world_turn, sun, 1.0, 0.0);
	c = c * (1.0 - g.a) + g.rgb;
	ALBEDO = c * bright;
}"""
const HULL := """shader_type spatial;
render_mode fog_disabled, cull_disabled;
uniform sampler2D plating : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 steel : source_color = vec3(0.27, 0.245, 0.225);
uniform vec3 gold : source_color = vec3(0.50, 0.305, 0.13);
uniform vec3 lamp : source_color = vec3(1.0, 0.80, 0.52);
uniform vec3 pane : source_color = vec3(1.0, 0.80, 0.52);      // the windows; lamp is the engines'
uniform vec3 heart : source_color = vec3(1.0, 0.055, 0.02);
uniform float grain = 0.036;
uniform float relief = 1.0;                                // how deep the plating's picture is
uniform float polish = 0.0;
varying vec4 tint;
""" + NOISE + """
varying vec3 at;
void vertex() { tint = COLOR; at = VERTEX; }
vec3 turned(vec3 n, vec3 p, vec2 uv, vec2 s) {             // the plates carry no tangents
	vec3 p1 = dFdx(p), p2 = dFdy(p);
	vec2 u1 = dFdx(uv), u2 = dFdy(uv);
	vec3 a = cross(p2, n), b = cross(n, p1);
	vec3 t = a * u1.x + b * u2.x, w = a * u1.y + b * u2.y;
	float k = inversesqrt(max(max(dot(t, t), dot(w, w)), 1e-20));
	return normalize(n + (t * s.x + w * s.y) * k);
}
void fragment() {
	vec4 d = texture(plating, UV * grain), e = texture(plating, UV * grain * 3.7 + 0.31);
	vec2 s = ((d.rg * 2.0 - 1.0) * 0.75 + (e.rg * 2.0 - 1.0) * 0.35) * relief;
	NORMAL = turned(normalize(NORMAL), VERTEX, UV, s);
	float dirt = f(at * 0.55, 4);
	float tone = tint.r * mix(1.0, (0.45 + 0.75 * d.b) * (0.75 + 0.4 * e.b), 0.35 + 0.65 * relief) * mix(0.62, 1.18, dirt);
	ALBEDO = mix(steel, gold, tint.b) * tone * (1.0 - step(0.02, tint.a) * 0.7);
	METALLIC = mix(0.45, 0.75, tint.b);
	ROUGHNESS = clamp(0.62 - 0.22 * d.b + 0.22 * (1.0 - dirt) - polish, 0.25, 0.9);
	SPECULAR = 0.55;
	if (tint.r < 0.003) { ALBEDO = vec3(0.006, 0.007, 0.009); METALLIC = 0.0; ROUGHNESS = 0.10; NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX))); }      // black glass
	if (!FRONT_FACING) { ALBEDO = vec3(0.004); METALLIC = 0.0; }      // inside there is nothing to see
	EMISSION = pane * (d.a * tint.g * 2.6) + mix(lamp * 2.4, heart * 1.35, tint.b) * tint.a;
}"""
const SMALL := """shader_type spatial;
render_mode fog_disabled, cull_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool bumped = false;
uniform vec4 glass = vec4(2.0);                            // which part of the picture is black glass
void fragment() {
	vec3 c = texture(picture, UV).rgb;
	vec3 n = normalize(NORMAL);
	float smooth_ = 0.45;
	if (bumped) {
		vec4 b = texture(bump, UV);
		vec3 p1 = dFdx(VERTEX), p2 = dFdy(VERTEX);
		vec2 u1 = dFdx(UV), u2 = dFdy(UV);
		vec3 a = cross(p2, n), q = cross(n, p1);
		vec3 t = a * u1.x + q * u2.x, w = a * u1.y + q * u2.y;
		n = normalize(n + (t * (b.r * 2.0 - 1.0) - w * (b.g * 2.0 - 1.0)) * inversesqrt(max(max(dot(t, t), dot(w, w)), 1e-20)));
		smooth_ = b.a;
	}
	NORMAL = n;
	ALBEDO = c * 1.15;
	METALLIC = 0.55;
	ROUGHNESS = clamp(1.0 - smooth_ * 0.85, 0.2, 0.85);
	SPECULAR = 0.6;
	if (UV.x > glass.x && UV.y > glass.y && UV.x < glass.z && UV.y < glass.w) { ALBEDO = vec3(0.006, 0.006, 0.008); METALLIC = 0.0; ROUGHNESS = 0.16; NORMAL = normalize(NORMAL); }
}"""

const FLASH := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
uniform float age = 0.0;
void vertex() {                                            // always towards the camera
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0) + vec4(VERTEX.xy * size, 0.0, 0.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), left = pow(1.0 - age, 2.0);
	float heart = exp(-r * r * mix(30.0, 160.0, age)) * 9.0;
	float ring = exp(-pow((r - age * 0.85) * 14.0, 2.0)) * 0.9;
	float line = exp(-abs(p.y) * 70.0) * exp(-abs(p.x) * 3.2) * 3.0;
	ALBEDO = (vec3(0.62, 0.80, 1.0) * (heart + line) + vec3(0.36, 0.30, 0.95) * ring) * left * smoothstep(1.0, 0.75, r);
}"""

var main: Node3D
var eye := Camera3D.new()                                  # the camera of what is seen of space
var sun := DirectionalLight3D.new()
var planet: ShaderMaterial
var world: MeshInstance3D
var moon: MeshInstance3D
var kinds := {}                                            # the ships, by name
const SIZE := {"flagship": 1.0, "hatak": 0.34, "glider": 0.105, "alkesh": 0.13}


func _ready() -> void:
	add_child(eye)
	eye.near = 0.2
	eye.far = 6000.0
	eye.fov = 48.0
	eye.cull_mask = OURS
	eye.environment = heaven()
	for l in main.suns:                                        # the map's own sun is not theirs
		l.light_cull_mask &= ~OURS
	sun.light_cull_mask = OURS
	sun.layers = OURS                                         # else a camera that sees only this layer does without it
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.light_energy = 4.2
	sun.light_angular_distance = 0.4
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 420.0
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -SUN)
	planet = ball("planet", Vector3(-60, -330, -520), 400.0, Vector3(0.04, 0.50, 0.86), 1.0)
	world = get_child(-2)
	ball("moon", Vector3(1330, 330, -2900), 190.0, Vector3(-0.35, -0.05, 0.93), 0.0)
	moon = get_child(-1)
	var far := thing(round_ball(), shader(STARS))
	far.scale = Vector3.ONE * 4500.0
	far.basis = Basis.looking_at(Vector3(-0.16, 0.10, 1.0), Vector3.UP).scaled(Vector3.ONE * 4500.0)
	far.material_override.set_shader_parameter("nebula", picture("Prologue.nebula_c", 2))
	small_ones()
	var plating := picture("Prologue.plating_d", 1)
	for n in ["flagship", "hatak"]:
		var file: Node3D = main.load_scene(main.content.path_join("prologue/%s.glb" % n))
		var hull := shader(HULL)
		hull.set_shader_parameter("plating", plating)
		if n == "hatak":
			hull.set_shader_parameter("steel", Color(0.27, 0.262, 0.29))
			hull.set_shader_parameter("grain", 0.05)
		keep(n, file, [hull])


## What the glider and the Al'kesh of tools/craft.py are made of. `far`: out in space, where no haze of a map reaches.
const CRAFT := {"glider": {"steel": Color(0.335, 0.345, 0.375), "gold": Color(0.60, 0.46, 0.25), "grain": 0.10, "relief": 0.16, "polish": 0.12, "lamp": Color(1.0, 0.62, 0.30)},
	"alkesh": {"steel": Color(0.31, 0.32, 0.325), "gold": Color(0.48, 0.39, 0.25), "grain": 0.07, "relief": 0.42, "polish": 0.06, "lamp": Color(0.42, 0.55, 1.0)}}
static func craft_look(content: String, what: String, far: bool) -> ShaderMaterial:
	var s := Shader.new()
	s.code = HULL if far else HULL.replace("fog_disabled, ", "")
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("plating", picture_of(content, "Prologue.plating_d", 1))
	for k in CRAFT[what]:
		m.set_shader_parameter(k, CRAFT[what][k])
	return m


## The small ships of tools/craft.py; without them the original's, with the large pictures.
func small_ones() -> void:
	if ["glider", "alkesh"].all(func(n): return FileAccess.file_exists(main.content.path_join("prologue/%s.glb" % n))):
		for n in ["glider", "alkesh"]:
			keep(n, main.load_scene(main.content.path_join("prologue/%s.glb" % n)), [craft_look(main.content, n, true)])
		return
	var file: Node3D = main.load_scene(main.content.path_join("prologue/level.gltf"))
	for n in ["glider", "alkesh"]:
		var m: MeshInstance3D = file.find_child(n, true, false)
		var looks := []
		for i in m.mesh.get_surface_count():
			var old := m.mesh.surface_get_material(i) as BaseMaterial3D
			var look := shader(SMALL)
			var name_: String = old.albedo_texture.resource_name
			look.set_shader_parameter("picture", picture(name_ + "_c", 1) if FileAccess.file_exists(main.content.path_join("hd/%s_c.png" % name_)) else old.albedo_texture)
			if FileAccess.file_exists(main.content.path_join("hd/%s_n.png" % name_)):
				look.set_shader_parameter("bump", picture(name_ + "_n", 1))
				look.set_shader_parameter("bumped", true)
			if "Alkesh_main" in name_:
				look.set_shader_parameter("glass", Vector4(0.56, 0.54, 1.0, 0.78))
			looks.append(look)
		m.get_parent().remove_child(m)
		m.owner = null
		var turned_ := ArrayMesh.new()                           # in the original's files the Al'kesh has its bow to the right and the glider its bow behind
		for i in m.mesh.get_surface_count():
			var t := SurfaceTool.new()
			t.append_from(m.mesh, i, Transform3D(Basis(Vector3.UP, PI / 2.0 if n == "alkesh" else PI), Vector3.ZERO))
			t.commit(turned_)
		m.mesh = turned_
		keep(n, m, looks)
	file.free()


func keep(n: String, file: Node3D, looks: Array) -> void:
	var m: MeshInstance3D = file if file is MeshInstance3D else file.find_children("*", "MeshInstance3D", true, false)[0]
	kinds[n] = [m.mesh, looks]
	file.free()


func craft(what: String, size := 1.0) -> Node3D:
	var m := MeshInstance3D.new()
	m.mesh = kinds[what][0]
	for i in m.mesh.get_surface_count():
		m.set_surface_override_material(i, kinds[what][1][i])
	m.layers = OURS
	m.scale = Vector3.ONE * SIZE[what] * size
	add_child(m)
	return m


## A burst of light where something leaves faster than light.
func flash(at: Vector3, size: float) -> void:
	var look := shader(FLASH)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	var m := thing(q, look)
	m.position = at
	m.scale = Vector3.ONE * size
	m.custom_aabb = AABB(-Vector3.ONE * 2.0, Vector3.ONE * 4.0)
	var t := create_tween()
	t.tween_method(func(v: float): look.set_shader_parameter("age", v), 0.0, 1.0, 0.9)
	t.tween_callback(m.queue_free)


func thing(mesh: Mesh, look: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = OURS
	add_child(m)
	return m


func round_ball() -> SphereMesh:
	var b := SphereMesh.new()
	b.radius = 1.0
	b.height = 2.0
	b.radial_segments = 256
	b.rings = 128
	return b


## A world at a place, its picture turned so that the middle looks towards `face`; air 0 is a moon.
func ball(what: String, at: Vector3, size: float, face: Vector3, air: float) -> ShaderMaterial:
	var look := shader(WORLD)
	var turn := Basis.looking_at(-face.normalized(), Vector3.UP)     # +z is the middle
	look.set_shader_parameter("colour", picture("Prologue.%s_c" % what, 2))
	look.set_shader_parameter("data", picture("Prologue.%s_d" % what, 2))
	look.set_shader_parameter("sun", turn.inverse() * SUN.normalized())
	if air > 0.0:
		look.set_shader_parameter("cover", picture("Prologue.%s_k" % what, 2))
		look.set_shader_parameter("fires", picture("Prologue.%s_w" % what, 2))
	look.set_shader_parameter("war", 0.0)                      # else there is nothing yet that could grow
	look.set_shader_parameter("air", air)
	var m := thing(round_ball(), look)
	m.transform = Transform3D(turn.scaled(Vector3.ONE * size), at)
	if air > 0.0:
		var sky := shader(AIR)
		sky.set_shader_parameter("sun", turn.inverse() * SUN.normalized())
		var a := thing(round_ball(), sky)
		a.transform = Transform3D(turn.scaled(Vector3.ONE * size * 1.06), at)
	return look


func picture(name_: String, times: int) -> Texture2D:
	return picture_of(main.content, name_, times)


static func picture_of(content: String, name_: String, times: int) -> Texture2D:
	return ImageTexture.create_from_image(Pictures.read(content.path_join("hd/%s.png" % name_), Pictures.SIDE[Pictures.fine] * times))


## What the windows of a ship show: a world with its middle at `world` (its length is the sine of half the angle it takes), a moon, and stars with the nebula round `gas`.
static func view(content: String, what: String, world_: Vector3, moon_: Vector3, light: Vector3, gas: Vector3) -> ShaderMaterial:
	var s := Shader.new()
	s.code = VIEW
	var m := ShaderMaterial.new()
	m.shader = s
	for p in [["colour", what + "_c"], ["data", what + "_d"], ["cover", what + "_k"], ["moon_colour", "Prologue.moon_c"], ["moon_data", "Prologue.moon_d"], ["nebula", "Prologue.nebula_c"]]:
		m.set_shader_parameter(p[0], picture_of(content, p[1], 2 if p[0] in ["colour", "data", "cover", "nebula"] else 1))
	m.set_shader_parameter("world", world_)
	m.set_shader_parameter("world_turn", turned(world_))
	m.set_shader_parameter("moon", moon_)
	m.set_shader_parameter("moon_turn", turned(moon_))
	m.set_shader_parameter("far_turn", turned(-gas))
	m.set_shader_parameter("sun", light.normalized())
	m.set_shader_parameter("wild", 0.4)
	m.set_shader_parameter("gas", 0.55)
	return m


## Turns a direction as the picture of what hangs at `at` is turned: its middle (+z) looks at us, up stays up, `lean` leans it over.
static func turned(at: Vector3, lean := 0.0) -> Basis:
	return Basis.looking_at(at.normalized(), Vector3.UP.rotated(at.normalized(), lean)).inverse()


func shader(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m


## None of the throne room's haze. What the hulls mirror is a small picture: the glow of the world below, the gas above, black between.
func heaven() -> Environment:
	var i := Image.create(64, 32, false, Image.FORMAT_RGBF)
	for y in 32:
		for x in 64:
			var up := 1.0 - (y + 0.5) / 16.0                         # 1 over us, -1 under us
			var c := Color(0.030, 0.022, 0.050).lerp(Color(0.055, 0.032, 0.020), x / 64.0) * (0.5 + 0.5 * maxf(up, 0.0))
			c += Color(0.34, 0.21, 0.15) * smoothstep(0.05, -0.55, up)
			i.set_pixel(x, y, c)
	var sky := Sky.new()
	var look := PanoramaSkyMaterial.new()
	look.panorama = ImageTexture.create_from_image(i)
	sky.sky_material = look
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.25
	e.ssao_enabled = true
	e.ssao_radius = 1.6
	e.ssao_intensity = 2.6
	e.ssao_light_affect = 0.25
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_hdr_threshold = 1.1
	return e

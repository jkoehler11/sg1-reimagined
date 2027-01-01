extends Node3D
## The Tel'tak under way, for the talks aboard it (talks.gd: TELTAK and AUTOPILOT). The ship is the one that stands in the shipyard of M12A; here the yard is
## taken away and something put round it that moves: a snowstorm, stars that go by, or the blue of a flight faster than light. The ship itself never moves.
## Also the general on the screen over the controls: he stands behind it, on a layer that only the camera of the screen sees, so that everybody looks the right way.
## Tests: SG1_MAP=TELTAK, as every talk (brief_test.gd).

const Space := preload("res://space.gd")
const SHIP := [4704, 19733, 6136]
const HIS := 1 << 17                                       # the layer of whoever is only on the screen
const GROUND := 44.0                                      # the snow under the ship (metres)
const SKY := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform float storm = 0.0;
uniform float fast = 0.0;                                  // 0: stars, 1: faster than light
uniform float speed = 0.0;                                 // how long the stars are drawn out
uniform float way = 0.0;                                   // how far the ship has come; ahead is -x
uniform float clock = 0.0;
uniform float bright = 0.0;                                // the moment of the jump
uniform vec3 world = vec3(0.0);                            // where a world is; the length is how much of the view it takes (the sine of half its angle)
uniform mat3 turn;                                         // how that world is turned
uniform mat3 far_turn;
uniform vec3 sun = vec3(0.4055, 0.5069, 0.7604);
uniform float ice = 0.0;                                   // that world: 0 the Earth, 1 all snow
varying vec3 dir;
""" + Space.MAP + Space.NOISE + Space.GROUND + Space.GLOW + Space.FAR + Space.GLOBE + """
void vertex() { dir = VERTEX; }
vec3 rnd(vec3 p) { p = fract(p * vec3(443.897, 441.423, 437.195)); p += dot(p, p.yzx + 19.19); return fract((p.xxy + p.yxx) * p.zyx); }
// stars that go by, on a tube round the ship
float passing(vec3 e, float many, float close, float seed) {
	float across = max(length(e.yz), 0.03);
	float deep = -e.x / across;
	float a = (atan(e.z, e.y) / 6.2831853 + 0.5) * many, d = (deep + way) * close;
	vec3 r = rnd(vec3(mod(floor(a), many) * 0.13 + seed, floor(d) * 0.017, seed * 1.7));
	vec2 q = vec2(fract(a) - 0.25 - 0.5 * r.x, fract(d) - 0.3 - 0.4 * r.y) * vec2(6.2831853 / many, 1.0 / close);
	float off = length(vec2(deep, 1.0));
	float size = 0.0021 * off;
	return smoothstep(size, 0.0, abs(q.x)) * smoothstep(size * off + speed, speed * 0.3, abs(q.y)) * step(0.55, r.z) * smoothstep(9.0, 1.4, off);
}
vec3 tunnel(vec3 e) {
	float across = max(length(e.yz), 0.002);
	float deep = -e.x / across;
	vec2 round_ = e.yz / across;
	float puffs = f(vec3(round_ * 2.6, deep * 0.42 + way * 0.55), 4) * 0.65 + f(vec3(round_ * 6.0 + 9.0, deep * 0.30 + way * 0.8), 3) * 0.35;
	float lines = n(vec3(round_ * 24.0, deep * 0.09 + way * 0.5)) * n(vec3(round_ * 61.0, deep * 0.14 + way * 0.8));
	vec3 c = mix(vec3(0.004, 0.016, 0.075), vec3(0.05, 0.24, 0.85), smoothstep(0.32, 0.72, puffs));
	c += vec3(0.42, 0.72, 1.15) * smoothstep(0.52, 0.86, puffs) * 0.9;
	c += vec3(0.5, 0.8, 1.2) * pow(lines, 2.6) * 3.2;
	c = mix(c, vec3(0.62, 0.86, 1.25) * 1.7, smoothstep(2.6, 15.0, deep));      // the light it goes towards
	return c * mix(1.0, 0.35, smoothstep(1.0, 9.0, -deep));
}
vec3 clouds(vec3 e) {
	vec2 p = e.xz / (abs(e.y) + 0.30);
	float c = f(vec3(p * 1.5 + vec2(clock * 0.22, clock * 0.05), clock * 0.04), 5);
	vec3 grey = mix(vec3(0.17, 0.20, 0.25), vec3(0.50, 0.55, 0.61), smoothstep(0.25, 0.72, c));
	return mix(vec3(0.36, 0.40, 0.455), grey, smoothstep(0.02, 0.45, abs(e.y)));
}
void fragment() {
	vec3 e = normalize(dir), c;
	if (storm > 0.999) c = clouds(e);
	else {
		c = vec3(0.0);
		if (fast < 0.999) {
			vec4 g = globe(colour, data, cover, e, world, turn, sun, 1.0, ice);
			c = far_of(far_turn * e) * 0.6 * (1.0 - fast);
			c += vec3(0.85, 0.92, 1.0) * (passing(e, 46.0, 0.9, 0.31) + passing(e, 83.0, 0.55, 0.77) * 0.7) * (1.0 + 3.0 * speed);
			c = c * (1.0 - g.a) + g.rgb;
		}
		if (fast > 0.001) c = mix(c, tunnel(e), fast);
		c = mix(c, clouds(e), storm);
	}
	ALBEDO = c + vec3(0.65, 0.85, 1.2) * bright * 6.0 * exp(-3.0 * bright * (1.0 + e.x));
}"""
const SNOW := """shader_type spatial;
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bump : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
""" + Space.NOISE + """
float high(vec2 p) { return n(vec3(p * 0.11, 0.0)) * 1.5 + n(vec3(p * 0.34, 3.0)) * 0.35 - 0.9; }
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float still = smoothstep(4.0, 12.0, length(at.xz - vec2(25.0, 197.3)));      // level where somebody stands
	VERTEX.y += high(at.xz) * still;
	NORMAL = normalize(vec3(high(at.xz) - high(at.xz + vec2(0.5, 0.0)), 0.5, high(at.xz) - high(at.xz + vec2(0.0, 0.5))) * vec3(still, 1.0, still));
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec3 c = mix(texture(colour, at.xz * 0.31).rgb, texture(colour, at.zx * 0.083 + 0.4).rgb, 0.5);
	ALBEDO = clamp(mix(vec3(dot(c, vec3(0.33))), c, 0.25) * 1.5, 0.0, 0.92);      // the picture is bluer than snow under clouds
	NORMAL_MAP = mix(texture(bump, at.xz * 0.31).rgb, texture(bump, at.zx * 0.083 + 0.4).rgb, 0.4);
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 0.85;
	SPECULAR = 0.35;
}"""
const SCREEN := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D seen : source_color, filter_linear;
uniform float open = 0.0;                                  // first a line, then the whole picture
uniform float clock = 0.0;
float h1(float x) { return fract(sin(x * 91.17) * 4375.85); }
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float tall = smoothstep(0.25, 1.0, open), wide = smoothstep(0.0, 0.35, open);
	if (abs(q.y) > max(tall, 0.012) || abs(q.x) > wide) discard;
	float tear = step(0.985, h1(floor(UV.y * 40.0) + floor(clock * 9.0))) * 0.012 * (1.6 - open);
	vec3 c = texture(seen, vec2(UV.x + tear, (q.y / max(tall, 0.02)) * 0.5 + 0.5)).rgb;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(0.72, 0.92, 1.15), 0.12) * 1.25;
	c *= 0.93 + 0.07 * sin(UV.y * 860.0);
	c *= 0.97 + 0.03 * h1(floor(clock * 24.0));
	vec2 b = 1.0 - abs(q);
	float edge = exp(-min(b.x * 1.78, b.y) * 46.0);
	c += vec3(0.35, 0.72, 1.0) * (edge * 1.6 + (1.0 - tall) * 1.4);
	ALBEDO = c;
}"""
# Where the camera is, where it looks, how wide, and how it moves (metres a second): all in the original's centimetres.
const OUT := {
	"out_up": [[1900, 21300, 5300], [4700, 19733, 6250], 46.0, [-60, 0, -190]],
	"out_front": [[-900, 20900, 6350], [4300, 19733, 6200], 34.0, [170, -20, 20]],
	"out_jump": [[8600, 21400, 7000], [2600, 19400, 6150], 46.0, [90, 0, 10]],
	"out_side": [[3700, 23600, 6500], [4500, 19733, 6200], 48.0, [150, -60, 0]],
	"out_behind": [[9300, 20050, 7050], [3000, 19733, 6200], 50.0, [-130, -30, -30]],
	"out_nose": [[1250, 18900, 5900], [4300, 19733, 6260], 52.0, [-20, 150, 10]],
	"out_earth": [[8500, 17900, 7000], [1200, 19300, 6250], 50.0, [-160, 20, -20]],
}

var talks: Node                                            # talks.gd
var main: Node3D
var ball: MeshInstance3D
var look: ShaderMaterial
var worlds := []                                           # colour, slopes and clouds of each (near_world)
var sun := DirectionalLight3D.new()
var glow := OmniLight3D.new()                              # what comes in by the front window
var lamps: Array[OmniLight3D] = []
var snow: Node3D
var flakes: GPUParticles3D
var env: Environment
var speed := 0.0                                           # of what goes by
var weather := "space"
var outside := false
var count := Label.new()
var hum: AudioStreamPlayer
var view: SubViewport
var screen: MeshInstance3D
var his := Node3D.new()                                    # what is round the general


## Takes the yard away. The talks may come here twice: the second time everything is there.
func begin() -> void:
	main = talks.main
	var middle: Vector3 = main.place(SHIP)
	for v in main.find_children("*", "GeometryInstance3D", true, false):
		if main.player.is_ancestor_of(v) or is_ancestor_of(v):
			continue
		if not (v.name.contains("StaticMeshActor101") or v.get_parent().name.contains("StaticMeshActor101")):
			v.hide()
	for l in main.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D or l.global_position.distance_to(middle) > 12.0 and not main.player.is_ancestor_of(l) and l != talks.key:
			l.hide()
	for e in main.find_children("*", "WorldEnvironment", true, false):
		env = e.environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK
		env.volumetric_fog_enabled = false
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.fog_sky_affect = 0.0
		env.fog_aerial_perspective = 0.0
		env.fog_sun_scatter = 0.0
		env.fog_light_color = Color(0.36, 0.40, 0.455).linear_to_srgb()
		env.fog_light_energy = 1.0
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_height_density = 0.0
		env.fog_density = 0.021
	var glass := StandardMaterial3D.new()                     # the yard's windows are not made to look out of
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.02, 0.03, 0.04, 0.10)
	glass.roughness = 0.06
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	for g in ship():
		for i in g.mesh.get_surface_count():
			if "window" in g.mesh.surface_get_name(i).to_lower():      # the name is only on the shape
				g.set_surface_override_material(i, glass)
	look = shader(SKY)
	look.set_shader_parameter("nebula", Space.picture_of(main.content, "Prologue.nebula_c", 1))
	look.set_shader_parameter("far_turn", Space.turned(Vector3(-0.3, -0.75, -0.6)))
	for w in ["Prologue.planet", "Prologue.earth"]:
		worlds.append([Space.picture_of(main.content, w + "_c", 2), Space.picture_of(main.content, w + "_d", 2), Space.picture_of(main.content, w + "_k", 2)])
	var round_ := SphereMesh.new()
	round_.radius = 380.0
	round_.height = 760.0
	ball = MeshInstance3D.new()
	ball.mesh = round_
	ball.material_override = look
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	for at in [[3800, 19733, 6310], [4100, 19560, 6320], [4100, 19900, 6320], [4450, 19733, 6310]]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.87, 0.70)
		lamp.light_energy = 1.6
		lamp.omni_range = 6.0
		lamp.shadow_enabled = at[0] == 3800
		lamp.light_cull_mask &= ~HIS
		add_child(lamp)
		lamp.global_position = main.place(at)
		lamps.append(lamp)
	glow.omni_range = 9.0
	glow.shadow_enabled = true                                # else it shines through heads, and is seen in open mouths
	glow.light_cull_mask &= ~HIS
	add_child(glow)
	glow.global_position = main.place([3390, 19733, 6230])
	sun.shadow_enabled = true
	sun.light_angular_distance = 0.5
	sun.directional_shadow_max_distance = 160.0
	sun.light_cull_mask &= ~HIS
	add_child(sun)
	hatch()
	solid(main.place([3850, 19733, 6016]) + Vector3.DOWN * 0.5, Vector3(15, 1, 11))
	var above := CanvasLayer.new()
	above.layer = 50
	add_child(above)
	count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	count.offset_top = -190.0
	count.offset_bottom = -110.0
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.add_theme_font_override("font", talks.spaced(10, 300))
	count.add_theme_font_size_override("font_size", 52)
	count.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	count.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	count.modulate.a = 0.0
	above.add_child(count)
	talks.camera.cull_mask &= ~HIS
	await get_tree().process_frame


func ship() -> Array:
	var all := []
	for v in main.find_children("*StaticMeshActor101*", "", true, false):
		for g in ([v] if v is MeshInstance3D else []) + v.find_children("*", "MeshInstance3D", true, false):
			if not g in all:
				all.append(g)
	return all


## The hold stands open in the yard. In flight a ramp closes it: a plate with ribs, as wide as the opening is at each height.
func hatch() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)                                    # flat plates
	var rows := [[58.05, 4.95], [58.7, 5.15], [59.4, 5.42], [60.9, 5.24], [62.3, 5.02], [63.0, 4.5], [63.8, 3.7]]
	var put := func(y: float, z: float, out_: float) -> void:
		var x := 62.72 - (y - 58.2) * 0.643
		s.set_uv(Vector2(0.80 + z * 0.018, 0.10 + (y - 58.0) * 0.022))      # a part of the picture that is only plain hull
		s.add_vertex(Vector3(x + out_ * 0.84, y + out_ * 0.54, 197.33 + z))
	var plate := func(a: Array, b: Array, from_: float, to_: float, out_: float) -> void:      # between two heights, a share of the width
		for q in [[a, from_], [b, to_], [a, to_], [a, from_], [b, from_], [b, to_], [a, from_], [a, to_], [b, to_], [a, from_], [b, to_], [b, from_]]:      # from both sides
			put.call(q[0][0], q[0][1] * q[1], out_)
	for i in rows.size() - 1:
		plate.call(rows[i], rows[i + 1], -1.0, 1.0, 0.0)
	var at := func(y: float) -> Array:
		for i in rows.size() - 1:
			if y <= rows[i + 1][0]:
				return [y, lerpf(rows[i][1], rows[i + 1][1], (y - rows[i][0]) / (rows[i + 1][0] - rows[i][0]))]
		return rows[-1]
	for y in [58.35, 60.0, 61.6, 63.2]:                       # ribs, and fields between them that lie a little higher
		plate.call(at.call(y), at.call(y + 0.28), -0.97, 0.97, 0.22)
	for y in [[58.85, 59.85], [60.45, 61.45], [62.05, 63.05]]:
		for x in [[-0.90, -0.36], [-0.30, 0.30], [0.36, 0.90]]:
			plate.call(at.call(y[0]), at.call(y[1]), x[0], x[1], 0.10)
	s.generate_normals()
	s.generate_tangents()
	var m := MeshInstance3D.new()
	m.mesh = s.commit()
	for g in ship():
		for i in g.mesh.get_surface_count():
			var hull := g.get_active_material(i) as ShaderMaterial
			if hull and "ext2" in g.mesh.surface_get_name(i):
				var plain := StandardMaterial3D.new()                 # darker than the hull: the sun shines straight on it
				plain.albedo_texture = hull.get_shader_parameter("picture")
				plain.albedo_color = Color(0.42, 0.42, 0.43)
				plain.normal_enabled = true
				plain.normal_texture = hull.get_shader_parameter("bumps")
				plain.roughness = 0.62
				plain.metallic = 0.35
				m.material_override = plain
	add_child(m)


func solid(at: Vector3, size: Vector3) -> void:
	var floor_ := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	floor_.collision_layer |= HIS
	floor_.add_child(shape)
	add_child(floor_)
	floor_.global_position = at


func shader(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m


## What is round the ship from now on: "storm", "space" or "fast".
func go(what: String) -> void:
	weather = what
	look.set_shader_parameter("storm", 1.0 if what == "storm" else 0.0)
	look.set_shader_parameter("fast", 1.0 if what == "fast" else 0.0)
	look.set_shader_parameter("world", Vector3.ZERO)
	look.set_shader_parameter("speed", 0.0)
	speed = {"storm": 0.0, "space": 0.35, "fast": 7.0}[what]
	if what == "storm" and not snow:
		make_snow()
	if snow:
		snow.visible = what == "storm"
		flakes.emitting = what == "storm"
	light(outside)


func light(out: bool) -> void:
	outside = out
	var kind := weather
	env.fog_enabled = kind == "storm" and out
	env.ambient_light_color = {"storm": Color(0.84, 0.87, 0.90), "space": Color(0.40, 0.48, 0.62), "fast": Color(0.42, 0.62, 1.0)}[kind] if out else Color(0.85, 0.75, 0.6)
	env.ambient_light_energy = {"storm": 0.85, "space": 0.16, "fast": 0.55}[kind] if out else 0.35
	sun.visible = out
	sun.light_color = {"storm": Color(0.80, 0.88, 1.0), "space": Color(1.0, 0.95, 0.88), "fast": Color(0.70, 0.85, 1.0)}[kind]
	sun.light_energy = {"storm": 0.55, "space": 1.7, "fast": 1.5}[kind]
	sun.look_at_from_position(Vector3.ZERO, -Vector3(0.35, 0.72, 0.60) if kind != "fast" else Vector3(0.9, -0.35, -0.25))
	glow.visible = not out
	glow.light_color = {"storm": Color(0.72, 0.82, 1.0), "space": Color(0.6, 0.75, 1.0), "fast": Color(0.30, 0.60, 1.0)}[kind]
	glow.light_energy = {"storm": 1.6, "space": 0.25, "fast": 2.6}[kind]
	for l in lamps:
		l.visible = not out


func _process(delta: float) -> void:
	if not look or get_tree().paused:
		return
	var eye := get_viewport().get_camera_3d()
	if eye:
		ball.global_position = eye.global_position
		if flakes:
			flakes.global_position = eye.global_position + Vector3(-6, 4, 0)
	look.set_shader_parameter("way", fposmod(look.get_shader_parameter("way") + speed * delta if look.get_shader_parameter("way") != null else 0.0, 4000.0))
	var clock := Time.get_ticks_msec() / 1000.0
	look.set_shader_parameter("clock", clock)
	if weather == "fast":                                      # its light is never still
		var beat := 0.75 + 0.35 * sin(clock * 5.1) * sin(clock * 3.3) + 0.15 * sin(clock * 13.0)
		glow.light_energy = 2.6 * beat
		sun.light_energy = 1.5 * beat
	if screen:
		screen.material_override.set_shader_parameter("clock", clock)
	var out: bool = talks.shot.begins_with("out_") or talks.level < 5000.0
	if out != outside:
		light(out)
		sound(out)
		if flakes:
			flakes.visible = out


## The ship's hum: from inside or from outside.
func sound(out: bool) -> void:
	if is_instance_valid(hum):
		var old := hum
		var t := old.create_tween()
		t.tween_property(old, "volume_db", -60.0, 0.5)
		t.tween_callback(old.queue_free)
	var name_ := "teltakidle" if out else "teltak_interior1"
	if not main.sound_named(name_):
		return
	hum = AudioStreamPlayer.new()
	var round_: AudioStreamWAV = main.sound_named(name_).duplicate()
	round_.loop_mode = AudioStreamWAV.LOOP_FORWARD
	round_.loop_end = int(round_.get_length() * round_.mix_rate)
	hum.stream = round_
	hum.bus = "Effects"
	hum.volume_db = -40.0
	add_child(hum)
	hum.play()
	hum.create_tween().tween_property(hum, "volume_db", (-9.0 if out else -15.0) + main.evened(name_), 0.6)


func once(name_: String, loud: float, pitch := 1.0) -> void:
	if not main.sound_named(name_):
		return
	var s := AudioStreamPlayer.new()
	s.stream = main.sound_named(name_)
	s.volume_db = loud + main.evened(name_)
	s.pitch_scale = pitch
	s.bus = "Effects"
	add_child(s)
	s.finished.connect(s.queue_free)
	s.play()


# ---- the storm

func make_snow() -> void:
	snow = Node3D.new()
	add_child(snow)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(420, 420)
	plane.subdivide_width = 260
	plane.subdivide_depth = 260
	ground.mesh = plane
	ground.material_override = shader(SNOW)
	for p in [["colour", "M04Tex.utx.m04_SNOW_fresh_c"], ["bump", "M04Tex.utx.m04_SNOW_fresh_n"]]:
		var i: Image = Space.Pictures.read(main.content.path_join("hd/%s.png" % p[1]), 1024)
		ground.material_override.set_shader_parameter(p[0], ImageTexture.create_from_image(i))
	snow.add_child(ground)
	ground.global_position = Vector3(40, GROUND, 197)
	solid(Vector3(26, GROUND - 0.5, 197.3), Vector3(24, 1, 24))
	flakes = GPUParticles3D.new()
	flakes.amount = 7000
	flakes.lifetime = 3.2
	flakes.preprocess = 3.0
	flakes.visibility_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	how.emission_box_extents = Vector3(22, 9, 20)
	how.direction = Vector3(1.0, -0.32, 0.25)
	how.spread = 9.0
	how.initial_velocity_min = 5.5
	how.initial_velocity_max = 9.0
	how.gravity = Vector3(0, -0.6, 0)
	how.turbulence_enabled = true
	how.turbulence_noise_strength = 1.4
	how.turbulence_noise_scale = 5.0
	how.scale_min = 0.4
	how.scale_max = 1.3
	flakes.process_material = how
	var one := QuadMesh.new()
	one.size = Vector2(0.055, 0.055)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	white.billboard_keep_scale = true
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.albedo_color = Color(0.97, 0.98, 1.0, 0.95)
	white.albedo_texture = dot()
	one.material = white
	flakes.draw_pass_1 = one
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.add_child(flakes)
	for side in [-2.2, 2.2]:                                   # it looks for them with its lights
		var l := SpotLight3D.new()
		l.light_color = Color(1.0, 0.93, 0.80)
		l.light_energy = 9.0
		l.spot_range = 34.0
		l.spot_angle = 24.0
		l.shadow_enabled = side < 0.0
		snow.add_child(l)
		l.look_at_from_position(Vector3(33.0, 57.6, 197.33 + side), Vector3(25.5, GROUND, 197.33 + side * 0.6))
		for size in [[0.5, 5.0], [3.4, 0.8]]:                    # the lamp and its glare
			var q := QuadMesh.new()
			q.size = Vector2.ONE * size[0]
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.disable_fog = true
			m.albedo_texture = dot()
			m.albedo_color = Color(1.0, 0.94, 0.82) * size[1]
			q.material = m
			var s := MeshInstance3D.new()
			s.mesh = q
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			snow.add_child(s)
			s.global_position = Vector3(32.4, 57.35, 197.33 + side)


## A soft round spot.
func dot() -> Texture2D:
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.45, 1.0])
	g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0)])
	g.width = 64
	g.height = 64
	return g


# ---- what is seen from outside

func seen(name_: String) -> void:
	talks.views[name_] = OUT[name_]
	talks.show_(name_)
	talks.views.erase(name_)                                  # or the talk would take it for a view of the cabin


func value(name_: String, from_: float, to_: float, time: float) -> void:
	var t := create_tween()
	t.tween_method(func(v: float): look.set_shader_parameter(name_, v), from_, to_, time)


## Up out of the snow.
func lifts_off() -> void:
	if talks.mission.skip:
		return
	seen("out_up")
	once("teltakstart2", -6.0)
	flakes.emitting = true
	await talks.mission.pause(2.6)
	go("space")
	near_world(0, Vector3(0.45, -0.86, 0.22).normalized() * 0.80)
	seen("out_front")
	await talks.mission.pause(3.4)


## Faster than light, and the days that go by.
func days() -> void:
	if talks.mission.skip:
		return
	go("space")
	seen("out_jump")
	once("teltakstart2", -4.0, 1.15)
	await talks.mission.pause(1.5)
	value("speed", 0.0, 2.4, 0.9)
	var t := create_tween()
	t.tween_property(self, "speed", 16.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUART)
	await talks.mission.pause(0.85)
	once("teltak_flyby2", -3.0, 0.8)
	value("bright", 0.0, 1.0, 0.12)
	await talks.mission.pause(0.13)
	t.kill()
	go("fast")
	value("bright", 1.0, 0.0, 0.8)
	var day := 1
	for part in [["out_jump", 2.0, 1], ["out_side", 3.4, 2], ["out_nose", 3.2, 2], ["out_behind", 3.4, 2]]:
		if talks.mission.skip:
			break
		seen(part[0])
		for i in part[2]:
			tell("DAY %d" % day)
			day += 1
			await talks.mission.pause(part[1] / part[2])
	count.modulate.a = 0.0
	look.set_shader_parameter("bright", 0.0)


func tell(words: String) -> void:
	if talks.mission.skip:
		return
	count.text = words
	count.modulate.a = 0.0
	create_tween().tween_property(count, "modulate:a", 1.0, 0.25)


## A world outside, 0: the one of snow, 1: the Earth. `at` is where; its length is the sine of half the angle it takes.
func near_world(which: int, at: Vector3) -> void:
	look.set_shader_parameter("colour", worlds[which][0])
	look.set_shader_parameter("data", worlds[which][1])
	look.set_shader_parameter("cover", worlds[which][2])
	look.set_shader_parameter("ice", 1.0 - which)
	look.set_shader_parameter("wild", 1.0 if which == 0 else 0.4)
	look.set_shader_parameter("turn", Space.turned(at))
	look.set_shader_parameter("world", at)


## Out of it again, with the Earth ahead.
func arrives() -> void:
	if talks.mission.skip:
		return
	seen("out_behind")
	await talks.mission.pause(1.4)
	once("teltak_flyby1", -4.0, 0.8)
	value("bright", 0.0, 1.0, 0.12)
	await talks.mission.pause(0.13)
	go("space")
	near_world(1, Vector3(-0.93, -0.30, -0.16).normalized() * 0.42)
	value("bright", 1.0, 0.0, 0.9)
	value("speed", 1.2, 0.0, 0.7)
	seen("out_earth")
	var t := create_tween()
	t.tween_method(func(v: float): look.set_shader_parameter("world", Vector3(-0.93, -0.30, -0.16).normalized() * v), 0.42, 0.50, 5.5)
	await talks.mission.pause(1.0)
	tell("EARTH")
	await talks.mission.pause(3.8)


# ---- the general on the screen

const PLACE := Vector3(34.55, 62.06, 197.33)               # of the screen, over the controls
const WIDE := Vector2(2.05, 1.153)

## Somebody calls: he stands behind the screen and looks out of it.
func calls_in(who: String, file: String) -> void:
	if talks.mission.skip:
		return
	var p: Node3D = talks.member(who, file, "")
	talks.cast_.append(who)
	p.script_of = "briefing"
	p.alertness = 0
	p.put(Vector3(PLACE.x - 2.3, 60.16, PLACE.z))
	p.collision_layer = 0
	p.collision_mask = HIS                                    # he stands in the nose of the ship, whose walls are nothing to him
	talks.towards(p, main.player.global_position + Vector3.UP * 1.6)
	view = SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var eye := Camera3D.new()
	eye.cull_mask = HIS
	eye.fov = 21.0
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.035, 0.04)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.82, 0.95)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR             # the picture goes through the tone mapping of the cabin as well
	eye.environment = e
	view.add_child(eye)
	eye.current = true
	add_child(his)
	room()
	for i in 3:
		await get_tree().physics_frame
	for m in p.find_children("*", "GeometryInstance3D", true, false):
		m.layers = HIS
	var head: Vector3 = talks.head_of(p)
	eye.look_at_from_position(head + Vector3(1.75, 0.0, 0.12), head + Vector3(0, -0.07, 0), Vector3.UP)
	p.look_point = eye.global_position
	screen = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = WIDE
	screen.mesh = q
	screen.material_override = shader(SCREEN)
	screen.material_override.set_shader_parameter("seen", view.get_texture())
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	screen.global_transform = Transform3D(Basis(Vector3.UP, PI / 2).rotated(Vector3.BACK, 0.06), PLACE)
	once("tut_beep2", -12.0)
	var t := create_tween()
	t.tween_method(func(v: float): screen.material_override.set_shader_parameter("open", v), 0.0, 1.0, 0.9)
	var shine := OmniLight3D.new()
	shine.light_color = Color(0.62, 0.80, 1.0)
	shine.light_energy = 0.9
	shine.omni_range = 4.5
	shine.light_cull_mask &= ~HIS
	screen.add_child(shine)
	shine.position = Vector3(0, 0, 0.5)


## Something like his office behind him: a wall of the base, out of focus, and a lamp from the side.
func room() -> void:
	var wall := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 3.4)
	wall.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plate: String = main.content.path_join("flight/office.jpg")
	if FileAccess.file_exists(plate):
		m.albedo_texture = ImageTexture.create_from_image(Image.load_from_file(plate))
	else:
		m.albedo_color = Color(0.16, 0.17, 0.18)
	wall.material_override = m
	wall.layers = HIS
	his.add_child(wall)
	wall.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(PLACE.x - 5.2, 61.75, PLACE.z))
	for l in [[Vector3(-0.9, 2.15, 1.0), Color(1.0, 0.94, 0.86), 3.0], [Vector3(-0.7, 1.75, -1.2), Color(0.80, 0.88, 1.0), 1.5], [Vector3(-3.1, 2.3, -0.9), Color(0.85, 0.92, 1.0), 2.0]]:
		var lamp := OmniLight3D.new()
		lamp.light_color = l[1]
		lamp.light_energy = l[2]
		lamp.omni_range = 5.0
		lamp.light_specular = 0.12 if l[0].x < -2.3 else 0.5      # the one behind him drew glassy streaks beside his nose
		lamp.shadow_enabled = l[2] > 3.0
		lamp.light_cull_mask = HIS
		lamp.layers = HIS                                     # a camera sees only the lamps of its own layers
		lamp.shadow_caster_mask = HIS
		his.add_child(lamp)
		lamp.global_position = Vector3(PLACE.x, 60.16, PLACE.z) + l[0]


func hangs_up() -> void:
	if not screen:
		return
	var t := create_tween()
	t.tween_method(func(v: float): screen.material_override.set_shader_parameter("open", v), 1.0, 0.0, 0.5)
	t.tween_callback(screen.hide)
	once("tut_beep1", -14.0)
	await talks.mission.pause(0.7)

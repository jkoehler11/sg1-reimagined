extends Node3D
## The Stargate: body and symbol ring come with the map; here are the chevrons, the iris, the water and the burst.
## The original's water is a surface it computes and its burst is particles; both are made anew here.

var main: Node3D
var tag := ""
var iris_tag := ""
var opened := false
var closed_iris := false
var covered := false                                      # the iris is shut, so that the water is not drawn
var moved: Tween
var water := MeshInstance3D.new()
var skin: ShaderMaterial
var veil: ShaderMaterial
var act: Tween
var running := 0.0                                        # how fast the water runs along the column
var flow := 0.0
var glow := OmniLight3D.new()
var iris: Node3D
var moves: AnimationPlayer
const RADIUS := 3.75
var chevrons := []                                        # each its material, its lamp and whether it is lit
const ORDER := [1, 2, 3, 6, 7, 8, 0]
const CLAMP := 0.3                                        # metres; the original's 0.15 to 0.19 cannot be seen from the desks
var symbols: Node3D                                       # the ring that turns
var bones: Skeleton3D
var dialling := 0
var turned := Quaternion()                                # how the ring stood at first
var to_dial := 3.0
const DIAL := 30.1                                        # seconds for all seven chevrons; the series takes about twice as long
const LONGER := DIAL - 11.6                               # so much later than in the original the menu opens the gate
var busy := 0.0                                           # seconds until there is nothing more to see that a cut would spoil
## One skin of water from the rim to the middle. Flat it is the puddle; drawn out along the gate's axis it is the burst, so nothing has to be swapped while it goes out and comes back. In the series the burst is filmed water: a column of
## foam that boils, with streaks along its way, not a glow.
const SURFACE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_prepass_alpha;
uniform sampler2D picture : source_color, repeat_enable, filter_linear_mipmap;
uniform float formed = 0.0;      // from the rim to the middle
uniform float gone = 0.0;        // and torn open again when the gate shuts
uniform float reach = 0.0;       // metres; below nothing it goes through to the back
uniform float boil = 0.0;
uniform float ripple = 0.15;
uniform float flash = 0.0;
uniform float thin = 0.0;        // falling back it runs out into a ragged point
uniform float shell = 0.0;       // the same once more, a little wider: the spray that hangs about it
uniform float flow = 0.0;        // how far the water has run along the column
const float R = 3.75;
varying vec3 place;              // angle as a circle, and the way from the rim to the tip
varying float out_;
varying vec3 skin;
varying float proud;             // how far it stands out here, for the shade in the hollows

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x), f = fract(x);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float layers(vec3 p, int n) {
	float a = 0.5, v = 0.0;
	for (int i = 0; i < n; i++) { v += a * noise(p); p = p * 2.03 + vec3(3.1, 1.7, 5.3); a *= 0.5; }
	return v;
}
// creases like those of water that is thrown: a noise that is pushed about by another
float folds(vec3 p) {
	vec3 w = vec3(layers(p * 0.8, 2), layers(p * 0.8 + 5.2, 2), layers(p * 0.8 + 9.7, 2));
	vec3 q = p * 1.25 + w * 3.4;
	float ridge = 1.0 - abs(noise(q) * 2.0 - 1.0);
	return ridge * 0.5 + layers(q * 2.1, 4) * 0.62;
}
vec3 water(vec2 uv, out float up) {
	float a = uv.x * TAU;
	float rho = 1.0 - uv.y;                                      // 1 at the rim, 0 in the middle
	vec2 c = vec2(cos(a), sin(a));
	float s = clamp((0.86 - rho) / 0.86, 0.0, 1.0);              // the outermost ring stays a flat horizon
	float w = smoothstep(0.0, 1.6, abs(reach));
	float back = step(reach, 0.0);
	float column = mix(0.5, 0.57, smoothstep(0.0, 0.55, s)) + 0.3 * exp(-s * 16.0);      // about half as wide as the gate, blunt at the end
	column *= sqrt(max(1.0 - pow(s, mix(5.0, 1.6, thin)), 0.0)) * (1.0 - 0.35 * thin * s);
	float funnel = 0.86 * pow(max(1.0 - s, 0.0), 1.7);
	float r = mix(rho, rho > 0.86 ? rho : mix(column, funnel, back), w);
	float x = reach * (back > 0.5 ? pow(s, 1.5) : s);
	float turn = back * w * s * 5.0;                             // the funnel twists
	c = vec2(c.x * cos(turn) - c.y * sin(turn), c.x * sin(turn) + c.y * cos(turn));
	vec3 at = vec3(c.x * r * R, x - flow * 0.55, c.y * r * R);     // boils where it is, not along its own seams, or the tip becomes a star
	float lumps = layers(at * vec3(0.55, 0.42, 0.55) + TIME * 0.35, 3) - 0.44;
	float fine = layers(at * vec3(1.9, 1.35, 1.9) + 7.0, 4) - 0.47;
	float b = boil * smoothstep(0.02, 0.3, s) * w;
	float side = 1.0 - smoothstep(0.72, 1.0, s);
	r = max(r + (lumps * 0.62 + fine * 0.2) * b * side * mix(1.0, 0.35, back) + shell * 0.055 * b * side, 0.0);
	up = lumps + fine * 0.8;
	x += (lumps * (1.5 + 2.2 * thin) + fine * 0.5 + shell * 0.2) * b * smoothstep(0.3, 0.95, s) * sign(reach);
	x += ripple * (1.0 - w) * (0.16 * sin(rho * 17.0 - TIME * 6.5) * (1.0 - rho * 0.8) + 0.22 * (noise(vec3(c * rho * 5.0, TIME * 1.6)) - 0.5)) * (1.0 - smoothstep(0.85, 1.0, rho));
	float bend = (1.0 - back) * w * s * s * clamp(reach / 8.0, 0.0, 1.0);      // it rises and swings aside: from straight ahead one sees the column behind the head
	return vec3(c.x * r * R - 0.35 * bend, x, c.y * r * R + 0.3 * bend);
}
void vertex() {
	float none;
	float up;
	vec3 p = water(UV, up);
	proud = up;
	vec2 e = vec2(1.0 / 256.0, 1.0 / 200.0);
	vec3 du = water(UV + vec2(e.x, 0.0), none) - water(UV - vec2(e.x, 0.0), none);
	vec3 dv = water(vec2(UV.x, min(UV.y + e.y, 0.999)), none) - water(vec2(UV.x, max(UV.y - e.y, 0.0)), none);
	vec3 n = cross(du, dv);
	NORMAL = length(n) > 1e-7 ? normalize(n) : vec3(0.0, 1.0, 0.0);
	VERTEX = p;
	skin = p;
	out_ = smoothstep(0.0, 1.6, abs(reach)) * (1.0 - smoothstep(0.7, 0.86, 1.0 - UV.y));
	place = vec3(cos(UV.x * TAU), sin(UV.x * TAU), clamp((UV.y - 0.14) / 0.86, 0.0, 1.0));
}
void fragment() {
	if (out_ > 0.4 && reach > 1.6 && !FRONT_FACING) { discard; }      // the far side of the column
	float rho = 1.0 - UV.y;
	vec2 p = skin.xz / R;
	// the puddle
	float wave = sin(rho * 24.0 - TIME * 3.4) * 0.012 * (1.0 + ripple * 4.0);
	vec2 at = p * 0.55 + normalize(p + 0.0001) * wave + NORMAL.xy * 0.05;
	vec3 a = texture(picture, at + vec2(TIME * 0.021, TIME * 0.013)).rgb;
	vec3 b = texture(picture, at * 1.7 - vec2(TIME * 0.017, -TIME * 0.023)).rgb;
	vec3 still = pow((a + b) * 0.5, vec3(1.35)) * vec3(0.55, 0.95, 1.15);
	float rim = smoothstep(0.72, 1.0, rho);
	still = still * (1.0 + 0.8 * rim) + vec3(0.02, 0.07, 0.12) * rim;
	float grey = dot(still, vec3(0.3, 0.5, 0.2));
	still = mix(still, vec3(0.72, 0.86, 1.08) * grey * 1.25, 0.32 + 0.4 * clamp(ripple * 0.4, 0.0, 1.0));      // silvery while it is still stirred up
	// the column: grey-blue water, creased and glinting, darker and softer towards the gate
	vec3 burst = vec3(0.0);
	float foam = 0.5;
	float facing = 1.0;
	if (shell > 0.0) {
		facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
		foam = layers((vec3(skin.x, skin.y - flow * 0.55, skin.z) * 1.7 + vec3(0.0, TIME * 0.5, 0.0)) * 5.0, 3);
	} else if (out_ > 0.01) {
		vec3 q = vec3(skin.x, skin.y - flow * 0.55, skin.z) * 1.7 + vec3(0.0, TIME * 0.5, 0.0);
		float h = folds(q);
		vec3 rough = vec3(folds(q + vec3(0.07, 0, 0)), folds(q + vec3(0, 0.07, 0)), folds(q + vec3(0, 0, 0.07))) - h;
		vec3 n = normalize(NORMAL);
		facing = abs(dot(n, normalize(VIEW)));
		if (!FRONT_FACING) { n = -n; }
		n = normalize(n - (VIEW_MATRIX * MODEL_MATRIX * vec4(rough, 0.0)).xyz * 5.5);
		foam = layers(q * 5.0, 4);
		vec3 up_ = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
		vec3 along = normalize((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		float lamp = clamp(dot(up_, normalize(vec3(0.0, 0.8, 0.0) + along * 0.6)) * 0.55 + 0.45, 0.0, 1.0);
		burst = mix(vec3(0.045, 0.085, 0.135), vec3(0.36, 0.53, 0.63), pow(lamp, 1.5));
		burst *= mix(0.45, 1.25, smoothstep(0.35, 0.85, h));
		vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float glint = pow(max(dot(up_, normalize(eye + normalize(vec3(0.2, 1.0, 0.1) + along * 0.5))), 0.0), 38.0);
		burst += vec3(0.8, 0.95, 1.0) * glint * 1.1;
		burst += vec3(0.62, 0.78, 0.86) * smoothstep(0.56, 0.74, foam) * smoothstep(0.5, 0.95, h) * (0.25 + lamp) * 0.75;      // broken water on the crests
		burst += vec3(0.3, 0.45, 0.56) * pow(1.0 - facing, 3.0) * 0.4;
		burst *= mix(0.55, 1.12, smoothstep(-0.2, 0.2, proud));
		burst *= mix(0.42, 1.1, smoothstep(0.1, 0.8, place.z));
	}
	vec3 c = mix(still, burst, out_ * clamp(boil * 1.5, 0.0, 1.0) * smoothstep(0.02, 0.3, place.z + foam * 0.12));
	// it comes from the rim, with a bright, torn front, and goes the other way round
	float torn = (layers(vec3(p * 5.0, TIME * 2.0), 3) - 0.45) * 0.35;
	float front = 1.0 - formed * 1.35 + torn;
	float there = smoothstep(front, front + 0.05, rho);
	float hole = gone * 1.4 - 0.2 + torn;
	float left = gone > 0.0 ? smoothstep(hole, hole + 0.05, rho) : 1.0;
	float lit = formed < 1.0 ? exp(-abs(rho - front) * 9.0) : 0.0;
	lit += gone > 0.0 ? exp(-abs(rho - hole) * 9.0) : 0.0;
	c += vec3(0.7, 0.9, 1.0) * (lit * 1.5 + flash * (0.55 + 0.6 * rim));
	ALBEDO = c;
	ALPHA = there * left * (1.0 - smoothstep(0.985, 1.0, rho));
	float loose = out_ * step(1.6, reach) * boil;                // no hard outline: the edge breaks up into foam
	ALPHA *= mix(1.0, smoothstep(0.02, 0.34, facing + (foam - 0.5) * 0.9), loose);
	if (shell > 0.0) {
		ALPHA = loose * smoothstep(0.52, 0.7, foam) * (1.0 - smoothstep(0.25, 0.75, facing)) * 0.6;
		ALBEDO = mix(vec3(0.3, 0.44, 0.54), vec3(0.72, 0.85, 0.92), foam);
	}
}
"""


## Rings from the rim (v = 0) to the middle (v = 1), closer together where the burst is longest.
static func rings() -> ArrayMesh:
	var round_ := 256
	var deep := 200
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	var t := PackedInt32Array()
	for i in deep + 1:
		for k in round_ + 1:
			var a := k * TAU / round_
			var y := i / float(deep)
			v.append(Vector3(cos(a), 0, sin(a)) * (1.0 - y) * RADIUS)
			n.append(Vector3.UP)
			uv.append(Vector2(k / float(round_), y))
	for i in deep:
		for k in round_:
			var o := i * (round_ + 1) + k
			t.append_array([o, o + 1, o + round_ + 1, o + 1, o + round_ + 2, o + round_ + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.custom_aabb = AABB(Vector3(-6, -5, -6), Vector3(12, 18, 12))
	return m


func _ready() -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SURFACE
	m.set_shader_parameter("picture", ImageTexture.create_from_image(Image.load_from_file(main.content.path_join("menu/gate_water.png"))))
	water.mesh = rings()
	water.material_override = m
	skin = m
	water.rotation.z = -PI / 2                                 # the gate looks along its own x
	water.hide()
	add_child(water)
	veil = m.duplicate()
	veil.set_shader_parameter("shell", 1.0)
	veil.render_priority = 1
	var around := MeshInstance3D.new()
	around.mesh = water.mesh
	around.material_override = veil
	water.add_child(around)
	glow.light_color = Color(0.45, 0.75, 1.0)
	glow.omni_range = 22.0
	glow.light_energy = 0.0
	glow.position.x = 1.5
	add_child(glow)
	var ring: Node3D = main.character("chevrons")
	add_child(ring)
	var hd: String = main.content.path_join("hd/Stargate_Gate_Tex.utx.Gate_chev_dark_%s.png")
	var found := ring.find_children("*", "Skeleton3D", true, false)
	bones = found[0] if found else null
	var body: MeshInstance3D = ring.find_children("*", "MeshInstance3D", true, false)[0]
	var lit_ := picture(main.content.path_join("menu/chevron_glow.png"))
	var dark := picture(hd % "c")
	var bumps := picture(hd % "n")
	for i in 9:
		var c := StandardMaterial3D.new()
		c.albedo_texture = dark
		c.normal_enabled = bumps != null
		c.normal_texture = bumps
		c.metallic = 0.35
		c.roughness = 0.55
		c.emission_enabled = true
		c.emission_texture = lit_
		c.emission = Color.BLACK
		c.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		body.set_surface_override_material(i, c)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.5, 0.12)
		lamp.light_energy = 0.0
		lamp.omni_range = 1.7
		lamp.position = Vector3(0.7, 0, 0) + 4.75 * Vector3(0, cos(i * TAU / 9), -sin(i * TAU / 9))
		add_child(lamp)
		chevrons.append([c, lamp, false])
	iris = main.character("iris")
	add_child(iris)
	moves = iris.find_children("*", "AnimationPlayer", true, false)[0]
	moves.play("Iris_Close")
	moves.seek(0.0, true)
	moves.pause()


func picture(path: String) -> ImageTexture:
	if not FileAccess.file_exists(path):
		return null
	var im := Image.load_from_file(path)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func light(i: int, on: bool, time := 0.25) -> void:
	if chevrons[i][2] == on:
		return
	chevrons[i][2] = on
	var t := create_tween().set_parallel()
	t.tween_method(func(v: float): chevrons[i][0].emission = Color(v, v, v), 0.0 if on else 3.2, 3.2 if on else 0.0, time)
	t.tween_property(chevrons[i][1], "light_energy", 0.5 if on else 0.0, time)


## An address is dialled as in the series: the ring turns until a symbol stands under the top, stops, a chevron clamps down on it and lights up, and
## the ring turns back the other way, seven times. The original has all of this, but its menu opens the gate without it.
func dial(time: float, first := 0) -> void:
	dialling += 1
	if symbols and dialling == 1:
		turned = symbols.transform.basis.get_rotation_quaternion()
	var me := dialling
	var step := time / ORDER.size()
	var way := 1.0
	for k in range(first, ORDER.size()):
		var spin := step * 0.66
		if symbols:
			var t := create_tween()
			var from := symbols.transform.basis
			var far: float = way * TAU / 39.0 * [9, 14, 7, 12, 10, 15, 8][k]
			t.tween_method(func(a: float): symbols.transform.basis = Basis(from.x.normalized(), a) * from, 0.0, far, spin).set_trans(Tween.TRANS_SINE)
			main.say("chevron_mover", global_position, -11.0, 1.0, spin, 14.0)
		way = -way
		await get_tree().create_timer(spin).timeout
		if opened or me != dialling:
			return
		clamp_down(ORDER[k])
		await get_tree().create_timer(step - spin).timeout
		if opened or me != dialling:
			return


func clamp_down(k: int) -> void:
	main.say("chevron_dialmenu", global_position, -2.0, 0.88 if k == 0 else 1.0, 0.0, 14.0)
	if bones:
		var b := bones.find_bone("Chevron 0%d" % (1 if k == 0 else 10 - k))
		var a := k * TAU / 9
		var rest := bones.get_bone_pose_position(b)
		var push := func(d: float): bones.set_bone_pose_position(b, rest - Vector3(0, cos(a), -sin(a)) * d)
		var t := create_tween()
		t.tween_method(push, 0.0, CLAMP, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.16)
		t.tween_method(push, CLAMP, 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.15).timeout
	if OS.has_environment("SG1_TEST"):
		print("piece chevron at %.1f s: %d, %.2f m in, ring at %.0f degrees" % [Time.get_ticks_msec() / 1000.0, k, bones.get_bone_pose_position(bones.find_bone("Chevron 0%d" % (1 if k == 0 else 10 - k))).length() if bones else -1.0, rad_to_deg(symbols.transform.basis.get_rotation_quaternion().angle_to(turned)) if symbols else -1.0])
	light(k, true, 0.18)


## An address that is half dialled already.
func lit(many: int) -> void:
	for k in many:
		light(ORDER[k], true, 0.01)


## Somebody walked into the water.
func touched() -> void:
	if opened:
		var t := create_tween()
		t.tween_method(func(v: float): set_("ripple", v), 1.5, 0.15, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_(what: String, to: float) -> void:
	skin.set_shader_parameter(what, to)
	veil.set_shader_parameter(what, to)


func _process(delta: float) -> void:
	busy = maxf(busy - delta, 0.0)
	if main.front:                                          # the menu's own script: ten seconds (and LONGER), the alarm, five more, and it opens; again 75 (and LONGER) after the iris drew back
		to_dial -= delta
		if to_dial <= 0.0:
			to_dial = INF
			dial(DIAL)
			busy = DIAL + 8.4
	if closed_iris and not covered and not moves.is_playing():      # shut: nothing of the water comes through between the blades
		cover(true)
	if water.visible:
		flow += running * delta
		set_("flow", flow)


func ease_to(t: Tween, what: String, from: float, to: float, time: float, after := 0.0, how := Tween.TRANS_SINE, side := Tween.EASE_IN_OUT) -> void:
	t.parallel().tween_method(func(v: float): set_(what, v), from, to, time).set_delay(after).set_trans(how).set_ease(side)


func switch() -> void:
	opened = not opened
	if OS.has_environment("SG1_TEST"):
		print("piece gate %s at %.1f s" % ["opens" if opened else "shuts", Time.get_ticks_msec() / 1000.0])
	if opened and closed_iris:
		opened = false
		return
	if act:
		act.kill()
	act = create_tween()
	if opened:
		open()
	else:
		shut()


## It forms from the rim, bursts out as far as the gate is wide, hangs there for a moment, falls back into the gate, and comes to rest in rings.
func open() -> void:
	busy = maxf(busy, 7.0)
	for i in ORDER:
		light(i, true, 0.1)
	main.say("kawoosh", global_position, -5.0, 1.0, 0.0, 16.0)
	for k in {"formed": 0.0, "gone": 0.0, "reach": 0.0, "boil": 0.0, "ripple": 1.0, "flash": 0.0, "thin": 0.0}:
		set_(k, {"ripple": 1.0}.get(k, 0.0))
	water.show()
	running = 9.0
	var t := act
	ease_to(t, "formed", 0.0, 1.0, 0.34, 0.0, Tween.TRANS_QUAD, Tween.EASE_IN)
	ease_to(t, "flash", 0.0, 1.0, 0.1, 0.24)
	ease_to(t, "flash", 1.0, 0.0, 0.26, 0.36)
	ease_to(t, "boil", 0.0, 1.0, 0.18, 0.32)
	ease_to(t, "reach", 0.0, 8.8, 0.55, 0.3, Tween.TRANS_QUART, Tween.EASE_OUT)
	ease_to(t, "reach", 8.8, 9.4, 0.35, 0.85)
	ease_to(t, "thin", 0.0, 1.0, 0.75, 1.0)
	ease_to(t, "reach", 9.4, 0.0, 0.95, 1.2, Tween.TRANS_QUAD, Tween.EASE_IN)      # in the series it falls back into the puddle; the whirl behind the gate is the film's
	ease_to(t, "boil", 1.0, 0.0, 0.3, 2.0)
	ease_to(t, "ripple", 2.8, 0.15, 4.5, 2.1, Tween.TRANS_QUAD, Tween.EASE_OUT)
	t.parallel().tween_property(self, "running", -8.0, 0.35).set_delay(1.1)
	t.parallel().tween_property(self, "running", 0.0, 0.8).set_delay(2.2)
	t.parallel().tween_property(glow, "light_energy", 14.0, 0.16).set_delay(0.22)
	t.parallel().tween_property(glow, "light_energy", 6.0, 0.7).set_delay(0.42)
	t.parallel().tween_property(glow, "light_energy", 3.0, 1.2).set_delay(1.9)
	t.parallel().tween_property(glow, "position:x", 7.0, 0.5).set_delay(0.35)
	t.parallel().tween_property(glow, "position:x", 1.5, 0.8).set_delay(1.18)
	t.parallel().tween_callback(spray).set_delay(0.42)
	main.loop_at("gate_water", "stargatepuddle", global_position, 14.0, -19.0)


func shut() -> void:
	running = 0.0
	var t := act
	for i in 9:
		light(i, false, 0.9)
	main.stop_loop("gate_water")
	if closed_iris:                                          # behind the blades nobody sees it go. Its flash came through them, and its light lit them from before
		t.tween_interval(2.5)
		t.tween_callback(water.hide)
		return
	ease_to(t, "ripple", 0.15, 3.0, 0.3)
	ease_to(t, "flash", 0.0, 0.5, 0.2, 0.15)
	ease_to(t, "flash", 0.5, 0.0, 0.4, 0.35)
	ease_to(t, "gone", 0.001, 1.0, 0.6, 0.25, Tween.TRANS_QUAD, Tween.EASE_IN)
	t.parallel().tween_property(glow, "light_energy", 6.0, 0.2).set_delay(0.15)
	t.parallel().tween_property(glow, "light_energy", 0.0, 0.5).set_delay(0.4)
	t.chain().tween_callback(water.hide)


## Drops thrown off the column, and the mist about its head.
func spray() -> void:
	var ahead := global_basis.x.normalized()
	for one in [[420, 0.04, 11.0, 1.0, Color(0.7, 0.84, 0.92, 0.8), -5.0, 1.0], [60, 1.5, 8.5, 1.3, Color(0.55, 0.7, 0.82, 0.12), -0.6, 0.0]]:
		var quad := QuadMesh.new()
		quad.size = Vector2(one[1], one[1])
		var m: StandardMaterial3D = main.fx.sheet(one[4], false)
		if one[6] == 0.0:
			m.albedo_texture = main.fx.wisp
		quad.material = m
		var p := CPUParticles3D.new()
		p.emitting = false
		p.mesh = quad
		p.amount = one[0]
		p.lifetime = one[3]
		p.one_shot = true
		p.explosiveness = 0.55
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 1.7
		p.direction = ahead
		p.spread = 24.0
		p.initial_velocity_min = one[2] * 0.45
		p.initial_velocity_max = one[2]
		p.gravity = Vector3(0, one[5], 0)
		p.scale_amount_min = 0.4
		p.scale_amount_max = 1.5
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color(1, 1, 1, 0))
		p.color_ramp = fade
		p.position = global_position + ahead * 1.0             # before it joins: it emits from where it is then
		main.add_child(p)
		p.emitting = true
		p.finished.connect(p.queue_free)


## The water behind the closed iris is not drawn.
func cover(on: bool) -> void:
	covered = on
	for m in [water, water.get_child(0)]:
		m.layers = 0 if on else 1


func switch_iris() -> void:
	closed_iris = not closed_iris
	cover(false)
	if moved:
		moved.kill()
	moved = create_tween()                                    # the blades lie half before and half behind the plane of the gate: the water draws back behind all of them while they move
	moved.tween_property(water, "position:x", -0.42 if closed_iris else 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_delay(0.0 if closed_iris else 3.4)
	if opened:                                                # and its light no longer falls into the room
		moved.parallel().tween_property(glow, "light_energy", 0.0 if closed_iris else 3.0, 2.4).set_delay(0.6)
	if not closed_iris:
		to_dial = 63.0
	moves.play("Iris_Close" if closed_iris else "Iris_Open")
	main.say("iris_close" if closed_iris else "iris_open", global_position, -11.0)

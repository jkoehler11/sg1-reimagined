extends Node3D
## A fire: a flame with depth that is worked out along each line of sight, coals under it, sparks, thin smoke, and steady lamps beside it.
## Nothing here is a picture; the size comes from the map's own fire.

const FLAME := """shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled;
uniform sampler3D noise : repeat_enable, filter_linear;
uniform sampler2D depth : hint_depth_texture;
uniform float wide = 0.25;
uniform float tall = 1.1;
uniform float seed = 0.0;
uniform float bright = 2.6;
varying vec3 from;
varying vec3 to;
void vertex() { from = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD; to = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD; }

// how much burns at a place: over 0 inside the flame. Long thin tongues that curl, tear off at the top and go out.
float burns(vec3 p, float t) {
	float h = p.y / tall;
	float loose = smoothstep(0.05, 0.8, h);
	vec2 bend = vec2(texture(noise, vec3(p.x * 0.3, p.y * 0.3 - t * 0.42, p.z * 0.3) + seed).x, texture(noise, vec3(p.z * 0.3 + 0.4, p.y * 0.3 - t * 0.42, p.x * 0.3) + seed).x) - 0.5;
	p.xz += bend * loose * wide * 2.4;
	vec2 curl = vec2(texture(noise, vec3(p.x * 1.3, p.y * 0.8 - t * 1.15, p.z * 1.3) + seed * 2.3).x, texture(noise, vec3(p.z * 1.3 + 0.7, p.y * 0.8 - t * 1.15, p.x * 1.3) + seed * 2.3).x) - 0.5;
	vec3 q = vec3(p.x, p.y, p.z);
	q.xz += curl * wide * (0.35 + 1.1 * h);
	float round_ = wide * (0.7 + 0.42 * smoothstep(0.0, 0.14, h)) * pow(max(1.0 - h * 0.93, 0.0), 0.75);
	float d = length(q.xz) / max(round_, 0.004);
	float big = texture(noise, vec3(q.x * 1.9, q.y * 0.62 - t * 1.0, q.z * 1.9) + seed * 1.7).x - 0.5;
	float small_ = texture(noise, vec3(q.x * 4.6, q.y * 1.7 - t * 2.1, q.z * 4.6) + seed).x - 0.5;
	return 0.8 - d * d * 0.95 + big * mix(1.6, 5.0, smoothstep(0.0, 0.5, h)) + small_ * mix(1.1, 2.6, h) - h * 0.85;
}

void fragment() {
	vec3 way = normalize(to - from);
	vec3 half_ = vec3(wide * 2.0, tall * 0.5, wide * 2.0);
	vec3 mid = vec3(0.0, tall * 0.5, 0.0);
	vec3 a = (mid - half_ - from) / way, b = (mid + half_ - from) / way;
	vec3 lo = min(a, b), hi = max(a, b);
	float near = max(max(lo.x, max(lo.y, lo.z)), 0.0);
	float far = min(hi.x, min(hi.y, hi.z));
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	far = min(far, length(back.xyz / back.w));
	if (far <= near) { discard; }
	float steps = clamp(34.0 - near * 0.9, 10.0, 30.0);
	float step_ = (far - near) / steps;
	float s = near + step_ * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))) + float(int(TIME * 60.0) % 16) * 0.618);
	vec3 light = vec3(0.0);
	float open = 1.0;
	for (int i = 0; i < int(steps); i++) {
		vec3 p = from + way * s;
		float f = burns(p, TIME);
		if (f > 0.0) {
			float h = p.y / tall;
			float thick = smoothstep(0.0, 0.5, f);
			float heat = clamp(f * 0.55 + 0.1 - h * 0.18, 0.0, 1.0);
			// deep red at the edge, orange, then yellow, white only in the heart
			vec3 c = vec3(1.0, 0.0, 0.0) * smoothstep(0.0, 0.25, heat) + vec3(0.0, 0.36, 0.0) * smoothstep(0.05, 0.9, heat) + vec3(0.0, 0.0, 0.09) * smoothstep(0.5, 1.0, heat);
			c *= 0.7 + 3.6 * heat * heat;
			c = mix(c, vec3(0.05, 0.14, 0.6), (1.0 - smoothstep(0.0, 0.06, h)) * 0.5 * (1.0 - heat));
			float take = 1.0 - exp(-thick * step_ * bright / wide);
			light += open * c * take;
			open *= 1.0 - take * 0.62;
			if (open < 0.03) { break; }
		}
		s += step_;
	}
	ALBEDO = light;
	ALPHA = 1.0 - open;
	FOG = vec4(0.0);
}
"""
const COALS := """shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler3D noise : repeat_enable, filter_linear;
uniform float seed = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	r += (texture(noise, vec3(at.x * 4.0, seed + 0.6, at.z * 4.0)).x - 0.5) * 0.5;
	if (r > 0.95) { discard; }
	float lump = texture(noise, vec3(at.x * 3.2, seed, at.z * 3.2)).x;
	float fine = texture(noise, vec3(at.x * 9.0, seed + 0.3, at.z * 9.0)).x;
	float breath = texture(noise, vec3(at.x * 1.2, TIME * 0.13 + seed, at.z * 1.2)).x;
	float crack = 1.0 - smoothstep(0.0, 0.2, abs(lump - 0.5));
	float hot = clamp(crack * 0.35 + (fine - 0.42) * 2.4 + (breath - 0.5) * 1.6, 0.0, 1.0) * (1.0 - r * r * 0.75);
	ALBEDO = vec3(0.012, 0.01, 0.009) + 0.02 * fine;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = vec3(1.0, 0.2, 0.025) * hot * hot * 3.5;
}
"""
const SMOKE := """shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform sampler3D noise : repeat_enable, filter_linear;
uniform sampler2D depth : hint_depth_texture;
varying float own;
void vertex() {
	own = INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * 7.0;
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * w * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float n = texture(noise, vec3(UV * 0.55, own)).x * 0.65 + texture(noise, vec3(UV * 1.4, own * 1.6)).x * 0.35;
	float a = smoothstep(0.0, 0.75, 1.0 - dot(q, q)) * smoothstep(0.36, 0.72, n);
	vec4 far = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	a *= clamp((VERTEX.z - far.z / far.w) * 2.5, 0.0, 1.0) * clamp(-VERTEX.z - 0.3, 0.0, 1.0);
	ALBEDO = COLOR.rgb;
	ALPHA = a * COLOR.a;
}
"""
static var shared := {}
var wide := 0.25
var tall := 1.1
var lamps := []                                            # [lamp, its strength]
var clock := randf() * 100.0


static func common(name_: String) -> Variant:
	if shared.is_empty():
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.045
		n.fractal_octaves = 3
		var t := NoiseTexture3D.new()
		t.width = 64
		t.height = 64
		t.depth = 64
		t.seamless = true
		t.seamless_blend_skirt = 0.25
		t.noise = n
		shared["noise"] = t
		for k in {"flame": FLAME, "coals": COALS, "smoke": SMOKE}:
			shared[k] = Shader.new()
			shared[k].code = {"flame": FLAME, "coals": COALS, "smoke": SMOKE}[k]
	return shared[name_]


func skin(name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = common(name_)
	m.set_shader_parameter("noise", common("noise"))
	return m


## `basin` is how far the coals reach, 0 for none.
func build(basin: float) -> void:
	var seed_ := randf()
	var flame := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(wide * 4.0, tall, wide * 4.0)
	flame.mesh = box
	flame.position.y = tall / 2
	# the shader counts from the foot of the flame, so the mesh and not the node is lifted
	var lifted := ArrayMesh.new()
	var d := box.get_mesh_arrays()
	var v: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i].y += tall / 2
	d[Mesh.ARRAY_VERTEX] = v
	lifted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d)
	flame.mesh = lifted
	flame.position.y = 0.0
	var m := skin("flame")
	m.set_shader_parameter("wide", wide)
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("seed", seed_)
	flame.material_override = m
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visibility_range_end = 140.0
	add_child(flame)
	if basin > 0.05:
		var bed := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(basin, basin) * 2.0
		bed.mesh = plane
		bed.position.y = 0.012
		var c := skin("coals")
		c.set_shader_parameter("seed", seed_)
		bed.material_override = c
		bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bed.visibility_range_end = 60.0
		add_child(bed)
	sparks()
	smoke()


func sparks() -> void:
	var p := GPUParticles3D.new()
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = wide * 0.6
	way.direction = Vector3.UP
	way.spread = 14.0
	way.initial_velocity_min = 0.7
	way.initial_velocity_max = 1.7
	way.gravity = Vector3(0, 0.25, 0)
	way.damping_min = 0.2
	way.damping_max = 0.6
	way.turbulence_enabled = true
	way.turbulence_noise_strength = 0.7
	way.turbulence_noise_scale = 2.2
	way.turbulence_influence_min = 0.02
	way.turbulence_influence_max = 0.07
	way.scale_min = 0.4
	way.scale_max = 1.2
	var cool := Gradient.new()
	cool.set_color(0, Color(1.0, 0.62, 0.22, 1.0))
	cool.set_color(1, Color(0.7, 0.06, 0.0, 0.0))
	cool.add_point(0.6, Color(1.0, 0.3, 0.05, 0.9))
	var ramp := GradientTexture1D.new()
	ramp.gradient = cool
	way.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.008, 0.012)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(3.5, 3.5, 3.5)
	quad.material = m
	p.process_material = way
	p.draw_pass_1 = quad
	p.amount = 14
	p.lifetime = 1.9
	p.randomness = 0.8
	p.preprocess = 2.0
	p.position.y = tall * 0.15
	p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 6, 4))
	p.visibility_range_end = 35.0
	add_child(p)


func smoke() -> void:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = skin("smoke")
	p.mesh = quad
	p.amount = 9
	p.lifetime = 4.5
	p.preprocess = 4.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = wide * 0.3
	p.direction = Vector3.UP
	p.spread = 9.0
	p.gravity = Vector3(0, 0.06, 0)
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 0.7
	p.anim_offset_max = 1.0
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.7))
	grow.add_point(Vector2(1, 2.8))
	p.scale_amount_curve = grow
	p.scale_amount_min = wide * 1.6
	p.scale_amount_max = wide * 2.2
	var fade := Gradient.new()
	fade.set_color(0, Color(0.35, 0.17, 0.07, 0.0))
	fade.set_color(1, Color(0.06, 0.06, 0.065, 0.0))
	fade.add_point(0.18, Color(0.16, 0.1, 0.07, 0.3))
	fade.add_point(0.5, Color(0.07, 0.065, 0.065, 0.2))
	p.color_ramp = fade
	p.position.y = tall * 0.75
	p.visibility_range_end = 60.0
	add_child(p)


## The lamps the map has at this fire live with it.
func take(all: Array) -> void:
	for l in all:
		if l is OmniLight3D and l.global_position.distance_to(global_position + Vector3.UP * tall * 0.4) < 1.6 and not l.has_meta("fire"):
			l.set_meta("fire", true)
			l.light_color = l.light_color.lerp(Color(1.0, 0.52, 0.18), 0.6)
			lamps.append([l, l.light_energy, l.position])


func _process(delta: float) -> void:
	clock += delta
	var c := get_viewport().get_camera_3d()
	if lamps.is_empty() or c == null or c.global_position.distance_to(global_position) > 60.0:
		return
	for l in lamps:                                          # the flame moves, its light on the walls is steady
		l[0].light_energy = l[1] * 0.8
		l[0].position = l[2]

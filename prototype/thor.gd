extends Node3D
## Thor of the Asgard: as a picture of light when he calls from his ship, and in person. The original has the shapes and how he stands; the talking
## mouth is the shape "talk" that tools/thor.py made, and it follows how loud the voice is.

const Face := preload("res://face.gd")
const LIGHT := """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform float here = 0.0;
uniform float ball = 0.0;
varying float high;
void vertex() { high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	float l = mix(dot(texture(picture, UV).rgb, vec3(0.3, 0.55, 0.15)), 0.01, ball);
	float side = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = 0.45 + 0.55 * clamp(NORMAL.y * 0.6 + 0.5, 0.0, 1.0);
	float line = 0.86 + 0.14 * sin(high * 1100.0 - TIME * 9.0);
	float band = exp(-pow((fract(high * 0.55 - TIME * 0.21) - 0.5) * 22.0, 2.0));
	float shake = 0.95 + 0.05 * sin(TIME * 37.0) * sin(TIME * 13.7);
	vec3 c = mix(vec3(0.16, 0.36, 0.72), vec3(0.72, 0.88, 1.0), clamp(l * 1.5, 0.0, 1.0)) * (l * 1.05 + 0.03) * up;
	c += vec3(0.3, 0.6, 1.0) * (pow(side, 2.6) * mix(0.75, 0.16, ball) + band * 0.12);
	ALBEDO = c * line * shake * 1.35;
	float in_ = smoothstep(0.0, 1.0, here * 1.35 - 0.35 * fract(sin(floor(high * 160.0)) * 43758.5));
	ALPHA = in_ * mix(0.86, 0.97, side);
}"""
const BEAM := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float strength = 0.0;
void fragment() {
	float side = abs(dot(NORMAL, VIEW));
	float run = 0.75 + 0.25 * sin(UV.x * 44.0 + TIME * 7.0) * sin(UV.y * 9.0 - TIME * 23.0);
	float ends = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.86, UV.y);
	ALBEDO = vec3(0.8, 0.92, 1.0) * pow(side, 1.6) * run * ends * strength * 3.2;
}"""
var main: Node3D
var face = null                                            # the others have one that knows their lips
var model: Node3D
var skeleton: Skeleton3D
var heads := []
var solid := []                                            # what each surface looks like in person
var light := []                                            # and as a picture of light
var glow := OmniLight3D.new()
var beam := MeshInstance3D.new()
var bright := ShaderMaterial.new()
var loud := PackedFloat32Array()
var clock := -1.0
var wide := 0.0
var as_light := false
var parts := {}
var look_point = null
var goal := PI                                             # where he turns to


func _ready() -> void:
	model = main.copy_of("thor")
	add_child(model)
	model.rotation.y = PI
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	parts["bip01 head"] = skeleton.find_bone("Bip01 Head")
	var moves: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	moves.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	moves.play("Idle")
	moves.advance(0.0)
	var low := INF                                             # he stands on his feet, whatever the model's middle is
	for b in ["L Toe0Nub", "R Toe0Nub", "L Foot", "R Foot"]:
		low = minf(low, (model.transform * skeleton.transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 " + b))).origin.y)
	model.position.y = -low + 0.012
	var shader := Shader.new()
	shader.code = LIGHT
	for m in main.meshes(model):
		m.layers = 2
		if m.mesh.get_blend_shape_count() > 0:
			heads.append(m)
		for i in m.mesh.get_surface_count():
			var old: Material = m.mesh.surface_get_material(i)
			var ball: bool = old.resource_name == "thor ball"
			var skin: Material = old if ball else m.get_surface_override_material(i)
			if ball:                                         # large dark eyes: smooth, but no lamps in them
				skin = old.duplicate()
				skin.roughness = 0.5
				skin.metallic_specular = 0.12
			solid.append([m, i, skin])
			var l := ShaderMaterial.new()
			l.shader = shader
			l.set_shader_parameter("ball", 1.0 if ball else 0.0)
			if not ball:
				l.set_shader_parameter("picture", skin.get_shader_parameter("picture") if skin is ShaderMaterial else skin.albedo_texture)
			light.append(l)
	glow.light_color = Color(0.45, 0.72, 1.0)
	glow.light_energy = 0.0
	glow.omni_range = 5.0
	glow.position = Vector3(0, 0.9, -0.35)
	add_child(glow)
	var s := Shader.new()
	s.code = BEAM
	bright.shader = s
	var tube := CylinderMesh.new()
	tube.top_radius = 0.52
	tube.bottom_radius = 0.52
	tube.height = 5.0
	tube.cap_top = false
	tube.cap_bottom = false
	beam.mesh = tube
	beam.position.y = 2.5
	beam.material_override = bright
	beam.hide()
	add_child(beam)
	model.hide()


func dress(light_: bool) -> void:
	as_light = light_
	for k in solid.size():
		solid[k][0].set_surface_override_material(solid[k][1], light[k] if as_light else solid[k][2])
		solid[k][0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if as_light else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## He calls: line by line the picture comes, or goes.
func call_in(on: bool, time := 1.1) -> void:
	dress(true)
	model.show()
	var t := create_tween().set_parallel()
	for l in light:
		t.tween_method(func(v: float): l.set_shader_parameter("here", v), 0.0 if on else 1.0, 1.0 if on else 0.0, time)
	t.tween_property(glow, "light_energy", 0.7 if on else 0.0, time)
	if not on:
		t.chain().tween_callback(model.hide)


## The Asgard's beam: a pillar of white light in which somebody comes or goes.
func beam_in(on: bool) -> void:
	main.say("teleport", global_position + Vector3.UP, -9.0, 1.12, 0.0, 12.0)
	beam.show()
	beam.scale = Vector3(0.25, 1, 0.25)
	var t := create_tween().set_parallel()
	t.tween_method(func(v: float): bright.set_shader_parameter("strength", v), 0.0, 1.0, 0.45)
	t.tween_property(beam, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(glow, "light_energy", 9.0, 0.45)
	t.tween_callback(func():
		dress(false)
		model.visible = on).set_delay(0.6)
	t.tween_method(func(v: float): bright.set_shader_parameter("strength", v), 1.0, 0.0, 0.75).set_delay(0.75)
	t.tween_property(beam, "scale", Vector3(0.6, 1, 0.6), 0.75).set_delay(0.75)
	t.tween_property(glow, "light_energy", 0.0, 0.7).set_delay(0.75)
	t.chain().tween_callback(beam.hide)


func speak(_line: String, sound: AudioStreamWAV) -> void:
	loud = Face.loudness(sound)
	clock = 0.0


func head() -> Vector3:
	return (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Bip01 Head"))).origin + Vector3.UP * 0.07


func _process(delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, goal, 1.0 - exp(-delta * 1.6))
	if clock < 0:
		return
	clock += delta
	var i := int(clock * 25.0)
	var to: float = loud[i] if i < loud.size() and not (main.mission.skip and main.mission.scene_on) else 0.0
	wide = lerpf(wide, to, 1.0 - exp(-delta * 22.0))
	if i >= loud.size() + 12:
		clock = -1.0
		wide = 0.0
	for m in heads:
		m.set_blend_shape_value(0, wide)

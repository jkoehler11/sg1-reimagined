extends Node3D
## What shots leave behind: flashes, sparks, smoke, marks, cases, tracers; and dust in the air.

const Looks := preload("res://looks.gd")
const MARKS := 90
var puff := Looks.soft()
var hole := Looks.soft(Color(0.015, 0.012, 0.01, 1), Color(0.02, 0.018, 0.015, 0))
var main: Node3D
var marks := []
var dust := GPUParticles3D.new()


func sheet(colour: Color, add := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = puff
	m.albedo_color = colour
	return m


func _ready() -> void:
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(9, 4, 9)
	way.gravity = Vector3(0, -0.01, 0)
	way.initial_velocity_min = 0.02
	way.initial_velocity_max = 0.12
	way.spread = 180.0
	way.turbulence_enabled = true
	way.turbulence_noise_strength = 0.15
	way.scale_min = 0.4
	way.scale_max = 1.4
	var quad := QuadMesh.new()
	quad.size = Vector2(0.011, 0.011)
	var m := sheet(Color(0.75, 0.72, 0.65, 0.16), false)
	quad.material = m
	dust.process_material = way
	dust.draw_pass_1 = quad
	dust.amount = 700
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.local_coords = false
	dust.visibility_aabb = AABB(Vector3(-12, -8, -12), Vector3(24, 16, 24))
	add_child(dust)


static func span(p: Dictionary, key: String, axis: String, else_: Vector2) -> Vector2:
	var v: Variant = p.get(key)
	if v is Array:
		for x in v:
			if x is Dictionary and x.get("name") == axis and x.get("value") is Array:
				v = x["value"]
				break
		var out := else_
		for x in v:
			if x is Dictionary and x.get("name") == "Min":
				out.x = x["value"]
			elif x is Dictionary and x.get("name") == "Max":
				out.y = x["value"]
		return out
	return else_


## One of the map's own fires, smokes and sprays, from the numbers it has there.
func source(p: Dictionary, picture: Texture2D, at: Vector3) -> void:
	var life := span(p, "LifetimeRange", "", Vector2(4, 4))
	var size := span(p, "StartSizeRange", "X", Vector2(100, 100)) / 100.0
	var q := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var style: int = p.get("DrawStyle", 3)
	var m := sheet(Color(1, 1, 1), style != 1 and style != 5)
	m.albedo_texture = picture
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.4
	var across: int = maxi(absi(int(p.get("TextureUSubdivisions", 0))), 1)
	var down_: int = maxi(absi(int(p.get("TextureVSubdivisions", 0))), 1)
	if across * down_ > 1:
		m.particles_anim_h_frames = across
		m.particles_anim_v_frames = down_
		q.anim_speed_min = 1.0
		q.anim_speed_max = 1.0
	quad.material = m
	q.mesh = quad
	q.amount = clampi(p.get("MaxParticles", 10), 1, 60)
	q.lifetime = maxf(life.y, 0.1)
	q.preprocess = q.lifetime
	q.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var middle := Vector3.ZERO
	var half := Vector3.ZERO
	var fast := Vector3.ZERO
	var loose := Vector3.ZERO
	var axes := ["X", "Z", "Y"]
	for i in 3:
		var where := span(p, "StartLocationRange", axes[i], Vector2.ZERO) / 100.0
		var speed := span(p, "StartVelocityRange", axes[i], Vector2.ZERO) / 100.0
		middle[i] = (where.x + where.y) / 2
		half[i] = absf(where.y - where.x) / 2
		fast[i] = (speed.x + speed.y) / 2
		loose[i] = absf(speed.y - speed.x) / 2
	q.emission_box_extents = half
	q.direction = fast.normalized() if fast.length() > 0.01 else Vector3.UP
	q.initial_velocity_min = maxf(fast.length() - loose.length() * 0.5, 0.0)
	q.initial_velocity_max = fast.length() + loose.length() * 0.5
	q.spread = clampf(rad_to_deg(atan2(loose.length(), maxf(fast.length(), 0.01))), 0.0, 60.0)
	var pull: Variant = p.get("Acceleration")
	q.gravity = Vector3(pull[0], pull[2], pull[1]) / 100.0 if pull is Array and pull.size() == 3 and pull[0] is float else Vector3.ZERO
	q.scale_amount_min = minf(size.x, size.y)
	q.scale_amount_max = maxf(size.x, size.y)
	if p.get("SpinParticles", false):
		q.angle_max = 360.0
		q.angular_velocity_min = -15.0
		q.angular_velocity_max = 15.0
	var fade := Gradient.new()
	var tint := Color(span(p, "ColorMultiplierRange", "X", Vector2.ONE).y, span(p, "ColorMultiplierRange", "Y", Vector2.ONE).y, span(p, "ColorMultiplierRange", "Z", Vector2.ONE).y, p.get("Opacity", 1.0))
	if style != 1 and style != 5:
		tint = Color(tint.r * 1.6, tint.g * 1.6, tint.b * 1.6, tint.a)
	fade.set_color(0, Color(tint, 0.0))
	fade.set_color(1, Color(tint, 0.0))
	fade.add_point(clampf(p.get("FadeInEndTime", 0.1) / q.lifetime, 0.05, 0.6), tint)
	fade.add_point(clampf(p.get("FadeOutStartTime", q.lifetime * 0.7) / q.lifetime, 0.61, 0.95), tint)
	q.color_ramp = fade
	q.visibility_range_end = 110.0
	add_child(q)
	q.global_position = at + middle


func flash(at: Vector3, colour: Color, energy := 3.0, time := 0.08, reach := 6.0, shadow := false) -> void:
	var l := OmniLight3D.new()
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = shadow
	l.light_volumetric_fog_energy = 2.0
	add_child(l)
	l.global_position = at
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, time)
	t.tween_callback(l.queue_free)


func burst(at: Vector3, mesh: Mesh, count: int, time: float, speed: float, way := Vector3.ZERO, fall := -9.5, spread := 180.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = count
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = time
	p.direction = way if way else Vector3.UP
	p.spread = spread
	p.gravity = Vector3(0, fall, 0)
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.emitting = false
	p.position = at                                          # before it joins: it takes the place it has then, and this node stands at the origin
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


func spark(at: Vector3, colour: Color, size := 0.05, count := 8, speed := 3.0, way := Vector3.ZERO) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = sheet(Color(colour.r * 4, colour.g * 4, colour.b * 4))
	burst(at, quad, count, 0.45, speed, way, -9.5, 180.0 if not way else 65.0)


func smoke(at: Vector3, way: Vector3, colour := Color(0.16, 0.145, 0.13, 0.16), size := 0.35, count := 5) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = sheet(colour, false)
	var p := burst(at, quad, count, 1.1, 0.9, way, 0.25, 35.0)
	var grow := Curve.new()
	grow.max_value = 2.5
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade


## A torn little cloud, not a round spot.
var wisp := torn()

static func torn() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.028
	noise.fractal_octaves = 4
	var p := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - r) * 1.5 - (1.0 - n) * 1.15, 0.0, 1.0)
			var l := 0.62 + 0.38 * clampf(noise.get_noise_2d(x + 6, y + 9) * 0.9 + 0.6, 0.0, 1.0)
			p.set_pixel(x, y, Color(l, l, l, smoothstep(0.0, 0.7, a)))
	p.generate_mipmaps()
	return ImageTexture.create_from_image(p)


## Dust that the lamps and the moon light, as they light the wall it comes from.
func dusty(colour: Color) -> StandardMaterial3D:
	var m := sheet(colour, false)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.albedo_texture = wisp
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.04
	m.emission_enabled = true                               # never quite as dark as the wall behind it, or nobody sees the hit
	m.emission = Color(colour.r, colour.g, colour.b)
	m.emission_energy_multiplier = 0.1
	return m


func cloud(at: Vector3, way: Vector3, colour: Color, size: float, count: int, speed: float, time: float, spread: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = dusty(colour)
	var p := burst(at, quad, count, time, speed, way, -0.5, spread)
	p.damping_min = speed * 1.2
	p.damping_max = speed * 2.0
	p.angle_max = 360.0
	var grow := Curve.new()
	grow.max_value = 3.5
	grow.add_point(Vector2(0, 0.35), 0, 6)
	grow.add_point(Vector2(1, 3.2))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 0.7))
	p.color_ramp = fade


## Sparks as short streaks along their way.
func streaks(at: Vector3, way: Vector3, count: int, speed: float, time := 0.35, colour := Color(2.6, 1.5, 0.6)) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.006, 0.07)
	var m := sheet(colour)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = m
	var p := burst(at, quad, count, time, speed, way, -9.5, 60.0)
	p.particle_flag_align_y = true
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 0.25, 0.05, 0) if colour.r > colour.b else Color(0.3, 0.5, 1, 0))
	p.color_ramp = fade


## Lightning that runs over somebody a Zat has hit, or over the wall, for a third of a second.
func arcs(who: Node3D, at: Vector3) -> void:
	var mesh := ImmediateMesh.new()
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.albedo_color = Color(1.4, 2.6, 7.0)
	m.material_override = look
	add_child(m)
	for n in 9:
		var c := get_viewport().get_camera_3d()
		if not c:
			break
		var middle: Vector3 = at
		if who and is_instance_valid(who):
			middle = who.doll.middle() if who.get("doll") else who.global_position + Vector3.UP * 1.0
		mesh.clear_surfaces()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 7:
			var reach := Vector3(0.3, 0.75, 0.3) if who else Vector3(0.3, 0.3, 0.3)
			var a := middle + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * reach
			for s in 6:
				var b := a + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.13
				var wide := (b - a).cross(c.global_position - a).normalized() * 0.006
				for q in [a - wide, a + wide, b + wide, a - wide, b + wide, b - wide]:
					mesh.surface_add_vertex(q)
				a = b
		mesh.surface_end()
		await get_tree().create_timer(0.04, false).timeout
	m.queue_free()


func chips(at: Vector3, way: Vector3, colour: Color, count: int, size := 0.02) -> void:
	var box := PrismMesh.new()
	box.size = Vector3(size, size * 0.7, size * 1.3)
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.95
	box.material = m
	var p := burst(at, box, count, 0.8, 4.2, way, -9.5, 48.0)
	p.angle_max = 360.0
	p.angular_velocity_min = -700.0
	p.angular_velocity_max = 700.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3


const SOUNDS := {"stone": ["concreteimpact", "rockimpact"], "metal": ["metalimpact"], "earth": ["dirtimpact", "grassimpact"], "wood": ["woodimpact"], "glass": ["glassimpact"], "cloth": ["fabricimpact"]}

## A bullet comes in: what flies off, what stays and how it sounds depends on what it hits.
func impact(hit: Dictionary) -> void:
	var at: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	if hit["collider"].has_meta("board"):
		main.board_hit(hit["collider"])
	var out := at + n * 0.03
	var kind: String = main.stuff_at(hit)
	match kind:
		"metal":
			streaks(out, n, 16, 8.5)
			flash(at + n * 0.08, Color(1, 0.7, 0.35), 2.2, 0.09, 3.0)
			cloud(out, n, Color(0.4, 0.4, 0.42, 0.22), 0.09, 4, 0.9, 0.5, 40.0)
		"earth":
			cloud(out, (n + Vector3.UP * 0.6).normalized(), Color(0.26, 0.19, 0.12, 0.65), 0.25, 12, 3.2, 1.1, 24.0)
			chips(out, (n + Vector3.UP * 0.4).normalized(), Color(0.13, 0.09, 0.055), 10, 0.026)
		"wood":
			cloud(out, n, Color(0.4, 0.31, 0.2, 0.5), 0.18, 9, 2.0, 0.9, 35.0)
			chips(out, n, Color(0.42, 0.3, 0.17), 12, 0.024)
		"glass":
			chips(out, n, Color(0.6, 0.8, 0.9), 12, 0.016)
			streaks(out, n, 5, 5.0)
			flash(at + n * 0.08, Color(0.6, 0.85, 1.0), 1.0, 0.08, 2.0)
		"cloth":
			cloud(out, n, Color(0.35, 0.34, 0.28, 0.35), 0.1, 5, 1.0, 0.6, 40.0)
		_:
			cloud(out, n, Color(0.42, 0.4, 0.36, 0.6), 0.24, 12, 2.6, 1.2, 32.0)
			chips(out, n, Color(0.36, 0.34, 0.31), 14, 0.02)
			streaks(out, n, 5, 6.0, 0.22)
			flash(at + n * 0.08, Color(1, 0.75, 0.45), 1.0, 0.06, 2.0)
	var who: Object = hit["collider"]
	if who is StaticBody3D and kind != "earth":
		mark(at, n, {"metal": 0.08, "glass": 0.14}.get(kind, 0.16), who if who is AnimatableBody3D else null)
	var names: Array = SOUNDS.get(kind, SOUNDS["stone"])
	main.say("%s%d" % [names.pick_random(), randi_range(1, 3)], at, -9.0, randf_range(0.92, 1.08), 0.0, 6.0)


func mark(at: Vector3, normal: Vector3, size := 0.09, on: Node3D = null) -> void:
	var d: Variant = null
	if marks.size() >= MARKS:
		d = marks.pop_front()
	if d and is_instance_valid(d):
		d.reparent(on if on else self)
	else:
		d = Decal.new()
		d.cull_mask = 1 | 2 if on else 1
		(on if on else self).add_child(d)
	d.texture_albedo = hole
	d.size = Vector3(size, 0.12, size)
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	d.global_transform = Transform3D(Basis(side, normal, side.cross(normal)).rotated(normal, randf() * TAU), at)
	marks.append(d)


## The flash stays at the barrel of whoever fires, however the weapon kicks.
func muzzle(at: Vector3, way: Vector3, who: Node3D = null) -> void:
	flash(at + way * 0.2, Color(1, 0.72, 0.38), 5.0, 0.07, 9.0, true)
	var quad := QuadMesh.new()
	var own: bool = who != null and who == main.player and who.first
	var size := randf_range(0.22, 0.38) * (0.4 if own else 1.0)
	quad.size = Vector2(size, size)
	quad.material = sheet(Color(2.2, 1.35, 0.55) if own else Color(5, 3.2, 1.4))
	var p := burst(at + way * 0.06, quad, 2, 0.05, 0.5, way, 0.0, 10.0)
	if who:
		p.local_coords = true
		who.lit = p
	if randf() < 0.35:
		smoke(at, way, Color(0.7, 0.7, 0.7, 0.05), 0.12, 2)


func tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 2.0:
		return
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, minf(2.5, length * 0.5))
	box.material = sheet(Color(6, 4, 1.8))
	box.material.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	box.material.albedo_texture = null
	m.mesh = box
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var way := (to - from) / length
	m.look_at_from_position(from + way * box.size.z / 2, to, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var t := create_tween()
	t.tween_property(m, "global_position", to - way * box.size.z / 2, length / 220.0)
	t.tween_callback(m.queue_free)


func shell(at: Vector3, way: Vector3) -> void:
	var box := CylinderMesh.new()
	box.top_radius = 0.0028
	box.bottom_radius = 0.0034
	box.height = 0.02
	box.radial_segments = 8
	box.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.6, 0.25)
	m.metallic = 0.9
	m.roughness = 0.3
	box.material = m
	burst(at, box, 1, 0.7, 2.4, way, -9.5, 15.0)

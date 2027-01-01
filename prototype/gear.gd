extends RefCounted
## What people wear beside their own clothes: a holster, made here from a few rounded shapes.

static var made := {}


static func stuff(colour: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic_specular = 0.2
	return m


## Rings of a rounded box one above the other: [height, half width, half depth, how far back its middle is].
static func rounded(rings: Array, power := 0.62, many := 28) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings:
		for k in many:
			var a := TAU * k / many
			s.add_vertex(Vector3(signf(cos(a)) * pow(absf(cos(a)), power) * r[1], r[0], signf(sin(a)) * pow(absf(sin(a)), power) * r[2] + r[3]))
	for i in rings.size() - 1:
		for k in many:
			var n := (k + 1) % many
			for v in [i * many + k, (i + 1) * many + k, i * many + n, i * many + n, (i + 1) * many + k, (i + 1) * many + n]:
				s.add_index(v)
	s.generate_normals()
	return s.commit()


## A plain moulded holster with the grip of a pistol in it, on the outside of the right thigh, for those whose own one is only a lump.
static func holster(main: Node3D, scene: Node3D) -> void:
	var s: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var thigh := -1
	var calf := -1
	for i in s.get_bone_count():
		match s.get_bone_name(i).to_lower().replace("_", " "):
			"bip01 r thigh": thigh = i
			"bip01 r calf": calf = i
	if thigh < 0 or calf < 0:
		return
	var a := s.get_bone_global_rest(thigh).origin
	var b := s.get_bone_global_rest(calf).origin
	var middle := a.lerp(b, 0.42)
	var way := Vector3(signf(a.x), 0, 0)
	var out := 0.0
	var old := []
	for m in main.meshes(scene):
		if not m.skin:
			continue
		for i in m.mesh.get_surface_count():
			var of: Material = m.mesh.surface_get_material(i)
			var packs := of != null and of.resource_name.to_lower().contains("packs")
			var low := INF
			var high := -INF
			for v: Vector3 in m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				low = minf(low, v.y)
				high = maxf(high, v.y)
				if not packs and absf(v.y - middle.y) < 0.1 and absf(v.z - middle.z) < 0.05 and (v - middle).dot(way) < 0.2:
					out = maxf(out, (v - middle).dot(way))
			if packs and high < a.y + 0.12:                    # nothing but the lump
				old.append([m, i])
	if out < 0.03 or old.is_empty():
		push_warning("no place found for the holster")
		return
	var nothing := StandardMaterial3D.new()
	nothing.resource_name = "none"
	for o in old:
		o[0].set_surface_override_material(o[1], main.looks.dress(nothing, false))
	var hold := BoneAttachment3D.new()
	s.add_child(hold)
	hold.bone_name = s.get_bone_name(thigh)
	var nylon := stuff(Color(0.05, 0.052, 0.055), 0.7)
	var web := stuff(Color(0.075, 0.077, 0.08), 0.85)
	var steel := stuff(Color(0.03, 0.03, 0.032), 0.45)
	if not made.has("shell"):
		var shell := []
		for r in [[-0.125, 0.004, 0.003], [-0.124, 0.022, 0.012], [-0.115, 0.029, 0.017], [-0.06, 0.037, 0.02], [0.0, 0.045, 0.022], [0.05, 0.051, 0.023], [0.075, 0.052, 0.023], [0.082, 0.049, 0.021], [0.083, 0.03, 0.012]]:
			shell.append([r[0], r[1], r[2], 0.0])
		made["shell"] = rounded(shell, 0.6)
		made["plate"] = rounded([[-0.05, 0.046, 0.003, 0.0], [-0.048, 0.052, 0.005, 0.0], [0.108, 0.036, 0.005, 0.0], [0.11, 0.03, 0.003, 0.0]], 0.5)
		made["grip"] = rounded([[-0.03, 0.02, 0.013, 0.0], [0.05, 0.021, 0.014, 0.0], [0.062, 0.022, 0.0145, 0.0], [0.065, 0.019, 0.012, 0.0], [0.0655, 0.001, 0.001, 0.0]], 0.75)
		made["over"] = rounded([[-0.012, 0.0505, 0.0245, 0.0], [-0.011, 0.0525, 0.0262, 0.0], [0.011, 0.0545, 0.0262, 0.0], [0.012, 0.0525, 0.0245, 0.0]], 0.6)
	var at := Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), middle + way * (out + 0.02))
	var back := signf((at.basis.inverse() * Vector3.BACK).x) * -1.0      # they look to +z in their rest: the grip points behind them
	for one in [["plate", web, Vector3(0, 0, -0.018), 0.0], ["shell", nylon, Vector3.ZERO, 0.0], ["over", web, Vector3(0, 0.045, 0), 0.0], ["grip", steel, Vector3(back * 0.03, 0.098, 0.0), -back * 0.5]]:
		var m := MeshInstance3D.new()
		m.mesh = made[one[0]]
		m.material_override = one[1]
		m.layers = 2
		hold.add_child(m)
		m.transform = s.get_bone_global_rest(thigh).affine_inverse() * at * Transform3D(Basis(Vector3.BACK, one[3]), one[2])
	if OS.has_environment("SG1_TEST"):
		print("piece holster %.3f m from the bone" % out)

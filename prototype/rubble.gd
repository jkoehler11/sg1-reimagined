extends MultiMeshInstance3D
## A dead Replicator falls apart into the very blocks it is built from. Each block starts where it sat on the body, flies off, hits the floor, tumbles,
## comes to lie flat, and is gone after a while. tools/replicators.py says where the blocks sit (content/characters/NAME_blocks.json).
const FLYING := 3.4                                        # seconds after which all lie
const LOOK := """shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform float dark = 0.6;
varying vec2 part;
void vertex() { part = INSTANCE_CUSTOM.xy; }
void fragment() {
	vec2 at = UV + part;
	vec4 b = texture(bumps, at);
	ALBEDO = texture(picture, at).rgb * dark;
	METALLIC = 0.75;
	ROUGHNESS = clamp(1.0 - b.a, 0.15, 0.9);
	NORMAL_MAP = b.rgb;
}"""
static var known := {}                                     # what the files say, for the next one
static var shape: Mesh
static var skins := {}
static var many := 0                                       # how many lie about now

var life := 10.0
var clock := 0.0
var floor_ := 0.0
var middle_ := Vector3.ZERO
var walls := PackedFloat32Array()                          # how far there is room, in twelve ways
var place := PackedVector3Array()
var speed := PackedVector3Array()
var axis := PackedVector3Array()
var spin := PackedFloat32Array()
var wait := PackedFloat32Array()
var size := PackedVector3Array()
var turn: Array[Quaternion] = []
var flat: Array[Quaternion] = []
var state := PackedByteArray()                             # 0 on the body, 1 in the air, 2 has hit the floor, 3 lies
var buffer := PackedFloat32Array()


## Before the first of them dies, or the picture would stand still for a moment then.
static func read(main: Node3D, file: String) -> void:
	if known.has(file):
		return
	var path: String = main.content.path_join("characters/%s_blocks.json" % file)
	known[file] = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	if shape == null:
		var scene: Node3D = main.load_scene(main.content.path_join("characters/block.glb"))
		shape = main.meshes(scene)[0].mesh
		scene.free()
	var name_ := "M01Tex.utx.Replicator_" + ("steel" if file == "queen" else "black")
	main.looks.need([name_])
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = LOOK
	m.set_shader_parameter("picture", main.looks.textures.get(name_ + "_c"))
	m.set_shader_parameter("bumps", main.looks.textures.get(name_ + "_n"))
	skins[file] = m


## who: the creature; power: how hard it is thrown apart; way: where the last shot went; every: takes only each second or third block.
func begin(main: Node3D, who: Node3D, file: String, power: float, way: Vector3, every := 1) -> bool:
	read(main, file)
	var skeleton: Skeleton3D = who.model.find_children("*", "Skeleton3D", true, false)[0]
	if known[file].is_empty():
		set_process(false)
		return false
	many += 1
	var bones: Array[Transform3D] = []
	for n in known[file]["bones"]:
		var b := skeleton.find_bone(n)
		bones.append(skeleton.global_transform * (skeleton.get_bone_global_pose(b) if b >= 0 else Transform3D.IDENTITY))
	top_level = true
	global_transform = Transform3D.IDENTITY
	middle_ = who.middle()
	var space: PhysicsDirectSpaceState3D = who.get_world_3d().direct_space_state
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle_, middle_ + Vector3.DOWN * 12.0, 1))
	floor_ = below["position"].y if below else who.global_position.y
	for i in 12:
		var to := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle_, middle_ + to * 9.0, 1))
		walls.append(middle_.distance_to(hit["position"]) - 0.15 if hit else 9.0)
	var rows: Array = known[file]["blocks"]
	var count := ceili(rows.size() / float(every))
	var grow := sqrt(float(every))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = shape
	multimesh.instance_count = count
	buffer.resize(count * 16)
	for i in count:
		var r: Array = rows[i * every]
		var bone: Transform3D = bones[int(r[0])]
		var x: Vector3 = bone.basis * Vector3(r[1], r[2], r[3])
		var y: Vector3 = bone.basis * Vector3(r[4], r[5], r[6])
		var z: Vector3 = bone.basis * Vector3(r[7], r[8], r[9])
		var at: Vector3 = bone * Vector3(r[10], r[11], r[12])
		var b := Basis(x.normalized(), y.normalized(), z.normalized()).orthonormalized()
		var out := at - middle_
		var far := out.length()
		place.append(at)
		size.append(Vector3(x.length() * grow, y.length() * grow, z.length()))
		turn.append(b.get_rotation_quaternion())
		speed.append((out.normalized() * randf_range(0.4, 1.5) + Vector3.UP * randf_range(0.1, 1.3) + way * randf_range(0.0, 0.7) + Vector3(randfn(0, 0.3), 0, randfn(0, 0.3))) * power)
		axis.append(Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized())
		spin.append(randf_range(3.0, 13.0))
		wait.append(maxf(far * 0.13 + randfn(0.0, 0.05), 0.0) if power > 1.5 else randf() * 0.06)      # it goes from the body out to the feet
		flat.append(Quaternion.IDENTITY)
		state.append(0)
		buffer[i * 16 + 12] = int(r[13]) % 2 * 0.5
		buffer[i * 16 + 13] = int(r[13]) / 2 * 0.5
		write(i)
	multimesh.buffer = buffer
	custom_aabb = AABB(middle_ - Vector3(10, 6, 10), Vector3(20, 14, 20))
	material_override = skins[file]
	return true


func write(i: int, small := 1.0) -> void:
	var b := Basis(turn[i])
	var s := size[i] * small
	var x := b.x * s.x
	var y := b.y * s.y
	var z := b.z * s.z
	var at := place[i]
	var k := i * 16
	buffer[k] = x.x
	buffer[k + 1] = y.x
	buffer[k + 2] = z.x
	buffer[k + 3] = at.x
	buffer[k + 4] = x.y
	buffer[k + 5] = y.y
	buffer[k + 6] = z.y
	buffer[k + 7] = at.y
	buffer[k + 8] = x.z
	buffer[k + 9] = y.z
	buffer[k + 10] = z.z
	buffer[k + 11] = at.z


func _process(delta: float) -> void:
	clock += delta
	if clock > life:
		many -= 1
		set_process(false)
		queue_free()
		return
	if clock > FLYING and clock < life - 1.5:
		return
	var small := clampf((life - clock) / 1.5, 0.0, 1.0)
	delta = minf(delta, 0.04)
	for i in place.size():
		var s := state[i]
		if s == 3:
			if small < 1.0:
				write(i, small)
			continue
		if s == 0:
			if clock < wait[i]:
				continue
			state[i] = 1
		var v := speed[i]
		v.y -= 9.8 * delta
		var at := place[i] + v * delta
		var off := Vector2(at.x - middle_.x, at.z - middle_.z)
		if off.length() > walls[posmod(roundi(atan2(-off.x, -off.y) / TAU * 12.0), 12)]:      # back from the wall
			v.x *= -0.3
			v.z *= -0.3
			at.x = place[i].x
			at.z = place[i].z
		var low := floor_ + size[i].z * 0.5 + 0.004
		if s == 2:
			turn[i] = turn[i].slerp(flat[i], minf(delta * 9.0, 1.0))
		else:
			turn[i] = Quaternion(axis[i], spin[i] * delta) * turn[i]
		if at.y < low and v.y < 0.0:
			at.y = low
			if s == 1:
				var up := Basis(turn[i]).z
				flat[i] = (Quaternion(up, Vector3.UP if up.y >= 0 else Vector3.DOWN) * turn[i]).normalized()
				state[i] = 2
				v = Vector3(v.x * 0.55, maxf(-v.y * 0.32, 0.9), v.z * 0.55)
			elif v.y < -1.6:
				v = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5)
			else:
				state[i] = 3
				turn[i] = flat[i]
				v = Vector3.ZERO
		speed[i] = v
		place[i] = at
		write(i)
	multimesh.buffer = buffer


func _exit_tree() -> void:
	if is_processing():
		many -= 1

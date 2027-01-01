extends RefCounted
## A face that speaks, blinks and looks. The curves of each line are the original's (tools/export_faces.py); a head of tools/newhead.py has a shape for each of its
## 19 faces, and four more: lids that go with the eyes, a smile, strain. A head without them moves by the bones, as in the original. A line without
## curves moves the jaw as loud as it is. Blinking and glances are not from the original.

const NEAR := 25.0
const REST := {"position": Vector3.ZERO, "turn": Quaternion.IDENTITY}
static var books := {}                                     # faces of each of the crew, and the lines
var skeleton: Skeleton3D
var bones := []                                            # number of the bone, its rest, and what each of the 19 faces does to it
var eyes := []
var heads: Array[MeshInstance3D] = []                      # those that have shapes
var more := PackedFloat32Array([0, 0, 0, 0, 0, 0])        # up, down, smile, strain; newer heads also: squint, frown
var mood := PackedFloat32Array([0, 0, 0, 0, 0])           # nobody holds still: left brow, right brow, smile, squint, frown, how they are now and where they go
var mood_to := PackedFloat32Array([0, 0, 0, 0, 0])
var mood_in := 0.0
var shown := PackedFloat32Array()
var asleep := false                                       # dead or stunned
var gape := 0.0                                           # a mouth held open for something else than words, 0 to 1
var strain := 0.0                                         # wanted: 0 to 1
var smile := 0.0
var weights := PackedFloat32Array()
var curves := []
var loud := PackedFloat32Array()                           # 25 values a second
var clock := -1.0
var long := 0.0
var blink := randf_range(0.5, 4.0)
var glance := Vector2.ZERO
var glance_in := 1.0
var nod := Vector3.ZERO                                    # degrees: nod, tilt, turn; the body gives them to the head
var idle := true
var lids := {}                                             # how far each lid has to go until the eye is shut (tools/lids.py)


static func book(content: String, name_: String) -> Variant:
	if not books.has(name_):
		var file := content.path_join("faces/%s.json" % name_)
		books[name_] = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	return books[name_]


func _init(s: Skeleton3D, content: String, who: String) -> void:
	var file := content.path_join("people/lids.json")
	if not books.has("lids"):
		books["lids"] = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else {}
	lids = books["lids"].get(who, {})
	skeleton = s
	weights.resize(19)
	shown.resize(19)
	for m in s.get_parent().find_children("*", "MeshInstance3D", true, false):
		if m.mesh and m.mesh is ArrayMesh and m.mesh.get_blend_shape_count() >= 23:
			heads.append(m)
	var faces: Variant = book(content, who)
	if faces == null:
		faces = book(content, "grey")
	for b in faces["bones"].size() if faces != null and heads.is_empty() else 0:
		var i := s.find_bone(faces["bones"][b])
		if i < 0 or String(faces["bones"][b]) == "BN-Head":
			continue
		var moves := []
		for f in faces["faces"].size():
			var v: Array = faces["faces"][f][b]
			var turn := Quaternion(v[3], v[4], v[5], v[6]).normalized()
			if turn.w < 0:
				turn = -turn
			var by := Vector3(v[0], v[1], v[2])
			if by.length() > 0.00005 or turn.w < 0.99999:
				moves.append([f, by, turn])
		if moves:
			bones.append([i, s.get_bone_rest(i).origin, s.get_bone_rest(i).basis.get_rotation_quaternion(), moves])
	for n in ["bn_left_eye", "bn_right_eye"]:
		var i := s.find_bone(n)
		if i >= 0:
			eyes.append([i, s.get_bone_rest(i).basis.get_rotation_quaternion()])


func speak(content: String, line: String, sound: AudioStreamWAV) -> void:
	var lines: Variant = book(content, "lines")
	curves = lines.get(line, []) if lines else []
	loud = PackedFloat32Array()
	long = sound.get_length()
	if curves.is_empty():
		loud = loudness(sound)
	clock = 0.0


## How loud a voice is, 25 times a second, from 0 to 1.
static func loudness(sound: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if sound.format != AudioStreamWAV.FORMAT_16_BITS:
		return out
	var data := sound.data
	var wide := 4 if sound.stereo else 2
	var part := int(sound.mix_rate / 25.0)
	var most := 0.0
	for i in int(data.size() / wide / part):
		var sum := 0.0
		for k in range(0, part, 12):
			sum += absf(data.decode_s16((i * part + k) * wide))
		out.append(sum)
		most = maxf(most, sum)
	for i in out.size():
		out[i] = clampf(out[i] / maxf(most, 1.0) * 1.5 - 0.12, 0.0, 1.0)
	return out


func hush() -> void:
	clock = -1.0


## A curve at a time, as the original's player reads it: held at both ends, a smooth step between keys.
static func value(c: Array, t: float) -> float:
	var n := c.size() / 2
	if n == 0:
		return 0.0
	if t <= c[0]:
		return c[1]
	if t >= c[n * 2 - 2]:
		return c[n * 2 - 1]
	var a := 0
	var b := n - 1
	while b - a > 1:
		var m := (a + b) / 2
		if c[m * 2] <= t:
			a = m
		else:
			b = m
	var f: float = (t - c[a * 2]) / maxf(c[b * 2] - c[a * 2], 0.001)
	return lerpf(c[a * 2 + 1], c[b * 2 + 1], f * f * (3.0 - 2.0 * f))


## Small movements of brows, lids and mouth: livelier while somebody talks, hardly there while they listen, none while they aim or lie down.
func feel(delta: float) -> void:
	mood_in -= delta
	if mood_in < 0:
		var talks := clock >= 0
		mood_in = randf_range(0.45, 1.3) if talks else randf_range(1.0, 3.4)
		var up := randf_range(0.05, 0.38) if randf() < (0.5 if talks else 0.22) else 0.0
		var odd := randf_range(0.55, 1.0)                        # never both sides alike
		mood_to = PackedFloat32Array([up, up * odd, randf_range(0.0, 0.07), randf_range(0.0, 0.32) if randf() < 0.5 else 0.0, randf_range(0.05, 0.3) if up == 0.0 and randf() < 0.35 else 0.0])
		if randf() < 0.5:
			mood_to[0] = up * odd
			mood_to[1] = up
	if asleep or strain > 0.1:
		mood_to.fill(0.0)
	for i in 5:
		mood[i] = lerpf(mood[i], mood_to[i], 1.0 - exp(-delta * 5.5))


func move(delta: float) -> void:
	if bones.is_empty() and heads.is_empty():
		return
	var want := PackedFloat32Array()
	want.resize(19)
	var look := glance
	var head := Vector3.ZERO
	if clock >= 0:
		clock += delta
		if clock > long + 0.2:
			hush()
		elif curves:
			for i in 19:
				want[i] = value(curves[i], clock * 1000.0)
			head = Vector3(value(curves[19], clock * 1000.0), value(curves[20], clock * 1000.0), value(curves[21], clock * 1000.0))
			look += Vector2(value(curves[22], clock * 1000.0), value(curves[24], clock * 1000.0))
		elif loud:
			var i := clampi(int(clock * 25.0), 0, loud.size() - 1)
			var shape := 0.5 + 0.5 * sin(clock * 9.0 + sin(clock * 5.3) * 2.0)      # now a wide mouth, now a round one
			want[3] = loud[i] * (0.45 + 0.55 * shape)
			want[14] = loud[i] * 0.5 * shape
			want[4] = loud[i] * (1.0 - shape) * 0.7
			head.x = loud[i] * 2.0
	if asleep:
		want.fill(0.0)
		want[17] = 0.94
		want[18] = 0.9
		want[14] = 0.35
		look = Vector2.ZERO
		blink = 1.0
	want[3] = maxf(want[3], gape)
	nod = nod.lerp(head, 1.0 - exp(-delta * 14.0))
	blink -= delta
	if blink < 0:
		var shut := 1.0 - absf(blink + 0.08) / 0.08
		want[17] = maxf(want[17], shut)
		want[18] = maxf(want[18], shut)
		if blink < -0.16:
			blink = randf_range(1.8, 5.5)
	glance_in -= delta
	if glance_in < 0:
		if heads:                                               # eyes rest on what they look at, with small jumps, and seldom go somewhere else
			var before := glance
			glance_in = randf_range(0.35, 1.9)
			glance = Vector2(randfn(0, 0.9), randfn(0, 0.5))
			if randf() < 0.14:
				glance = Vector2(randfn(0, 6.0), randfn(-1.0, 2.0))
			if glance.distance_to(before) > 4.0 and blink > 0.25 and randf() < 0.5:
				blink = 0.0                                      # a blink goes with a long way
		else:
			glance_in = randf_range(0.5, 2.6)
			glance = Vector2(randfn(0, 4.0), randfn(0, 1.6)) if randf() < 0.6 else Vector2.ZERO
	if heads:
		feel(delta)
		want[15] = maxf(want[15], mood[0])
		want[16] = maxf(want[16], mood[1])
	if heads.is_empty():
		want[17] *= float(lids.get("17", 1.0))
		want[18] *= float(lids.get("18", 1.0))
	var moved := false
	for i in 19:
		var to := want[i] if i >= 17 and not asleep else lerpf(weights[i], want[i], 1.0 - exp(-delta * 40.0))
		if absf(to) < 0.002:
			to = 0.0
		if to != weights[i]:
			weights[i] = to
			moved = true
	if heads:
		want[17] = minf(want[17], 1.0)
		want[18] = minf(want[18], 1.0)
		var soon := 1.0 - exp(-delta * 9.0)
		var other := [clampf(look.y / 14.0, 0.0, 1.0), clampf(-look.y / 14.0, 0.0, 1.0), maxf(smile, mood[2]), strain, mood[3], mood[4]]
		for i in 6 if heads[0].get_blend_shape_count() >= 25 else 4:
			var to: float = lerpf(more[i], other[i], soon)
			if absf(to - more[i]) > 0.0005:
				more[i] = to
				for m in heads:
					m.set_blend_shape_value(19 + i, to)
	for e in eyes:
		skeleton.set_bone_pose_rotation(e[0], e[1] * Quaternion.from_euler(Vector3(deg_to_rad(clampf(look.y, -12, 12)), deg_to_rad(clampf(look.x, -20, 20)), 0)))
	if not moved:
		return
	if heads:
		for i in 19:
			if weights[i] != shown[i]:
				shown[i] = weights[i]
				for m in heads:
					m.set_blend_shape_value(i, weights[i])
		return
	for b in bones:
		var at: Vector3 = b[1]
		var turn := Quaternion.IDENTITY
		for m in b[3]:
			var w := weights[m[0]]
			if w > 0:
				at += m[1] * w
				turn *= Quaternion(m[2].get_axis(), m[2].get_angle() * w) if m[0] >= 17 and w > 1.0 and m[2].get_angle() > 0.001 else Quaternion.IDENTITY.slerp(m[2], minf(w, 1.0))
		skeleton.set_bone_pose_position(b[0], at)
		skeleton.set_bone_pose_rotation(b[0], b[2] * turn)

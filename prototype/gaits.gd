extends RefCounted
## What a walk or a run of the original really does: how fast its feet go over the ground, which way, and where in the clip the left foot
## leads. With that a clip can run at the pace of the body, and one can follow another without a break in the step.

const CYCLES := ["run", "walk", "strafe"]


static func bone(skeleton: Skeleton3D, name_: String) -> int:
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).to_lower().replace("_", " ") == name_:
			return i
	return -1


## The place of a bone at a time of a clip, in the skeleton's space.
static func at(a: Animation, tracks: Dictionary, skeleton: Skeleton3D, chain: Array, t: float) -> Vector3:
	return pose(a, tracks, skeleton, chain, t).origin


static func pose(a: Animation, tracks: Dictionary, skeleton: Skeleton3D, chain: Array, t: float) -> Transform3D:
	var all := Transform3D()
	for b in chain:
		var rest := skeleton.get_bone_rest(b)
		var place: Vector3 = a.position_track_interpolate(tracks[b][0], t) if tracks[b][0] >= 0 else rest.origin
		var turn: Quaternion = a.rotation_track_interpolate(tracks[b][1], t) if tracks[b][1] >= 0 else rest.basis.get_rotation_quaternion()
		all *= Transform3D(Basis(turn), place)
	return all


## For each clip that goes in steps: speed (m/s), way (radians to the right of straight ahead), lead (part of the cycle at which the left
## foot is furthest ahead) and time. `to_body` takes the skeleton's space into the body's, which looks along -z.
static func measure(legs: AnimationPlayer, skeleton: Skeleton3D, to_body: Transform3D) -> Dictionary:
	var out := {}
	var chains := []
	for side in ["l", "r"]:
		var b := bone(skeleton, "bip01 %s toe0" % side)
		if b < 0:
			b = bone(skeleton, "bip01 %s foot" % side)
		if b < 0:
			return out
		var chain := []
		while b >= 0:
			chain.push_front(b)
			b = skeleton.get_bone_parent(b)
		chains.append(chain)
	var hips := []
	for b in chains[0]:
		hips.append(b)
		if skeleton.get_bone_name(b).to_lower().replace("_", " ") == "bip01 pelvis":
			break
	for n in legs.get_animation_list():
		var low := String(n).to_lower()
		if not CYCLES.any(func(c): return low.contains(c)):
			continue
		var a := legs.get_animation(n)
		var tracks := tracks_of(a, skeleton)
		if not chains[0].any(func(b): return tracks[b][0] >= 0 or tracks[b][1] >= 0):
			continue                                          # an upper-body clip only: no foot of its own to measure
		var frames := maxi(int(round(a.length * 30.0)), 2)
		var places := []
		for chain in chains:
			var list := []
			for i in frames + 1:
				list.append(to_body * at(a, tracks, skeleton, chain, a.length * i / frames))
			places.append(list)
		# Some clips end one picture before they begin again. Without the time between, each round would jump.
		if places[0][0].distance_to(places[0][-1]) > 0.35 * places[0][-1].distance_to(places[0][-2]) and places[0][0].distance_to(places[0][-1]) > 0.01:
			a.length += 1.0 / 30.0
		else:
			for list in places:
				list.pop_back()
		var count: int = places[0].size()
		var step: float = a.length / count
		even(a, count)
		var off := centre(a, count, tracks, skeleton, hips, to_body)
		for k in 2:
			for i in count:
				places[k][i] = to_body * at(a, tracks, skeleton, chains[k], i * step)
		var over := []                                            # feet that stand, as seen from the body: two lists of speeds
		var bears := []                                           # and when each of them stands
		for list in places:
			var low_y: float = list.map(func(p): return p.y).min()
			var on := []
			for i in count:
				var p: Vector3 = list[i]
				var q: Vector3 = list[(i + 1) % count]
				if p.y < low_y + 0.035 and q.y < low_y + 0.035:
					over.append(-Vector2(q.x - p.x, q.z - p.z) / step)
				on.append(p.y < low_y + 0.03)
			bears.append(one(on))
		if over.is_empty():
			continue
		var speed := Vector2(middle(over.map(func(v): return v.x)), middle(over.map(func(v): return v.y)))
		var ahead := speed.normalized()
		var wave := Vector2.ZERO
		for i in count:
			var d: Vector3 = places[0][i] - places[1][i]
			wave += Vector2.from_angle(TAU * i / count) * Vector2(d.x, d.z).dot(ahead)
		var highs := range(count).map(func(i): return (to_body * at(a, tracks, skeleton, hips, a.length * i / count)).y)
		out[n] = {"places": places, "off": off, "high": highs.reduce(func(x, y): return x + y) / count, "bob": highs.max() - highs.min(), "speed": speed.length(), "way": atan2(speed.x, -speed.y), "lead": wave.angle() / TAU, "time": a.length, "bears": bears, "low": minf(places[0].map(func(p): return p.y).min(), places[1].map(func(p): return p.y).min())}
	return out


## Who only stands rocks in the original's clips: the head goes 2 cm forwards and back every two seconds, and shifting knees take the hips up and down.
## Around the middle of each clip little of that is left: the legs stand still, the back and the head move a quarter as far. The arms keep half, both
## sides alike, so that they breathe and what they hold stays in the hands. The pose itself is the clip's own.
const STEADY := {"spine": 0.25, "neck": 0.25, "head": 0.25, "clavicle": 0.5, "arm": 0.5, "twist": 0.5, "hand": 0.5, "bip01 pelvis": 0.0, "thigh": 0.0, "calf": 0.0, "foot": 0.0, "toe": 0.0}

static func steady(legs: AnimationPlayer) -> void:
	for n in legs.get_animation_list():
		var low := String(n).to_lower()
		if not low.ends_with("passive_idle") and not low.ends_with("com_idle") or low.contains("haaken"):
			continue
		var a := legs.get_animation(n)
		var count := maxi(int(round(a.length * 30.0)), 2)
		for t in a.get_track_count():
			var kind := a.track_get_type(t)
			var b := String(a.track_get_path(t)).get_slice(":", 1).to_lower().replace("_", " ")
			if not b.begins_with("bip01") or a.track_get_key_count(t) < 2:
				continue
			if kind == Animation.TYPE_POSITION_3D:
				var mid := Vector3.ZERO
				for i in count:
					mid += a.position_track_interpolate(t, a.length * i / count) / count
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, mid)
			elif kind == Animation.TYPE_ROTATION_3D:
				var part := STEADY.keys().filter(func(x): return b.contains(x))
				if part.is_empty() and b != "bip01":
					continue
				var keep: float = STEADY[part[0]] if part else 0.0
				var first := a.rotation_track_interpolate(t, 0.0)
				var sum := Vector4.ZERO
				for i in count:
					var q := a.rotation_track_interpolate(t, a.length * i / count)
					sum += Vector4(q.x, q.y, q.z, q.w) * (1.0 if q.dot(first) >= 0.0 else -1.0)
				sum = sum.normalized()
				var middle_ := Quaternion(sum.x, sum.y, sum.z, sum.w)
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, middle_.slerp(a.track_get_key_value(t, k), keep).normalized())


## Some clips carry the body ahead of its place or let it run away and come back. The game moves the body, so the clip must not: the hips are
## put over the middle, and only a small sway is left. Says how far off they were: the middle, and the way from one end to the other.
static func centre(a: Animation, count: int, tracks: Dictionary, skeleton: Skeleton3D, hips: Array, to_body: Transform3D) -> Array:
	var t := -1
	var over := Transform3D.IDENTITY                              # what is above the bone that moves
	var carrier := -1
	for b in hips:
		if tracks[b][0] >= 0:
			t = tracks[b][0]
			carrier = b
			break
	if t < 0:
		return [Vector3.ZERO, Vector3.ZERO]
	var chain := hips.slice(0, hips.find(carrier))
	var at_ := []
	for i in count:
		at_.append(to_body * at(a, tracks, skeleton, hips, a.length * i / count))
	var low: Vector3 = at_[0]
	var top: Vector3 = at_[0]
	var mean := Vector3.ZERO
	for p in at_:
		low = low.min(p)
		top = top.max(p)
		mean += p / count
	var keep := Vector3(minf(1.0, 0.07 / maxf(top.x - low.x, 0.001)), 1.0, minf(1.0, 0.07 / maxf(top.z - low.z, 0.001)))
	for i in count:
		over = to_body * pose(a, tracks, skeleton, chain, a.length * i / count) if chain else to_body
		var p: Vector3 = at_[i]
		var want := Vector3((p.x - mean.x) * keep.x, p.y, (p.z - mean.z) * keep.z)
		var k := a.track_find_key(t, a.length * i / count, Animation.FIND_MODE_APPROX)
		a.track_set_key_value(t, k, a.track_get_key_value(t, k) + over.basis.inverse() * (want - p))
	return [mean, top - low]


## One stand in each round: short gaps closed, and of several pieces the longest.
static func one(on: Array) -> Array:
	var n := on.size()
	var out := on.duplicate()
	for i in n:
		if not on[i] and on[(i + n - 1) % n] and (on[(i + 1) % n] or on[(i + 2) % n]):
			out[i] = true
			if not on[(i + 1) % n]:
				out[(i + 1) % n] = true
	if not out.has(false):
		return out
	var best := 0
	var from := 0
	for i in n:
		if out[i] and not out[(i + n - 1) % n]:
			var l := 0
			while out[(i + l) % n]:
				l += 1
			if l > best:
				best = l
				from = i
	return range(n).map(func(i): return posmod(i - from, n) < best)


static func middle(list: Array) -> float:
	list.sort()
	return list[list.size() / 2]


## How long two steps take somebody who goes this fast: a walk is slow and grows quicker, a run is quick from the start.
static func rhythm(speed: float, runs: bool) -> float:
	if runs:
		return remap(clampf(speed, 2.0, 6.0), 2.0, 6.0, 0.75, 0.6)
	return remap(clampf(speed, 0.6, 2.4), 0.6, 2.4, 1.24, 0.8)


## The clips have 30 pictures a second, with some left out and small jolts between them. This makes a round of even, slightly softened
## pictures with a curve through them, the last joined to the first.
static func even(a: Animation, count: int) -> void:
	var step := a.length / count
	for t in a.get_track_count():
		var kind := a.track_get_type(t)
		if kind != Animation.TYPE_POSITION_3D and kind != Animation.TYPE_ROTATION_3D or a.track_get_key_count(t) < 2:
			continue
		var raw := []
		for i in count:
			raw.append(a.position_track_interpolate(t, i * step) if kind == Animation.TYPE_POSITION_3D else a.rotation_track_interpolate(t, i * step))
		for k in range(a.track_get_key_count(t) - 1, -1, -1):
			a.track_remove_key(t, k)
		for i in count:
			var b: Variant = raw[(i + count - 1) % count]
			var c: Variant = raw[(i + 1) % count]
			if kind == Animation.TYPE_POSITION_3D:
				a.position_track_insert_key(t, i * step, raw[i] * 0.6 + (b + c) * 0.2)
			else:
				a.rotation_track_insert_key(t, i * step, raw[i].slerp(b.slerp(c, 0.5), 0.4).normalized())
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		a.track_set_interpolation_loop_wrap(t, true)


static func tracks_of(a: Animation, skeleton: Skeleton3D) -> Dictionary:
	var tracks := {}
	for b in skeleton.get_bone_count():
		tracks[b] = [-1, -1]
	for t in a.get_track_count():
		var b := skeleton.find_bone(String(a.track_get_path(t)).get_slice(":", 1))
		if b >= 0 and a.track_get_type(t) == Animation.TYPE_POSITION_3D:
			tracks[b][0] = t
		elif b >= 0 and a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			tracks[b][1] = t
	return tracks


static func chain_to(skeleton: Skeleton3D, b: int) -> Array:
	var chain := []
	while b >= 0:
		chain.push_front(b)
		b = skeleton.get_bone_parent(b)
	return chain


## How high the balls of the feet are over the lowest point of the boots, and how high that point is over the ground, in a standing clip.
static func sole(legs: AnimationPlayer, clip: String, skeleton: Skeleton3D, meshes: Array, to_body: Transform3D) -> Vector2:
	var a := legs.get_animation(clip)
	var tracks := tracks_of(a, skeleton)
	var toe := INF
	var low := INF
	for side in ["l", "r"]:
		var t := bone(skeleton, "bip01 %s toe0" % side)
		if t < 0:
			return Vector2(0.05, 0.0)
		toe = minf(toe, (to_body * pose(a, tracks, skeleton, chain_to(skeleton, t), 0.0).origin).y)
	var known := {}
	for m in meshes:
		if m.skin == null:
			continue
		for s in m.mesh.get_surface_count():
			var d: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
			var j: PackedInt32Array = d[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = d[Mesh.ARRAY_WEIGHTS]
			var each := j.size() / maxi(v.size(), 1)
			for i in v.size():
				var best := 0
				for k in each:
					if w[i * each + k] > w[i * each + best]:
						best = k
				var bind := j[i * each + best]
				if not known.has([m, bind]):
					var b: int = m.skin.get_bind_bone(bind)
					if b < 0:
						b = skeleton.find_bone(m.skin.get_bind_name(bind))
					var name_ := skeleton.get_bone_name(b).to_lower()
					known[[m, bind]] = to_body * pose(a, tracks, skeleton, chain_to(skeleton, b), 0.0) * m.skin.get_bind_pose(bind) if name_.contains("toe") or name_.contains("foot") else null
				if known[[m, bind]] != null:
					low = minf(low, (known[[m, bind]] * v[i]).y)
	return Vector2(toe - low, low) if low < INF else Vector2(0.05, 0.0)

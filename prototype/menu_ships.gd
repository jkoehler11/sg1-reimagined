extends Node3D
## The two scenes with ships of the prologue, behind the main menu: Anubis's mothership passes over our heads and goes on to the world, and later she lies over it while her
## gliders leave and the world burns. In the prologue each lasts fifteen seconds, here as long as title.gd shows it, so the ship slows down and the wings come again and again.
## The gate room stands still meanwhile, and is not heard. Test: SG1_TITLE=M00 SG1_SKIES=1 photographs both every few seconds and says what a picture costs, 2 only the second, 3 each once and then the gate room and the options.

const Space := preload("res://space.gd")
const FAR := Vector3(0, 6000, 0)                            # as in the prologue: far above everything else
const WITH := [[[84, -22, -8], [122, 2, 34], [96, -40, -66], [160, -16, -40], [26, 14, -98], [-70, 10, -52]],
	[[84, -14, -34], [62, 20, -96], [122, 8, -120], [-46, 26, -110], [20, -22, -150], [158, -10, -190]]]
var main: Node3D
var space: Space
var scene := -1                                            # 0: over our heads, 1: over the world, -1: not shown
var clock := 0.0
var ship: Node3D
var escorts := []
var wings := []                                            # of three: [node, way, speed]
var next_wing := 0.0
var wing := 0
var next_bomb := 0.0
var eye_at := Vector3.ZERO
var heard := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	space = Space.new()
	space.main = main
	space.position = FAR
	add_child(space)
	ship = space.craft("flagship")
	for i in 6:
		escorts.append(space.craft("hatak"))
	for i in 24:                                            # eight wings; who is far away comes back from behind
		wings.append([space.craft("alkesh" if i % 6 == 5 else "glider"), Vector3.FORWARD, 0.0])
	show_(-1)


## Behind the loading screen: the first picture of a scene makes its shaders, which would be seen as a jolt.
func warm() -> void:
	for n in 2:
		show_(n, true)
		for i in 3:
			_process(0.5)
			await get_tree().process_frame
	show_(-1)


func show_(which: int, still := false) -> void:
	hush()
	scene = which
	clock = 0.0
	visible = which >= 0
	space.sun.visible = visible
	if which < 0:
		return
	space.eye.current = true
	wing = 0
	next_bomb = 2.0
	for w in wings:
		w[0].hide()
	var way := Vector3(0.21, -0.095, -1.0) if which == 0 else Vector3(0.0, 0.0, -1.0)
	put(ship, Vector3(-60, 44, 226) if which == 0 else Vector3(-24, 11, -8), way)
	for i in escorts.size():
		var p: Array = WITH[which][i]
		put(escorts[i], ship.position + Vector3(p[0], p[1], p[2]), way.normalized().rotated(Vector3.UP, 0.05 * sin(i * 2.4)))
	space.eye.position = Vector3(-46, 21, 150) if which == 0 else Vector3(38, 20, 78)
	eye_at = Vector3(20, -4, -60) if which == 0 else Vector3(-56, -13, -120)      # further left than in the prologue: the menu covers the right
	next_wing = 14.0 if which == 0 else 1.0
	space.planet.set_shader_parameter("war", 0.0)
	if still:
		return
	hum("mothership_extidle1", -17.0, 0.55)
	if which == 0:
		sound("mothership_flyby1", -9.0, 0.75, 1.6)


func put(what: Node3D, at: Vector3, way: Vector3) -> void:
	what.position = at
	what.basis = Basis.looking_at(way.normalized(), Vector3.UP).scaled_local(what.scale)


func _process(delta: float) -> void:
	if scene < 0:
		return
	clock += delta
	var eye := space.eye
	if scene == 0:
		var fast := 2.6 + 25.4 * exp(-maxf(clock - 3.0, 0.0) / 6.5)      # as in the prologue until she is over us, then she takes her time
		var along := -ship.basis.z.normalized()
		ship.position += along * fast * delta
		for e in escorts:
			e.position += -e.basis.z.normalized() * fast * delta
		eye.position += Vector3(2.2, -0.4, -3.0) * (0.25 + 0.75 * exp(-clock / 8.0)) * delta
		eye_at = eye_at.lerp(ship.position + Vector3(14, -6, -30), (1.0 - exp(-delta / 9.0)) * smoothstep(6.0, 20.0, clock))
	else:
		ship.position.z -= 0.35 * delta
		for e in escorts:
			e.position += -e.basis.z.normalized() * 0.45 * delta
		eye.position += Vector3(-0.8, 0.3, -2.4) * (0.16 + 0.84 * exp(-clock / 7.0)) * delta
		space.planet.set_shader_parameter("war", smoothstep(1.8, 24.0, clock))
		if clock > next_bomb:
			next_bomb = clock + randf_range(1.0, 3.2)
			sound(["m21_distant_explode6", "m21_distant_explode5", "m10_explosiondistant1", "m08_bombs_01"].pick_random(), randf_range(-21.0, -13.0), randf_range(0.55, 0.85))
	if clock > next_wing:
		next_wing = clock + (randf_range(7.0, 12.0) if scene == 0 else 1.1 if wing % 8 < 7 else randf_range(6.0, 9.0))
		leave()
	for w in wings:
		w[0].position += w[1] * w[2] * delta


## The next three leave the mothership, or come from behind us, close by.
func leave() -> void:
	var near := scene == 0 or wing % 8 in [3, 6]
	var side := -7.0 if wing % 2 else 5.5
	for i in 3:
		var w: Array = wings[(wing % 8) * 3 + i]
		var ahead := 1.0 if i == 1 else 0.0                     # the one in the middle flies ahead
		var from_ := ship.position + Vector3(8.0 + wing % 3 * 5.0 + i * 1.9, -5.0 - (wing % 2) * 2.6 - ahead * 0.7, 20.0 - ahead * 1.7)
		if near:
			from_ = space.eye.position + Vector3(side + i * 2.6, 4.2 + ahead * 0.5 + (wing % 3) * 0.4, 16.0 - ahead * 3.0)
		w[1] = Vector3(-0.17 + 0.03 * (wing % 3), -0.2 - 0.02 * (wing % 4), -1.0).normalized()
		w[2] = 13.0 + wing % 3 * 1.6
		put(w[0], from_, w[1])
		w[0].show()
	if near:
		sound("glider_flyby1" if wing % 2 else "glider_flyby4", -17.0, 0.95, 0.5)
	wing += 1


func sound(name_: String, loud: float, pitch: float, from_ := 0.0, for_ever := false) -> void:
	var s := AudioStreamPlayer.new()
	s.stream = main.sound_named(name_)
	if not s.stream:
		s.free()
		return
	if for_ever:
		s.stream = s.stream.duplicate()
		s.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.stream.loop_end = int(s.stream.get_length() * s.stream.mix_rate)
	s.bus = "Effects"
	s.pitch_scale = pitch
	s.volume_db = -50.0 if for_ever else loud + main.evened(name_)
	add_child(s)
	s.finished.connect(s.queue_free)
	s.play(from_)
	if for_ever:
		s.create_tween().tween_property(s, "volume_db", loud + main.evened(name_), 2.0).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	heard.append(s)


func hum(name_: String, loud: float, pitch: float) -> void:
	sound(name_, loud, pitch, 0.0, true)


func hush() -> void:
	for s in heard:
		if is_instance_valid(s):
			var t: Tween = s.create_tween()
			t.tween_property(s, "volume_db", -60.0, 0.5)
			t.tween_callback(s.queue_free)
	heard.clear()

extends "res://briefing.gd"
## Before the tutorial: Anubis takes another world, his First Prime has doubts, and SG-1 comes home under fire with O'Neill hurt - which is why Dr. Fraiser
## has him in the infirmary when the tutorial begins. The original recorded this (Speech/prologue_Final, scenes 2, 8 and 9 of 11) and has no map for it.
## The voices are its own, and so are the throne room (from M20D, where Anubis has it at the end of the game), the gate room, the people and the ships.
## Who stands where, the cameras and what is seen of space are new. Space or A skips one part at a time.
## PROLOGUE plays the first two parts, HOMECOMING the third. Tests: SG1_MAP=PROLOGUE or HOMECOMING, with the variables of brief_test.gd.

const Figure := preload("res://figure.gd")
const Space := preload("res://space.gd")
const THRONE := {"anubis": [5480, 7728], "prime": [4976, 7728], "kull_a": [5330, 7440], "kull_b": [5330, 8016]}
const DOOR := [4000, 7728]
const ROOM := {
	"hall": [[4260, 7690, 3600], [5480, 7735, 3535], 44.0, [110, 10, -10]],
	"over": [[5690, 7850, 3735], [4900, 7710, 3470], 46.0, [-20, -40, 0]],
	"side": [[4775, 7650, 3500], [5480, 7760, 3540], 46.0, [25, 12, 0]],
}
const HOME := {
	"alarm": [[2181, 3300, -7370], [2181, 879, -7300], 50.0, [0, -90, 0]],
	"ramp": [[2005, 1905, -7555], [2170, 1100, -7370], 58.0, [30, -30, 0]],
	"burst": [[1836, 1974, -7512], [2150, 1000, -7265], 68.0, [-14, 40, 22]],
	"through": [[2330, 1930, -7470], [2175, 1100, -7400], 46.0, [-14, 40, 0]],
	"low": [[2330, 2230, -7600], [2170, 1000, -7360], 46.0, [-20, -30, 6]],
	"iris": [[2181, 2050, -7420], [2181, 879, -7270], 44.0, [0, -70, 0]],
	"wide": [[2560, 2745, -7400], [2205, 2100, -7612], 46.0, [-55, -40, -12]],
}
const FAR := Vector3(0, 6000, 0)                            # where space is: far above the throne room, a tenth of its true size
const REPORT := [
	["prol_08_a_firstprimeofanubis", "prime", "anubis", [["prime", 0]]],
	["prol_08_b_anubis", "anubis", "prime", [["anubis<", 4.6], ["over", 3.6], ["anubis<", 0]]],
	["prol_08_c_firstprimeofanubis", "prime", "anubis", [["prime<", 5.2], ["side", 0]]],
	["prol_08_d_anubis", "anubis", "prime", [["anubis<", 0]]],
	["prol_08_e_firstprimeofanubis", "prime", "anubis", [["prime", 0]]],
]
var space: Space                                           # only the scenes that show it make it (HOMECOMING does not)
var eye: Camera3D                                          # the camera of what is seen of space
var ship: Node3D
var escorts := []                                          # her Ha'taks
var fleet := []                                            # who flies: node, way, speed
var outside := false                                       # whether space is shown
var eye_way := Vector3.ZERO
var eye_at := Vector3.ZERO                                 # what it looks at
var red := []
var far := []                                              # what is to be heard outside

func _ready() -> void:
	set_up()
	views = ROOM if main.staged == "PROLOGUE" else HOME
	if main.staged == "PROLOGUE":
		main.player.hide()
		main.player.process_mode = Node.PROCESS_MODE_DISABLED
		main.player.collision_layer = 0
		court()
		heaven()
	else:
		base()
	while not main.begun:
		await get_tree().process_frame
	main.music.ask_piece("IMusicActorA")
	main.music.ask_mood(1 if main.staged == "PROLOGUE" else 3, true)
	for part in ([attack, report] if main.staged == "PROLOGUE" else [homecoming]):
		mission.skip = false
		act += 1
		await part.call()
	mission.skip = false
	hush(1.0)
	await dark("")
	shot = "card"
	lead_to("HOMECOMING" if main.staged == "PROLOGUE" else "M00")

# ---- one: a world falls

func attack() -> void:
	outer(Vector3(-46, 21, 150), Vector3(20, -4, -60), Vector3(2.2, -0.4, -3.0))
	main.screen.fade(0.0, 2.2)
	fly(ship, Vector3(-60, 44, 226), Vector3(0.21, -0.095, -1.0), 28.0)      # close over our heads
	escort([[84, -22, -8], [122, 2, 34], [96, -40, -66], [160, -16, -40], [26, 14, -98], [-70, 10, -52]], 28.0)
	hum("mothership_extidle1", -9.0, 0.55)
	hear("mothership_flyby1", 1.0, 0.75, 0.0, null, 1.6)            # loudest when she is right above us
	hear("m15_shipflyby1", -3.0, 0.62, 3.4)                        # those that go with her
	hear("m15_shipflyby1", -6.0, 0.8, 5.2)
	await mission.pause(13.4)                                  # long enough to see her go on to the world
	main.music.ask_mood(3)                                      # it takes a bar or two to get there: to the moment when they leave for the ground
	await mission.pause(1.0)
	inner("hall")
	hear("m20a_musicstab4", -3.0)
	await mission.pause(1.6)
	await talk([["prol_02_a_anubis", "anubis", "kull_a", [["anubis", 0]]]])
	await mission.pause(0.4)
	if mission.skip:
		await dark("")
		return
	outer(Vector3(38, 20, 78), Vector3(-6, -14, -120), Vector3(-0.8, 0.3, -2.4))
	fly(ship, Vector3(-24, 11, -8), Vector3(0.0, 0.0, -1.0), 0.5)
	escort([[84, -14, -34], [62, 20, -96], [122, 8, -120], [-46, 26, -110], [20, -22, -150], [158, -10, -190]], 0.7)
	launch()
	create_tween().tween_property(space.planet, "shader_parameter/war", 1.0, 13.0).set_delay(1.8)
	hum("mothership_extidle1", -11.0, 0.55)
	bombs(3.0, 0.75)
	await mission.pause(12.0)
	main.music.ask_mood(1)
	await mission.pause(3.5)
	hush(1.0)
	await dark("")

## The Ha'taks that go with her: where each is, seen from the mothership.
func escort(places: Array, speed: float) -> void:
	var way := -ship.basis.z.normalized()
	while escorts.size() < places.size():
		escorts.append(craft("hatak"))
	for i in places.size():
		var p := Vector3(places[i][0], places[i][1], places[i][2])
		escorts[i].scale = Vector3.ONE * Space.SIZE["hatak"]
		fly(escorts[i], ship.position + p, way.rotated(Vector3.UP, 0.05 * sin(i * 2.4)), speed)

## Gliders and Al'kesh leave the mothership for the ground, in wings of three.
func launch() -> void:
	for i in 42:
		var big := i % 6 == 5
		var s: Node3D = craft("alkesh" if big else "glider")
		var wing := i / 3
		var first := 1.0 if i % 3 == 1 else 0.0                 # the one in the middle flies ahead
		var from_ := ship.position + Vector3(8.0 + wing % 3 * 5.0 + (i % 3) * 1.9, -5.0 - (wing % 2) * 2.6 - first * 0.7, 26.0 + wing * 9.0 + first * -1.7)
		var near := wing in [4, 7, 12]                          # these come from behind us, close by
		if near:
			from_ = eye.position + Vector3((5.5 if wing == 7 else -7.0) + (i % 3) * 2.6, 4.2 + first * 0.5 + wing * 0.12, 16.0 + (wing - 4) * 11.0 - first * 3.0)
		fly(s, from_, Vector3(-0.17 + 0.03 * (wing % 3), -0.2 - 0.02 * (wing % 4), -1.0), 13.0 + wing % 3 * 1.6)
		if i % 3 == 1:                                          # each wing is heard once, those that pass us when they do
			if near:
				hear("glider_flyby4" if wing == 7 else "glider_flyby1", -6.0, 0.95, {4: 0.0, 7: 1.7, 12: 6.4}[wing], s, 0.5)
			else:
				hear("glider_flyby%d" % (2 + wing % 2), -2.0, 0.85 + 0.05 * (wing % 4), 0.6 + wing * 0.85, s)

# ---- two: the First Prime

func report() -> void:
	space.planet.set_shader_parameter("war", 1.0)
	for f in fleet:
		f[0].visible = f[0] == ship or f[0] in escorts
	outer(Vector3(-64, 30, 96), Vector3(12, -14, -90), Vector3(1.6, 0.3, 0.0))
	fly(ship, Vector3(-14, 2, -16), Vector3(0.2, 0.0, -1.0), 0.8)
	escort([[74, 6, 8], [96, -12, -58], [-58, 14, -46], [40, 24, -104], [138, 16, -132], [-8, -24, -120]], 0.9)
	main.music.ask_mood(1)                                      # also when the attack was skipped
	hum("mothership_extidle1", -9.0, 0.55)
	hum("m08_mothership_idle", -14.0, 0.8)
	bombs(0.8, 1.3)
	light_()
	await mission.pause(4.6)
	var prime: Node3D = main.person("prime")
	inner("hall")
	prime.look_point = main.person("anubis").global_position + Vector3.UP * 1.5
	prime.travel(floor_at(THRONE["prime"]))
	await mission.pause(4.4)
	show_("side")
	await mission.pause(1.4)
	prime.crouched = true                                       # on one knee before his god
	main.say("metalimpact2", prime.global_position, -16.0, 0.7, 0.0, 6.0)      # his armour on the floor
	await mission.pause(1.2)
	await talk(REPORT)
	prime.crouched = false
	prime.look_point = null
	show_("over")
	prime.travel(floor_at(DOOR))
	await mission.pause(2.4)
	if mission.skip:
		return
	outer(Vector3(-40, 12, 60), Vector3(0, 0, -40), Vector3(1.0, 0.2, 0.0))
	fly(ship, Vector3(-10, 0, -30), Vector3(0.62, 0.12, -1.0), 2.0)
	escort([[64, 8, 34], [86, -10, -40], [-58, 14, -46], [40, 24, -104], [138, 16, -132], [-8, -24, -120]], 2.0)
	hum("mothership_extidle1", -8.0, 0.6)
	hear("teltakstart2", -2.0, 0.75, 0.0, null, 0.4)                # the engines gather
	await mission.pause(2.2)
	away()
	await mission.pause(2.0)

## Off faster than light: the ship is drawn out, a flash, and it is gone.
func away() -> void:
	for i in escorts.size():
		leap(escorts[i], 0.12 * i, 34.0)
	leap(ship, 0.55, 150.0)
	hear("m21_beam_start", -5.0, 0.62)                              # rises to the flash

func leap(who: Node3D, after: float, glare: float) -> void:
	for f in fleet:
		if f[0] == who:
			create_tween().tween_method(func(v: float): f[2] = v, 2.0, 420.0, 0.75).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN).set_delay(after)
	var t := create_tween()
	t.tween_property(who, "scale", who.scale * Vector3(1.6, 1.4, 6.0), 0.75).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN).set_delay(after)
	t.tween_callback(func():
		who.hide()
		if who == ship:
			hush(0.3)
			hear("mothership_impact1", -7.0, 0.7)
		else:
			hear("m21_swoosh3", -11.0, randf_range(0.42, 0.6))      # six of them, one close after the other
		space.flash(who.position, glare))

# ---- three: home

func homecoming() -> void:
	var gate: Node3D = main.gates.values()[0]
	gate.lit(5)
	show_("alarm")
	main.screen.fade(0.0, 1.0)
	alarm()
	gate.dial(9.0, 5)
	for i in 3:
		run_to("sg%d" % i, [[1960, 2150], [2400, 2130], [2560, 2330]][i], 0.2 + 0.35 * i)
	await mission.pause(2.4)
	if not mission.skip:
		show_("burst")
		gate.switch()
		await mission.pause(3.6)
	if mission.skip:
		return
	create_tween().tween_property(gate.glow, "light_energy", 1.0, 1.0)
	show_("ramp")
	come("carter", [2120, 2010], 0.0)
	shots_through(9.0)
	await mission.pause(2.3)
	come("jackson", [2350, 2160], 2.6)
	come("tealc", [2010, 2290], 4.4)
	main.person("carter").look_point = main.place([2181, GATE_AT, -7400])
	await talk([["prol_09_a_carter", "carter", "sg0", [["carter", 1.9], ["low", 0]]]])
	show_("through")
	var he: Node3D = main.player
	he.gait = "run"
	come("oneill", [2190, 1580], 0.0)
	await mission.pause(1.5)
	main.fx.flash(he.global_position + Vector3.UP, Color(1, 0.6, 0.2), 5.0, 0.2)
	main.say("staffimpact", he.global_position, -5.0)
	he.gait = "walk"                                            # that one hit
	await mission.pause(0.5)
	speaking = he
	await talk([["prol_09_b_oneill", "oneill", "carter", [["oneill", 0]]]])
	show_("iris")
	gate.moves.speed_scale = 1.7                                # somebody at the desk is in a hurry
	if not gate.closed_iris:
		gate.switch_iris()
	he.path = PackedVector3Array()
	he.crouched = true
	he.alertness = 0
	var she: Node3D = main.person("carter")
	she.gait = "run"
	she.alertness = 0                                           # no barrel at a wounded man's head
	she.travel(he.global_position + Vector3(-1.15, 0.0, 0.5))
	await mission.pause(2.7)
	main.music.ask_mood(1)
	for i in 4:                                                # what still comes is stopped by the iris
		thud(gate)
		await mission.pause([0.35, 0.6, 0.25, 0.7][i])
	she.look_point = he.global_position + Vector3.UP
	await mission.pause(0.5)
	await talk([["prol_09_c_carter", "carter", "oneill", [["carter", 0]]]])
	if gate.opened:
		gate.switch()
	he_looks.call_deferred(he, she)
	await talk([["prol_09_d_oneill", "oneill", "sg0", [["oneill<", 0]]]])      # seen from the soldier: beside Carter there is no room
	show_("wide")
	await mission.pause(2.0)

func he_looks(who: Node3D, at: Node3D) -> void:
	who.look_point = at.global_position + Vector3.UP * 1.5

func base() -> void:
	for who in [["carter", "p90"], ["jackson", "p90"], ["tealc", "staff"]]:
		member(who[0], who[0], who[1])
	main.player.kit = Arsenal.at_start()
	main.player.arm_now = "p90"
	main.player.take_up("p90")
	for i in 3:
		member("sg%d" % i, "soldier", "p90")
		var p: Node3D = main.person("sg%d" % i)
		p.put(floor_at([[1700, 2560], [2640, 2620], [2700, 2700]][i]) + Vector3.UP * 0.1)
	for who in ["oneill", "carter", "jackson", "tealc", "sg0", "sg1", "sg2"]:
		var p: Node3D = main.person(who)
		p.script_of = "briefing"
		p.gait = "run"
		p.alertness = 2
		p.crouched = false
		p.look_point = main.place([2181, GATE_AT, -7350])
	for who in ["oneill", "carter", "jackson", "tealc"]:
		main.person(who).hide()

func run_to(who: String, at: Array, after: float) -> void:
	await mission.pause(after)
	var p: Node3D = main.person(who)
	if p:
		await p.travel(floor_at(at))
		p.crouched = who == "sg0"

## Out of the water, and down the ramp.
func come(who: String, at: Array, after: float) -> void:
	await mission.pause(after)
	var p: Node3D = main.person(who)
	if not p or mission.skip:
		return
	p.put(main.place([2181 + randf_range(-40, 40), GATE_AT + 25, -7400]))
	p.rotation.y = PI
	p.velocity = Vector3(0, 0, 3.5)
	p.show()
	main.say("stargate_puddle_thru", p.global_position + Vector3.UP, -8.0, randf_range(0.94, 1.06), 0.0, 9.0)
	main.gates.values()[0].touched()
	await p.travel(floor_at(at))

## The Jaffa on the other side go on shooting. Nobody stands where these fly.
func shots_through(time: float) -> void:
	while time > 0 and not mission.skip:
		var gate: Node3D = main.gates.values()[0]
		if gate.closed_iris:
			break
		var from_ := main.place([2181 + randf_range(-150, 150), GATE_AT + 12, -7242 + randf_range(-20, 170)]) as Vector3
		var to_ := main.place([[1500, 1650, 2750, 2880].pick_random(), 2600, randf_range(-7330, -7100)]) as Vector3
		bolt_from(from_, (to_ - from_).normalized())
		gate.touched()
		var wait := randf_range(0.25, 1.0)
		time -= wait
		await mission.pause(wait)

func bolt_from(at: Vector3, way: Vector3) -> void:
	var b := Node3D.new()
	b.set_script(load("res://bolt.gd"))
	b.main = main
	b.team = 1
	b.way = way
	b.speed = 24.0
	b.damage = 0.0
	main.add_child(b)
	b.global_position = at
	main.say("stafffire", at, -6.0, randf_range(0.94, 1.05), 0.0, 14.0)

func thud(gate: Node3D) -> void:
	var at: Vector3 = gate.global_position + Vector3(randf_range(-1.6, 1.6), randf_range(-1.6, 1.6), 0.3)
	main.say("metalimpact%d" % randi_range(1, 3), at, 2.0, randf_range(0.32, 0.45), 0.0, 20.0)
	main.fx.flash(at, Color(1.0, 0.75, 0.45), 2.5, 0.12)
	main.fx.spark(at, Color(1.0, 0.7, 0.35), 0.03, 10, 3.0, Vector3(0, 0, 1))

## Red light that goes round, as long as the scene lasts.
func alarm() -> void:
	klaxon()
	for at in [[1700, 1500, -7250], [2660, 1500, -7250], [2181, 2700, -7180]]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.08, 0.04)
		l.omni_range = 14.0
		l.light_energy = 0.0
		l.position = main.place(at)
		add_child(l)
		red.append(l)

# ---- the throne room

func court() -> void:
	main.shown("SE_AdvExplosiveMeshActor1", false)             # the statue that stands in for Anubis on the original's map
	for who in ["anubis", "kull_a", "kull_b"]:
		var f := Node3D.new()
		f.set_script(Figure)
		f.main = main
		f.file = who.get_slice("_", 0)
		f.clip = "staff_passive_idle" if who == "anubis" else ""
		main.add_child(f)
		f.global_position = floor_at(THRONE[who])
		f.rotation.y = PI / 2                                    # towards the door
		main.people[who] = f
	for m in main.meshes(main.person("anubis").model):          # his cloak is black, and the torches beside the throne would make it gold
		m.layers = 16
	key.light_cull_mask |= 16
	var edge := OmniLight3D.new()                               # a cold edge on it instead, or he would have no shape
	edge.light_cull_mask = 16
	edge.light_color = Color(0.95, 0.92, 1.0)                   # hardly blue: his cloth shines
	edge.light_energy = 1.5
	edge.light_volumetric_fog_energy = 0.0
	edge.omni_range = 5.0
	add_child(edge)
	edge.global_position = main.person("anubis").global_position + Vector3(0.7, 2.7, -1.1)
	for l in main.find_children("*", "OmniLight3D", true, false) + main.find_children("*", "SpotLight3D", true, false):
		if l not in [key, edge] and l.global_position.distance_to(main.person("anubis").global_position) < 9.0:
			l.light_cull_mask &= ~16
	var p: Node3D = main.pawn("prime", "staff", floor_at(DOOR), 1)
	p.tag = "prime"
	p.health = 1000.0
	p.full = 1000.0
	p.script_of = "briefing"
	p.gait = "walk"
	p.alertness = 0
	p.rotation.y = -PI / 2
	main.people["prime"] = p

func floor_at(at: Array) -> Vector3:
	if main.staged != "PROLOGUE":
		return super(at)
	var from_: Vector3 = main.place([at[0], at[1], 3620])
	var hit := main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from_, from_ + Vector3.DOWN * 5.0, 1))
	return hit["position"] if hit else main.place([at[0], at[1], 3340])

# ---- space

func heaven() -> void:
	space = Space.new()
	space.main = main
	space.position = FAR
	add_child(space)
	eye = space.eye
	space.hide()
	space.sun.hide()
	ship = craft("flagship")

func craft(what: String, size := 1.0) -> Node3D:
	var s: Node3D = space.craft(what, size)
	fleet.append([s, Vector3.FORWARD, 0.0])
	return s

func fly(what: Node3D, from_: Vector3, way: Vector3, speed: float) -> void:
	what.position = from_
	var size := what.scale
	what.basis = Basis.looking_at(way.normalized(), Vector3.UP).scaled_local(size)
	for f in fleet:
		if f[0] == what:
			f[1] = way.normalized()
			f[2] = speed

## Something is to be heard outside. Space is silent, films are not. after: seconds from now, if that picture still stands. by: who carries the sound past us; from_: where in it to begin.
func hear(name_: String, loud: float, pitch := 1.0, after := 0.0, by: Node3D = null, from_ := 0.0) -> void:
	var then := shot
	if after > 0.0:
		await get_tree().create_timer(after, false).timeout
	if shot != then or not main.sound_named(name_) or by and not is_instance_valid(by):
		return
	var s: Node = AudioStreamPlayer3D.new() if by else AudioStreamPlayer.new()
	s.stream = main.sound_named(name_)
	s.volume_db = loud + main.evened(name_)
	s.pitch_scale = pitch
	s.bus = "Effects"
	if by:
		s.unit_size = 16.0                                      # the lengths of space.gd are not metres
		s.max_db = -2.0                                         # however near it comes
		s.attenuation_filter_cutoff_hz = 20500.0
		by.add_child(s)
	else:
		add_child(s)
	s.finished.connect(s.queue_free)
	s.play(from_)
	far.append(s)


## Engines, for as long as the picture stands.
func hum(name_: String, loud: float, pitch := 1.0) -> void:
	if not main.sound_named(name_):
		return
	var s := AudioStreamPlayer.new()
	var round_: AudioStreamWAV = main.sound_named(name_).duplicate()
	round_.loop_mode = AudioStreamWAV.LOOP_FORWARD
	round_.loop_end = int(round_.get_length() * round_.mix_rate)
	s.stream = round_
	s.volume_db = -50.0
	s.pitch_scale = pitch
	s.bus = "Effects"
	add_child(s)
	s.play()
	s.create_tween().tween_property(s, "volume_db", loud + main.evened(name_), 1.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	far.append(s)


## What was to be heard outside dies away.
func hush(time: float) -> void:
	for s in far:
		if is_instance_valid(s):
			var t: Tween = s.create_tween()
			t.tween_property(s, "volume_db", -60.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			t.tween_callback(s.queue_free)
	far.clear()


## The world below under fire, from far away, until the picture changes.
func bombs(after: float, wait: float) -> void:
	var then := shot
	await get_tree().create_timer(after, false).timeout
	while shot == then:
		var which: String = ["m21_distant_explode6", "m21_distant_explode5", "m10_explosiondistant1", "m08_bombs_01"].pick_random()
		hear(which, randf_range(-13.0, -5.0), randf_range(0.55, 0.85))
		await get_tree().create_timer(wait * randf_range(0.5, 1.5), false).timeout


## The alarm of the base, over and over, until the iris is shut.
func klaxon() -> void:
	var gate: Node3D = main.gates.values()[0]
	for i in 12:
		if gate.closed_iris or mission.skip:
			return
		main.say("sgcalarm", main.place([2181, 2100, -7300]), -14.0 if i < 4 else -20.0, 1.0, 0.0, 20.0)      # it steps back once they come
		await mission.pause(1.5)


func outer(at: Vector3, to_: Vector3, way: Vector3) -> void:
	hush(0.4)
	outside = true
	space.show()
	space.sun.show()
	shot = "space%d" % (Time.get_ticks_msec() / 100)
	eye.position = at
	eye_at = to_
	eye_way = way
	eye.current = true

func inner(view: String) -> void:
	hush(0.4)
	hum("m20a_throneroom_amb1", -9.0)                              # the hall and its torches; the map's own are too far away
	hum("m20b_flameloop", -21.0)
	outside = false
	space.hide()
	space.sun.hide()
	show_(view)
	camera.current = true

func _process(delta: float) -> void:
	if not get_tree().paused:
		for f in fleet:
			f[0].position += f[1] * f[2] * delta
		if outside:
			eye.position += eye_way * delta
		for i in red.size():
			red[i].light_energy = 3.0 * pow(maxf(sin(Time.get_ticks_msec() * 0.0042 + i * 1.6), 0.0), 2.0)
	if outside:
		if eye.is_inside_tree():
			eye.look_at(space.to_global(eye_at), Vector3.UP)
			eye.current = true
		return
	super(delta)

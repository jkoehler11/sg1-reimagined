extends "res://briefing.gd"
## Between the tutorial and mission 1: the alarm of the tutorial's end has called O'Neill to the gate room. Thor's ship is under attack by Replicators, and
## O'Neill goes although Dr. Fraiser forbids it. The original recorded this (Speech/tutorial_Final, line u, and prologue_Final, Tutorial_01) and has no map
## for it: its tutorial ends in the elevator. The voices are its own; who stands where, the cameras and the Asgard's beam that takes them away are new.
## Space or A skips it. Tests: SG1_MAP=SOS, with the variables of brief_test.gd. The lines come from tools/sos.py.

const ENTRY := {"oneill": [2640, 2640], "female_doctor": [2700, 2740], "carter": [1700, 2560], "jackson": [1660, 2650], "tealc": [1720, 2700]}
const STAND := {"oneill": [2235, 2330], "female_doctor": [2395, 2400], "carter": [2085, 2350], "jackson": [2060, 2470], "tealc": [2150, 2530], "airman": [2150, 2190]}
const SEEN := {
	"alarm": [[2181, 3300, -7370], [2181, 879, -7300], 50.0, [0, -90, 0]],
	"burst": [[1836, 1974, -7512], [2150, 1000, -7265], 68.0, [-14, 40, 22]],
	"enters": [[2330, 2030, -7545], [2560, 2560, -7590], 48.0, [-20, 25, 0]],
	"meet": [[2470, 2050, -7530], [2190, 2270, -7590], 44.0, [-25, 15, 0]],
	"wide": [[2560, 2745, -7400], [2205, 2225, -7612], 46.0, [-55, -40, -12]],
	"beam": [[2290, 1920, -7560], [2170, 2430, -7585], 58.0, [0, -45, 10]],
}
const NEWS := [["tut_01_u_obe", "airman", "oneill", [["meet", 2.4], ["airman", 1.9], ["oneill", 0]]]]
const CALL := [["tutorial_01_a_oneill", "oneill", "carter", [["oneill<", 0]]]]
const VETO := [
	["tutorial_01_b_dr", "female_doctor", "oneill", [["female_doctor", 0]]],
	["tutorial_01_c_oneill", "oneill", "female_doctor", [["oneill", 0]]],
	["tutorial_01_d_dr", "female_doctor", "oneill", [["female_doctor", 4.6], ["oneill", 2.6], ["female_doctor<", 0]]],
]
const LAST := [["tutorial_01_f_dr", "female_doctor", "oneill", [["female_doctor", 0]]]]
var red := []                                              # the lamps of the alarm


func _ready() -> void:
	set_up()
	views = SEEN
	cast()
	while not main.begun:
		await get_tree().process_frame
	main.music.ask_piece("IMusicActorA")
	main.music.ask_mood(2)
	act = 1
	await scene()
	mission.skip = false
	await dark("")
	shot = "card"
	lead_to("M01A")


func scene() -> void:
	var gate: Node3D = main.gates.values()[0]
	gate.lit(5)
	show_("alarm")
	main.screen.fade(0.0, 1.0)
	alarm()
	gate.dial(9.0, 5)                                          # the last two of seven: somebody calls from outside
	await mission.pause(2.6)
	if mission.skip:
		return
	show_("burst")
	gate.switch()
	await mission.pause(3.4)
	create_tween().tween_property(gate.glow, "light_energy", 1.0, 1.0)      # else faces near it are white
	show_("enters")
	enter("oneill", 0.0)
	enter("female_doctor", 0.7)
	await mission.pause(2.8)
	var man: Node3D = main.person("airman")
	man.look_point = main.player.global_position + Vector3.UP
	await mission.pause(1.0)
	await talk(NEWS)
	if mission.skip:
		return
	for who in ["carter", "jackson", "tealc"]:                 # they are on their way before he has called them
		main.person(who).gait = "run"
		enter(who, {"carter": 0.0, "jackson": 0.5, "tealc": 1.1}[who])
	await talk(CALL)
	show_("wide")
	await mission.pause(2.2)
	await talk(VETO)
	if mission.skip:
		return
	mission.addressed = main.person("female_doctor")           # the camera stands beside her
	show_("oneill")                                            # his answer is missing from the recordings: a look has to do
	await mission.pause(1.3)
	await talk(LAST)
	if mission.skip:
		return
	for who in ["oneill", "carter", "jackson", "tealc"]:
		main.person(who).look_point = main.person("female_doctor").global_position + Vector3.UP
	show_("beam")
	await mission.pause(0.9)
	for who in ["tealc", "jackson", "carter", "oneill"]:
		beam_up(main.person(who))
		await mission.pause(0.12)
	await mission.pause(2.3)


# ---- people

func cast() -> void:
	for who in [["carter", "p90"], ["jackson", "p90"], ["tealc", "staff"]]:
		member(who[0], who[0], who[1])
	member("female_doctor", "doctor", "")
	member("airman", "soldier", "p90")
	for i in 2:
		member("sg%d" % i, "soldier", "p90")
		stand("sg%d" % i, [[1960, 1960], [2400, 1960]][i], [2181, GATE_AT])
		main.person("sg%d" % i).alertness = 2
	for who in ENTRY:
		stand(who, ENTRY[who], STAND[who])
	stand("airman", STAND["airman"], [2181, GATE_AT])


func stand(who: String, at: Array, towards: Array) -> void:
	var p: Node3D = main.person(who)
	p.script_of = "briefing"
	p.gait = "walk"
	p.alertness = 0
	p.crouched = false
	p.put(floor_at(at) + Vector3.UP * 0.1)
	p.look_point = main.place([towards[0], towards[1], -7560])
	p.rotation.y = atan2(p.global_position.x - p.look_point.x, p.global_position.z - p.look_point.z)


func enter(who: String, after: float) -> void:
	await mission.pause(after)
	var p: Node3D = main.person(who)
	if not p or mission.skip:
		return
	p.look_point = null
	await p.travel(floor_at(STAND[who]))
	if not is_instance_valid(p) or mission.skip:
		return
	p.gait = "walk"                                            # who has run stands ready to run on
	p.alertness = 0
	var other: Node3D = main.person("airman" if who == "oneill" else "oneill")
	p.look_point = other.global_position + Vector3.UP


# ---- light

## Red light that goes round, as in the scene before the tutorial.
func alarm() -> void:
	main.say("sgcalarm", main.place([2181, 2100, -7300]), -18.0, 1.0, 14.0, 20.0)
	for at in [[1700, 1500, -7250], [2660, 1500, -7250], [2181, 2700, -7180]]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.08, 0.04)
		l.omni_range = 14.0
		l.light_energy = 0.0
		l.position = main.place(at)
		add_child(l)
		red.append(l)


func _process(delta: float) -> void:
	super(delta)
	for i in red.size():
		red[i].light_energy = 1.6 * maxf(sin(Time.get_ticks_msec() * 0.0042 + i * 2.1), 0.0) ** 3

extends Node
## Runs the script a map brings with it: events, triggers, counters, spawners, objectives, talk, doors and scenes.
## An event is a name. Whatever has it as its Tag is triggered, and every script that waits for it goes on.

signal event(name_: String)
signal scene_done

const Gate := preload("res://gate.gd")
var main: Node3D
var by_tag := {}
var objectives_now := 0
var marks := []                                             # where the tutorial has people who must not be shot
var heard := {}                                            # every event there was: some scripts also take one that has been
var state := {}                                            # of actors, by name
var objectives: Array[Dictionary] = []
var rooms: Array[Dictionary] = []                          # the same for the boxes of tools/volumes.py
var to_come := 0                                           # what the scene that runs still waits for
var zones: Array[Dictionary] = []                          # what goes off when the player comes near
var switches: Array[Dictionary] = []
var speaker: AudioStreamPlayer
var listener: Node3D
var talker: Node3D                                         # who speaks now
var talking := 0
var scene_on := false
## Places that set something off, larger than in the original (metres round, up and down): one could reach the device behind them from the other side, and nothing came.
const WIDER := {"M02B/TriggeredScript13": [18.5, 4.0]}
## Whose script the rest of a map hangs on. If somebody shoots him too early, his events come all the same, or the player would stand there for ever.
## With a name, that event comes as well: the Haaken of M14A breaks the grate only by jumping on it.
const LAST_WORDS := {"M13B/TeamScriptedSequence4": "", "M14A/TeamScriptedSequence11": "MEv_15_col"}
## Scripts whose waits also count what was called before they came to it: the generator of M19D could be shot down before Carter had spoken of it, and the bridge stayed shut for ever.
const COUNTS_ALL := ["M19D/ScriptedTrigger3"]
var skip := false
var hero_ := ""
var spent := {}                                             # which script has had which event
var once_only := {}
var late := {}                                             # what a skipped scene has called, and when
var rang := {}                                             # the numbers of all calls of an event, for scripts that wait several times in a row
const UNDOES := {"M12C/exit_doors": "Trigger0"}            # a script opens again what this zone has shut: if the one it waits for never came by (he fell), nothing is shut
## The player did what somebody was still to ask for: the line is not said, the hint not shown, and nobody waits for it. What it is about -> the switch he used.
const ALREADY := {"M00/tut_01_a_dr": "SGUseTrigger3", "M00/m_bedroom_door": "SGUseTrigger3", "M00/press the x button to open the door": "SGUseTrigger3"}
var calls := {}                                            # the same with every call by itself: [number, when]
var doing := {}                                            # script -> its present action, for tests
var addressed: Node3D                                      # to whom the line is said, where that is known
var said := {}                                             # when each line ended
var over := false
var waiting := ""
var scene_tag := ""
var scene_began := 0
var skipped_at := -1000
var waiting_since := 0
var log_ := []


static func has_kind(a: Dictionary, kinds: Array) -> bool:
	return String(a["class"]).to_lower() in kinds


static func object(ref: Variant) -> String:
	return String(ref).get_slice("'", 1) if ref else ""


func begin() -> void:
	speaker = AudioStreamPlayer.new()
	speaker.bus = "Voice"
	add_child(speaker)
	for a in main.actors.values():
		var p: Dictionary = a["properties"]
		if p.has("Tag"):
			by_tag.get_or_add(String(p["Tag"]).to_lower(), []).append(a)
		if a["class"] == "Gate" and p.get("IrisTag"):
			by_tag.get_or_add(String(p["IrisTag"]).to_lower(), []).append({"name": a["name"], "class": "GateIris", "properties": p})
		state[a["name"]] = {"on": p.get("bInitiallyActive", true) or a["class"] == "SGUseTrigger" and not p.get("bWaitsForEvent", false) and not (main.later_map and p.has("InitialState")), "used": false, "count": p.get("NumToCount", 2)}
		if has_kind(a, ["triggeredscript", "trigger", "soundtrigger"]) and p.get("TriggerType", 0) != 4 and not (a["class"] == "SoundTrigger" and p.get("ClassProximityType")) and p.has("Location"):
			zones.append({"actor": a, "at": main.place(p["Location"]), "wide": p.get("CollisionRadius", 40.0) / 100.0 + (0.4 if p.get("CollisionRadius", 40.0) < 1000.0 else 3.0), "tall": p.get("CollisionHeight", 40.0) / 100.0 + 1.4, "in": false})
			var wider: Array = WIDER.get(main.MAP + "/" + a["name"], [])
			if wider:
				zones[-1]["wide"] = wider[0]
				zones[-1]["tall"] = wider[1]
		elif has_kind(a, ["trigger"]) and p.has("Location") and (main.unarmed or main.later_map) and p.get("TriggerType", 0) == 4:
			marks.append({"actor": a, "at": main.place(p["Location"])})
		elif has_kind(a, ["sgusetrigger"]):
			switches.append(a)
		elif has_kind(a, ["missionobjective"]):
			objectives.append({"actor": a, "active": p.get("bIsActive", true), "done": false, "name": named(String(p.get("ObjectiveName", ""))), "at": main.place(p["Location"])})
	var file: String = main.content.path_join(main.MAP + "/volumes.json")
	for v in JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else []:
		for a in by_tag.get(String(v["tag"]).to_lower(), []) if v["tag"] != null else []:   # the original takes the first with that tag
			var sides := []
			for q in v["planes"]:
				sides.append(Plane(Vector3(q[0], q[1], q[2]), q[3]))
			rooms.append({"actor": a, "sides": sides, "in": false, "name": v["name"], "middle": (Vector3(v["low"][0], v["low"][1], v["low"][2]) + Vector3(v["high"][0], v["high"][1], v["high"][2])) / 2.0})
			break
	main.devices.begin()
	for a in main.actors.values() if not main.brief else []:    # there the room belongs to briefing.gd
		if has_kind(a, ["scriptedtrigger"]):
			run(a, null)
	wait_there()


func say_log(words: String) -> void:
	log_.append(words)
	if OS.has_environment("SG1_TEST"):
		print("  > ", words)


# ---- events

var fired := 0                                             # how many so far: tests see by it that something goes on


func fire(name_: Variant) -> void:
	var low := String(name_).to_lower()
	if low == "" or low == "none" or over:
		return
	say_log(low)
	fired += 1
	heard[low] = Time.get_ticks_msec()
	if main.later_map:
		rang.get_or_add(low, []).append(fired)
	if scene_on and skip or heard[low] - skipped_at < 500:     # its end counts as well. A skipped scene calls everything at once: whoever waits for one thing after the other finds it here
		late[low] = heard[low]
		calls.get_or_add(low, []).append([fired, heard[low]])
	if low == "mat_trigger_sg1_arrival":
		main.alone = false
	event.emit(low)
	for a in by_tag.get(low, []).duplicate():
		trigger(a)
	if main.movers.has(low):
		main.move(low)


## The first call of an event after that number, or 0.
func ring_after(low: String, number: int) -> int:
	for n in rang.get(low, []):
		if n > number:
			return n
	return 0


## The number of the first call of a skipped scene after call `after`, not older than `since`. 0 if there is none.
func next_call(for_: String, after: int, since: int) -> int:
	for c in calls.get(for_, []):
		if c[0] > after and c[1] >= since:
			return c[0]
	return 0


## Rings bring a squad. While they are on their way another call does nothing, as in the original. `only_show`: they come, but bring nobody and nothing hears of it.
func ring_down(a: Dictionary, only_show := false) -> void:
	var s: Dictionary = state[a["name"]]
	var p: Dictionary = a["properties"]
	if s.get("busy", false) or not (only_show or p.get("bEnabled", true)):
		return
	s["busy"] = true
	var r := Node3D.new()
	r.set_script(load("res://rings.gd"))
	r.main = main
	var at: Vector3 = main.place(p["Location"])
	r.rises = p.get("bEmergeFromGround", false) or on_platform(at)
	r.height = maxf(absf(p.get("Height", 5000.0)) / 100.0, 4.0)
	main.add_child(r)
	var floor_: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 4.0, 1))
	r.global_position = floor_["position"] if floor_ else at
	await r.go(func():
		if only_show:
			return
		fire(p.get("Event", ""))
		if p.get("SpawnRoster"):
			main.spawn_squad({"name": a["name"], "class": a["class"], "properties": {"Squad": p["SpawnRoster"], "SuggestedSquadScript": p.get("SpawnScript", ""), "TeamIndex": p.get("TeamIndex", 1),
				"Location": p["Location"], "Rotation": p.get("Rotation", [0, 0, 0])}}))
	s["busy"] = false


## Whether a ring platform is there. The original lets the rings fall from the sky even then; in the series they rise out of it.
func on_platform(at: Vector3) -> bool:
	for a in main.actors.values():
		if String(a["properties"].get("StaticMesh", "")).to_lower().contains("ring_platform"):
			var d: Vector3 = main.place(a["properties"].get("Location", [0, 0, 0])) - at
			if Vector2(d.x, d.z).length() < 1.0 and absf(d.y) < 3.0:
				return true
	return false


func until(name_: Variant, longest := INF) -> void:
	var low := String(name_).to_lower()
	var clock := 0.0
	var seen := [false]
	var hear := func(n): if n == low: seen[0] = true
	event.connect(hear)
	var rushed := 0.0
	while not seen[0] and clock < longest and rushed < 2.0:
		if get_tree().paused:                                    # nobody grows tired of waiting behind the menu
			await get_tree().process_frame
			continue
		clock += get_process_delta_time()
		if skip and longest < INF:                            # skipped: what is said still happens, only at once
			rushed += get_process_delta_time()
		await get_tree().process_frame
	event.disconnect(hear)


func trigger(a: Dictionary) -> void:
	var s: Dictionary = state[a["name"]]
	var p: Dictionary = a["properties"]
	match String(a["class"]).to_lower():
		"trigger", "triggeredscript", "sgusetrigger":
			var how := String(p.get("InitialState", ""))
			if how == "OtherTriggerTurnsOn" or not s["on"] and how != "OtherTriggerTurnsOff":
				s["on"] = true
			elif how == "OtherTriggerTurnsOff":
				s["on"] = false
			elif how == "OtherTriggerToggles":
				s["on"] = not s["on"]
			elif has_kind(a, ["triggeredscript"]) and not s["used"]:
				s["used"] = p.get("bTriggerOnceOnly", false)
				run(a, null)
		"counter":
			s["count"] -= 1
			if s["count"] == 0:
				fire(p.get("Event", ""))
		"intelligentspawner":
			if main.later_map and not p.get("bSpawnOnceOnly", false):      # as in the original: one squad for each call, unless the last one still stands
				var there: Array = s.get_or_add("squads", [])
				there.assign(there.filter(func(l): return l.any(func(x): return is_instance_valid(x) and x.health > 0)))
				if not s["used"] and there.size() < int(p.get("DesiredNumber", 1)):
					var came: Array = main.spawn_squad(a)
					s["used"] = came.is_empty()
					there.append(came)
			elif not s["used"]:
				s["used"] = p.get("bSpawnOnceOnly", true)
				main.spawn_squad(a)
		"transportrings":
			ring_down(a)
		"missionobjective":
			for o in objectives:
				if o["actor"] == a and not o["done"]:
					if o["active"]:
						o["done"] = true
						main.say("P90select", main.player.global_position)
						fire(p.get("ObjectiveCompleteEvent", ""))
					else:
						o["active"] = true
						objectives_now += 1
						o["since"] = objectives_now
						if o["name"]:
							main.note("New objective: " + o["name"], 5.0)
		"blockedpath":
			if main.blocked.has(a["name"]):
				main.blocked[a["name"]].enabled = not main.blocked[a["name"]].enabled
		"triggeredcondition", "sgtriggeredcondition":
			s["enabled"] = not (s.get("enabled", p.get("bEnabled", false)) if p.get("bToggled", false) else p.get("bEnabled", false))
		"scenemanager", "sgscenemanager":
			play_scene(a)
		"emitter":
			main.effect(a["name"])
		"gate":
			if main.gates.has(a["name"]):
				main.gates[a["name"]].switch()
		"gateiris":
			if main.gates.has(a["name"]):
				main.gates[a["name"]].switch_iris()
		"triggerlight":
			main.switch_light(a["name"])
		"se_randomtrigger":
			at_random(a)
		_:
			main.devices.trigger(a)


## Fires one of its events by chance, again and again, as often as it says.
func at_random(a: Dictionary) -> void:
	var s: Dictionary = state[a["name"]]
	if s["used"]:
		return
	s["used"] = true
	var p: Dictionary = a["properties"]
	var often: int = p.get("TriggerAmmount", 0)
	var n := 0
	while not over and (often == 0 or n < often):
		n += 1
		await get_tree().create_timer(maxf(randf_range(inner(p.get("Time"), "Min"), inner(p.get("Time"), "Max")), 0.01), false).timeout
		var list: Array = p.get("RandomEvents", [])
		if main.front and list and String(list[0]).begins_with("menu_"):
			fire(list[3])                                        # of its five views the one from the control room; title.gd moves it further back
		elif list:
			fire(list.pick_random())


## own: as the map itself has it, without guide.gd (route_test.gd walks by that).
func objective(own := false) -> Dictionary:
	if main.guide and not own:
		var g: Dictionary = main.guide.goal()
		if g:
			return g
	if main.unarmed:                                         # the tutorial has one aim that lasts to the end; the newest counts
		var newest := {}
		for o in objectives:
			if o["active"] and not o["done"] and o["name"] and o.get("since", 0) >= newest.get("since", 0):
				newest = o
		return {} if newest.get("since", 0) == 1 and objectives_now > 1 else newest
	for o in objectives:
		if o["active"] and not o["done"] and o["name"]:
			return o
	for o in objectives:                                      # the way out of a part has no name in the original, and so nobody was told of it
		if o["active"] and not o["done"] and String(o["actor"]["properties"].get("Tag", "")) == "MO_Transition":
			for x in by_tag.get("ts_pdlift", []):                # part 1: only the lift leads out of the pit
				if not state[x["name"]]["used"] and main.player.global_position.y < -55.0:
					return o.merged({"name": "Take the lift out of the pit", "at": main.place(x["properties"]["Location"])}, true)
			return o.merged({"name": "Leave for the next area"}, true)
	return {}


func _physics_process(delta: float) -> void:
	if over or not main.player or main.player.health <= 0:
		return
	var here: Vector3 = main.player.global_position + Vector3.UP * 0.9
	for z in zones:
		var for_whom: int = z["actor"]["properties"].get("TriggerType", 0)
		if for_whom in [1, 2] and not scene_on:                 # once for each time somebody comes in, not as long as they stand there
			var others := by_others(z, for_whom)
			if others and not z.get("others", false):
				touch(z["actor"])
			z["others"] = others
		if for_whom == 2:
			continue
		var d: Vector3 = here - z["at"]
		var inside: bool = Vector2(d.x, d.z).length() < z["wide"] and absf(d.y) < z["tall"]
		z["since"] = z.get("since", 0.0) + delta
		var again: float = z["actor"]["properties"].get("RepeatTriggerTime", 0.0) if main.later_map else 0.0      # some call again and again as long as he stands there, for a script that comes to wait for them later
		if inside and (not z["in"] or again > 0.0 and z["since"] >= again):
			z["since"] = 0.0
			touch(z["actor"])
		z["in"] = inside and not scene_on and state[z["actor"]["name"]]["on"]
	for r in rooms:
		var inside := false                                     # some are as flat as a carpet: feet, middle or head will do
		for up in [-0.8, 0.0, 0.8]:
			inside = inside or r["sides"].all(func(q): return q.distance_to(here + Vector3.UP * up) < 0.3)
		if inside and not r["in"]:
			touch(r["actor"])
		r["in"] = inside and not scene_on and state[r["actor"]["name"]]["on"]


var hero_moved := false                                    # a scene took the map's own player somewhere else


## Whom the map means by the player. Several missions were written for one of the others; here he is always O'Neill, so what waits for that one waits for him.
func hero() -> String:
	if not main.later_map:
		return "oneill"
	if not hero_:
		hero_ = {"M07": "jackson", "M13": "jackson", "M15": "carter"}.get(main.MAP.left(3), "oneill")
		for a in main.actors.values():
			if a["class"] == "SGTeamRoster" and a["properties"].get("DefaultPlayerClass"):
				hero_ = object(a["properties"]["DefaultPlayerClass"]).get_extension().to_lower()
	return hero_


## Some zones go off for others too, or only for one of a kind.
func by_others(z: Dictionary, for_whom: int) -> bool:
	if not state[z["actor"]["name"]]["on"] or state[z["actor"]["name"]]["used"]:
		return false
	var kind_ := object(z["actor"]["properties"].get("ClassProximityType")).get_extension().to_lower()
	if for_whom == 2 and kind_.ends_with("projectile"):
		return false                                            # those go off where the shot lands: struck()
	var his := kind_ in ["oneill", hero()]
	for who in get_tree().get_nodes_in_group("people") + ([main.player] if his else []):
		if (who == main.player) != his or for_whom == 2 and who != main.player and not one_of(String(who.kind).to_lower(), kind_):
			continue
		var d: Vector3 = who.global_position + Vector3.UP * 0.9 - z["at"]
		if Vector2(d.x, d.z).length() < z["wide"] and absf(d.y) < z["tall"]:
			return true
	if kind_ == "mover":                                       # a grate or a crate that falls into it
		for tag in main.movers:
			for m in main.movers[tag]:
				if is_instance_valid(m["body"]) and m["body"].position.distance_to(m["home"]) > 0.3:
					var d: Vector3 = m["body"].global_position - z["at"]
					if Vector2(d.x, d.z).length() < z["wide"] and absf(d.y) < z["tall"]:
						return true
	if for_whom == 2:                                          # a car is one of a kind too
		for c in main.cars:
			var d: Vector3 = c.global_position + Vector3.UP * 0.9 - z["at"]
			if kind_ == String(c.kind).to_lower() and Vector2(d.x, d.z).length() < z["wide"] and absf(d.y) < z["tall"]:
				return true
	return false


## An event that has been and cannot come again: nothing but zones that work once call it, and all of them have.
func gone(event: String) -> bool:
	if not main.later_map and main.MAP != "M00" or not heard.has(event):
		return false
	if not once_only.has(event):
		var from := []
		for a in main.actors.values():
			var p: Dictionary = a["properties"]
			if p.values().any(func(v): return v is String and v.to_lower() == event or v is Array and v.any(func(e): return e is String and e.to_lower() == event)):
				if a["class"] == "Trigger" and p.get("bTriggerOnceOnly", false) and String(p.get("Event", "")).to_lower() == event:
					from.append(a["name"])
				elif not (String(p.get("ExternalEvent", "")).to_lower() == event or String(p.get("Tag", "")).to_lower() == event and String(p.get("Event", "")).to_lower() != event):
					from = []
					break
		once_only[event] = from
	return once_only[event] != [] and once_only[event].all(func(n): return state[n]["used"] or not state[n]["on"] and main.actors[n]["properties"].get("InitialState", "") == "OtherTriggerTurnsOff")


## Whether the map still waits for somebody of this kind to come to a certain place.
func expects(kind_: String) -> bool:
	return zones.any(func(z): return object(z["actor"]["properties"].get("ClassProximityType")).get_extension().to_lower() == kind_ and not state[z["actor"]["name"]]["used"])


## The kinds as the original derives them from each other.
func one_of(kind_: String, asked: String) -> bool:
	return kind_.contains(asked) or asked == "jaffabase" and kind_.begins_with("jaffa") or asked == "haakengrunt" and kind_.begins_with("haaken")


## A shot landed: some zones go off for that, only for one kind of shot.
func struck(at: Vector3, shot: String, from: String) -> void:
	for z in zones:
		var p: Dictionary = z["actor"]["properties"]
		if p.get("TriggerType", 0) != 2 or not state[z["actor"]["name"]]["on"] or state[z["actor"]["name"]]["used"]:
			continue
		var asked: String = {"staffcannonprojectile": "cannon", "staffweaponprojectile": "staff", "goauldribbonprojectile": "drone", "alkeshbombprojectile": "bomb", "alkeshcannonprojectile": "alkesh", "deathglidergunprojectile": "glider"}.get(object(p.get("ClassProximityType")).get_extension().to_lower(), "")
		if not asked or asked != shot and not (shot == "cannon" and from.contains(asked)):
			continue
		var d: Vector3 = at - z["at"]
		if Vector2(d.x, d.z).length() < z["wide"] and absf(d.y) < z["tall"]:
			touch(z["actor"])


func touch(a: Dictionary) -> void:
	var s: Dictionary = state[a["name"]]
	var p: Dictionary = a["properties"]
	if not s["on"] or s["used"] or scene_on:
		return
	if main.MAP == "M00" and a["name"] == "Trigger0" and main.person("Female_Doctor") and main.person("Female_Doctor").global_position.z > 61.0:      # it shuts the infirmary behind him: not while she is still in there
		return
	s["used"] = p.get("bTriggerOnceOnly", false)
	if a["properties"].get("TriggerType", 0) == 0 and main.checkpoint.distance_to(main.player.global_position) > 3.0:
		main.screen.feed("Checkpoint reached", Color(0.45, 0.95, 0.6))
	main.checkpoint = main.player.global_position
	match String(a["class"]).to_lower():
		"trigger":
			by_foot = true
			fire(p.get("Event", ""))
			by_foot = false
		"teleporter", "autosavecheckpoint":
			main.devices.touched(a)
		"soundtrigger":
			s["used"] = true
			for x in p.get("SoundList", []):
				main.say(object(x).get_extension().to_lower(), main.player.global_position)
		_:
			run(a, null)


## Within reach from anywhere along his height, also from on top of it.
func near_hand(at: Vector3) -> bool:
	var d: Vector3 = at - main.player.global_position
	d.y -= clampf(d.y, -1.3, 1.8)
	return d.length() < 2.3


## A writing may be painted high up: whoever stands before it can read it, as in the original, whose trigger reaches 8 m up and down.
func in_reach(a: Dictionary, far := 2.3) -> bool:
	var d: Vector3 = main.devices.where(a) - main.player.global_position
	var high: float = a["properties"].get("TriggerHeight", 800.0) * 0.01 if a["class"] == "DecipheringPawn" else 0.0
	d.y -= clampf(d.y, -maxf(high, 1.3), maxf(high, 1.8))
	return d.length() < far


## The nearest in reach: four symbols on a door lie closer together than his arm is long.
## Not to be used before this was heard: planted earlier, the explosive would go off before the script waits for it, and the mission could not end.
const NOT_BEFORE := {"M17D/C4Mission0": "ev_23t"}


func nearest_switch() -> Dictionary:
	var found := {}
	var least := INF
	for a in switches:
		var s: Dictionary = state[a["name"]]
		var at: Vector3 = main.devices.where(a)
		var first: String = NOT_BEFORE.get(main.MAP + "/" + a["name"], "")
		if first and not heard.has(first):
			continue
		if s["on"] and not s["used"] and in_reach(a) and not (main.puzzle_tags.has(String(a["properties"].get("Event", "")).to_lower()) and not main.devices.may_push(String(a["properties"]["Event"]).to_lower())):
			var far: float = main.player.global_position.distance_squared_to(at)
			if far < least:
				least = far
				found = a
	return found


func use(a: Dictionary) -> void:
	if main.devices.used(a):
		return
	state[a["name"]]["used"] = a["properties"].get("bTriggerOnceOnly", false)
	fire(a["properties"].get("Event", ""))


# ---- scripts

func run(a: Dictionary, who: Node3D) -> void:
	var actions: Array = a["properties"].get("Actions", [])
	var began := Time.get_ticks_msec()
	var i := 0
	var turns := 0
	var took := {}
	var took_call := {}
	var up_to := -1                                           # the call that ended the wait just before this action
	var on_foot := by_foot
	while i < actions.size() and not over:
		if who != null and (not is_instance_valid(who) or who.health <= 0):
			if main.MAP + "/" + a["name"] in LAST_WORDS:            # the map goes on only with what he still had to do
				for rest in actions.slice(i):
					var act_: Dictionary = main.actors.get(object(rest), {})
					var kind_ := String(act_.get("class", "")).to_lower().trim_prefix("action_")
					if kind_ == "waitfortimer":
						await pause(act_["properties"].get("PauseTime", 0.0))
					elif kind_ == "triggerevent":
						fire(act_["properties"].get("Event", ""))
				var last: String = LAST_WORDS[main.MAP + "/" + a["name"]]
				if last and not heard.has(last.to_lower()):
					fire(last)
			return
		var let_go: bool = who != null and who.script_of != a["name"]
		if let_go and who != main.player:
			return
		var action: Dictionary = main.actors.get(object(actions[i]), {})
		i += 1
		if action.is_empty():
			continue
		var p: Dictionary = action["properties"]
		doing[a["name"]] = [action["class"], p, who]
		if not String(action["class"]).to_lower().trim_prefix("action_") in ["waitforevent", "gotoaction"]:
			up_to = -1
		match String(action["class"]).to_lower().trim_prefix("action_"):
			"gotoaction":
				i = int(p.get("ActionNumber", 0))
				turns += 1
				await get_tree().create_timer(0.1, false).timeout
			"ifcondition":
				var c: Array = by_tag.get(String(p.get("TriggeredConditionTag", "")).to_lower(), [])
				var yes: bool = not c.is_empty() and state[c[0]["name"]].get("enabled", c[0]["properties"].get("bEnabled", false))
				if not yes:
					i = section_end(actions, i)
			"ifrandompct":
				if randf() > p.get("Probability", 0.5):
					i = section_end(actions, i)
			"waitforconditions":
				while not over and not p.get("ConditionTags", []).all(func(t): return by_tag.get(String(t).to_lower(), []).all(func(c): return state[c["name"]].get("enabled", c["properties"].get("bEnabled", false)))):
					await get_tree().create_timer(0.3, false).timeout
			"savegame":
				main.checkpoint = main.player.global_position
				main.screen.feed("Checkpoint reached", Color(0.45, 0.95, 0.6))
			"revivesg1":
				for one in main.squad:
					one.health = maxf(one.health, one.full)
					if one.down > 0 and not one.stunned:
						one.down = 0.05
			"setplayermoverestrictions":
				main.player.kept_here = 25.0 if not p.get("bAllowMovement", true) else 0.0
			"killinstigator":
				if on_foot or who == null:
					main.player.hurt(100000.0, Vector3.UP, null, true)
				elif who.has_method("give_up"):                     # a Reetou gives its life, and its script ends with it
					who.give_up()
					return
			"teleportspecificpawn":
				var goes: Node3D = main.person(String(p.get("TeleportingPawnTag", "")))
				var there: Variant = place_of(String(p.get("DestinationTag", "")))
				if main.later_map and hero() != "oneill" and main.person(hero()):      # the map moves its own player: here that is O'Neill, whoever stands in for him comes along
					var whom := String(p.get("TeleportingPawnTag", "")).to_lower()
					if whom == hero() and scene_on:
						hero_moved = true                                   # play_scene() brings the player after him at the end
					elif whom == hero() and there != null:
						main.player.put(there[0])
						main.player.yaw = there[1] - PI / 2
						main.player.facing = main.player.yaw
						goes.put(main.beside(0))
						continue
					elif whom == "oneill" and not scene_on and not actions.any(func(x): return String(main.actors.get(object(x), {}).get("properties", {}).get("TeleportingPawnTag", "")).to_lower() == hero()):
						goes = main.person(hero())                          # one of the team is brought to the player
				if goes and there != null:
					goes.put(there[0])
					goes.face_way(there[1])
					if goes == main.player:
						goes.yaw = there[1] - PI / 2
						goes.facing = goes.yaw
			"changepodlock":
				main.devices.lock_pod(String(p.get("TargetHaakenPodTag", "")), p.get("bLocked", true))
			"mindcontrol":
				main.devices.mind_control(String(p.get("MindControlCrystalTag", "")), String(p.get("MindControlledPawnTag", "")))
			"setgodmode":
				for one in main.crowd(String(p.get("TargetPawnTag", ""))):
					if "holy" in one:
						one.holy = p.get("bNewGodModeValue", false)
			"spawnactor":
				main.devices.spawn(a, p)
			"spawnscriptedactor":
				main.spawn_one(a, p)
			"carpetbombing":
				var ship: Node3D = main.person(String(p.get("PawnTag", "")))
				if ship and ship.has_method("bomb"):
					var under: Node3D = main.car_by(String(p.get("TargetTag", "")))
					ship.bomb(under if under else main.player, int(p.get("MaxBombs", 8)), p.get("DropCooldown", 0.5))
			"vehicleactivateturret":
				var ship: Node3D = main.person(String(p.get("PawnTag", "")))
				if ship and ship.has_method("arm"):
					ship.arm(p.get("bActive", true))
			"vehicletransportrings":
				main.rings_under(p)
			"changevehiclestatus":
				var car: Node3D = main.car_by(String(p.get("TargetVehicleTag", "")))
				if car:
					car.set_meta("locked", p.get("bPlayerLocked", false))
			"waitforplayergettinginvehicle":
				while not over and not (main.player.car and String(main.player.car.get_meta("tag", "")).to_lower() == String(p.get("TargetVehicleTag", "")).to_lower()):
					await get_tree().create_timer(0.3, false).timeout
			"triggermatinee":
				fire(p.get("Event", ""))
			"setsquadscript":
				for one in get_tree().get_nodes_in_group("people"):
					if one != main.player and String(one.get("squad_tag")).to_lower() == String(p.get("SquadTag", "-")).to_lower():
						give(one, String(p.get("ScriptTargetTag", "")))
			"changeweapon":
				main.player.given(object(p.get("newWeapon")).get_extension().to_lower())
			"lookat":
				var at: Variant = spot(String(p.get("LookAtActorTag", "")))
				for t in p.get("PawnTags", []):
					for one in main.crowd(String(t)):
						one.look_point = at
				if who and not p.has("PawnTags"):
					who.look_point = at
			"setbotmovemode":
				for one in (main.crowd(String(p["PawnTag"])) if p.get("PawnTag") else [who] if who else []):
					if "mode" in one:
						var how := object(p.get("MovePreset")).to_lower()
						one.mode = "charge" if how.contains("charge") or how.contains("advance") else "hold" if how.contains("hold") or how.contains("cover") else ""
			"sgwaitforplayer":
				await call_him(a, p, who)
			"waitforevent":
				var for_ := String(p.get("ExternalEvent", "")).to_lower()
				if for_ in ["", "none"]:                              # nothing ever comes: the end of a script, or the wait for the end of a scene
					if i >= actions.size():
						break
					await get_tree().process_frame
					while scene_on:
						await get_tree().process_frame
				elif up_to >= 0 and ring_after(for_, up_to):            # two waits in a row take no time in between: four drones that fall at once are four (mission 12)
					up_to = ring_after(for_, up_to)
					took_call[for_] = maxi(took_call.get(for_, 0), up_to)
				elif main.MAP + "/" + a["name"] in COUNTS_ALL and ring_after(for_, took_call.get(for_, 0)):
					took_call[for_] = ring_after(for_, took_call.get(for_, 0))
				elif scene_on and for_ == scene_tag and began >= scene_began:   # who got his part from the scene itself comes after its call
					pass
				elif already(for_):
					pass
				elif said.get(for_, -1) >= began:                      # that line has been spoken since: whoever comes late does not wait for it for ever
					pass
				elif main.later_map and next_call(for_, took_call.get(for_, 0), began - 250):      # a scene may call the same thing twice, for two waits (mission 19: NextMove)
					took_call[for_] = next_call(for_, took_call.get(for_, 0), began - 250)
				elif not main.later_map and late.get(for_, -1) >= began and took.get(for_, -1) != late[for_]:      # in a skipped scene it may even have come just before he got this part (Hammond on the stairs in mission 16)
					took[for_] = late[for_]
				elif not spent.has(a["name"] + "/" + for_) and gone(for_):      # the player ran ahead of whoever leads him: else nobody would ever go on
					spent[a["name"] + "/" + for_] = true
				elif not (p.get("bCheckRecentEvents", false) and heard.has(for_) or by_tag.get(for_, []).any(func(c): return has_kind(c, ["triggeredcondition"]) and state[c["name"]].get("enabled", c["properties"].get("bEnabled", false)))):
					var before := fired
					await until(for_)
					up_to = ring_after(for_, before) if main.later_map else -1
					if main.MAP + "/" + a["name"] in COUNTS_ALL:
						took_call[for_] = up_to
					spent[a["name"] + "/" + for_] = true
					if late.has(for_):
						took[for_] = late[for_]
						if next_call(for_, before, 0):                # the first that came, not the last: two may have come at once
							took_call[for_] = next_call(for_, before, 0)
			"waitfortimer":
				var more := Gate.LONGER if main.front and a["name"] == "ScriptedTrigger8" and i == 1 else 0.0      # the menu waits for the last chevron
				await pause(p.get("PauseTime", 0.0) + more)
			"triggerevent":
				var zone: String = UNDOES.get(main.MAP + "/" + String(p.get("Event", "")).to_lower(), "")
				if zone and not state[zone]["used"]:
					state[zone]["used"] = true
				elif leads(who, a):
					if who == main.player:
						bring_through(actions.slice(0, i), String(p.get("Event", "")).to_lower())
					fire(p.get("Event", ""))
			"talk":
				await talk(p)
			"playsound", "playlocalsound", "playsgsound":
				var from: Variant = spot(String(p.get("SoundSourceTag", p.get("ActorTag", ""))))
				if from == null and a["properties"].has("Location") and String(a["class"]).to_lower() != "scriptedtrigger":
					from = main.devices.where(a)
				main.say(object(p.get("Sound")).get_extension().to_lower(), from if from != null else main.ears(), -14.0 if main.front else -8.0)
			"playambientsound":
				main.ambience(String(p.get("ActorTag", "")), object(p.get("AmbientSound")).get_extension().to_lower(), a)
			"displaymessage":
				main.note(String(p.get("Message", "")), 4.0)
			"killactor":
				var dies: Node3D = main.person(String(p.get("DestroyTag", "")))
				if dies and dies != main.player and String(p.get("DamageType", "")).to_lower().contains("sgdamage") and marks.any(func(m): return state[m["actor"]["name"]]["used"]):      # shot by O'Neill; all others the script only takes away
					dies.fall((dies.global_position - main.player.global_position).normalized())
					if speaker.playing:
						speaker.stop()
						main.screen.subtitle("", "", 0.0)
						if is_instance_valid(talker) and talker.face:
							talker.face.hush()
				elif dies and dies != main.player and String(p.get("DamageType", "")).to_lower().contains("sgdamage"):
					dies.hurt(100000.0, Vector3.BACK, null)
				else:
					main.remove(String(p.get("DestroyTag", "")))
			"giveplayerhint":
				if not already(String(p.get("HintText", ""))):
					main.note(hint(String(p.get("HintText", ""))), 9.0)
			"displaysgtext":
				var read := String(p.get("SubTitleText", p.get("SubtitleText", ""))).strip_edges()
				var whose := read.get_slice(": ", 0)
				if whose in ["Carter", "Daniel", "Teal'c", "O'Neill"] and main.screen.word_size() > 0:      # lines of our own missions: there is no recording, but they look like talk
					main.screen.subtitle(whose, read.trim_prefix(whose + ": "), maxf(p.get("SubtitleDuration", 4.0), 2.0))
				else:
					main.note(read, maxf(p.get("SubtitleDuration", 4.0), 2.0))
			"changescript":
				if who:
					give(who, String(p.get("NextScriptTag", "")))
					return
			"waitforplayer":
				var close := maxf(p.get("Distance", 100.0) / 100.0, 3.5)
				while who and is_instance_valid(who) and who.script_of == a["name"] and who.global_position.distance_to(main.player.global_position) > close:
					await get_tree().create_timer(0.3, false).timeout
			"destroyactor":
				main.remove(String(p.get("DestroyTag", "")))
			"sethidden":
				main.show_tag(String(p.get("HideActorTag", "")), not p.get("bHidden", false))
			"setbotscript":
				var bot: Node3D = main.person(String(p.get("TargetTag", "")))
				if not bot:                                        # some maps give only the full name: "Samantha Carter"
					for n in [["neill", "oneill"], ["carter", "carter"], ["jackson", "jackson"], ["teal", "tealc"]]:
						if String(p.get("TargetPlayerName", "")).containsn(n[0]):
							bot = main.person(n[1])
				if bot and (bot != main.player or scene_on):
					give(bot, String(p.get("ScriptTargetTag", "")))
				elif bot:                                          # the player obeys only if a scene begins now
					waiting = String(p.get("ScriptTargetTag", ""))
					waiting_since = Time.get_ticks_msec()
					if main.later_map and hero() != "oneill" and main.person(hero()):      # written for another player, with O'Neill as one of the team: that one does his part, or what it sets off would never come
						give(main.person(hero()), waiting)
			"setimusic", "setimusicstate":
				if not main.front:
					if p.get("SetState", false) or String(action["class"]).to_lower().ends_with("state"):
						main.music.ask_mood(int(p.get("NewState", 0)))
					if p.get("SetActor", false):
						main.music.ask_piece(String(p.get("iMusicActorTag", "")))
			"changelevel":
				if main.unarmed and String(p.get("URL", "")).to_lower().begins_with("m00"):
					continue                                      # after the cell the original loads all of it again; once_more() does with the checkpoint
				main.next_map(String(p.get("URL", "")).get_slice("?", 0).get_file().get_basename().to_upper() if main.later_map else String(p.get("URL", "")))
			_:
				if who and not let_go:
					await act(who, String(action["class"]).to_lower().trim_prefix("action_"), p)
		if who == null and turns > 5000:
			return
	var due: String = LAST_WORDS.get(main.MAP + "/" + a["name"], "")
	if due and not heard.has(due.to_lower()):                 # he came to the end of it without setting that off
		fire(due)
	if who != null and is_instance_valid(who) and who.script_of == a["name"]:
		who.free_will()


## The original's hints name the buttons of its own controller layout; these are the ones here.
func hint(words: String) -> String:
	for h in [["over Tealc", "Aim at Teal'c and press G / LB to select him, then aim at the target and press it again"], ["order SG1 to concentrate", "Aim at the target and press G / LB: SG-1 concentrates its fire on it"],
			["toggle crouch", "Ctrl / B to crouch, right mouse button / LT to aim"], ["Primary fire", "Left mouse button / RT to fire"], ["open the door", "E / Y to open the door"], ["objectives", "Tab / D-pad down shows the objective"]]:
		if words.contains(h[0]):
			return h[1]
	return words


## The original's objectives speak of the doctor by her post; here she is Dr. Fraiser.
func named(words: String) -> String:
	return words.replace("the doctor", "Dr. Fraiser")


## Whose voice it is. In the tutorial the map names O'Neill for every line of Dr. Fraiser.
func voice(p: Dictionary) -> String:
	var name_ := String(p.get("DialogueName", "")).to_lower()
	for ends in {"_dr": "Female_Doctor", "_walter": "Walter", "_grey": "grey"}:      # by radio: the map names who hears it
		if name_.ends_with(ends):
			return {"_dr": "Female_Doctor", "_walter": "Walter", "_grey": "grey"}[ends]
	return String(p.get("TalkerTag", ""))


func pause(time: float) -> void:
	var clock := 0.0
	while clock < time and not (skip and scene_on):
		if not get_tree().paused:                                # the voice waits behind the menu too
			clock += get_process_delta_time()
		await get_tree().process_frame


## A squad has one script together, and here each of them runs it. What it sets off comes from the first who still stands, or a door would open
## and shut again.
func leads(who: Node3D, a: Dictionary) -> bool:
	if not main.later_map or who == null or String(a["class"]) != "TeamScriptedSequence" or not who.get("mates"):
		return true
	for x in who.mates:
		if is_instance_valid(x) and x.health > 0 and x.script_of == a["name"]:
			return x == who
	return true


func give(who: Node3D, tag: String) -> void:
	for a in by_tag.get(tag.to_lower(), []):
		if String(a["class"]).to_lower().ends_with("scriptedsequence"):
			if who.script_of == a["name"]:
				return
			who.script_of = a["name"]
			who.path = PackedVector3Array()
			run(a, who)
			return


func spot(tag: String) -> Variant:
	var who: Node3D = main.person(tag)
	if who:
		return who.global_position + Vector3.UP * 1.2
	for a in by_tag.get(tag.to_lower(), []):
		if a["properties"].has("Location"):
			return main.devices.where(a)
	return null


func act(who: Node3D, what: String, p: Dictionary) -> void:
	match what:
		"setalertness":
			who.alertness = int(p.get("Alertness", 0))
		"setstance":
			who.alertness = 3 if int(p.get("Stance", 0)) > 0 else 0
		"walk", "run", "sprint":
			who.gait = what
			who.crouched = false
		"crouch":
			who.crouched = true
		"jump":
			who.velocity.y = 4.5
		"teleporttopoint":
			var at: Variant = spot(String(p.get("DestinationTag", "")))
			if at != null:
				who.put(at)
				for a in by_tag.get(String(p["DestinationTag"]).to_lower(), []):
					who.face_way(main.heading(a["properties"].get("Rotation", [0, 0, 0])))
		"movetoplayer", "squadmovetoplayer":
			var tries := 0
			while is_instance_valid(who) and who.health > 0 and who.global_position.distance_to(main.player.global_position) > 4.5 and tries < 12 and not over:
				tries += 1
				await who.travel(main.beside(maxi(who.squad_place, 0)))
		"squadgetintoformation":
			pass
		"squadwander":
			who.wander(spot(String(p.get("CenterTag", ""))), p.get("AllowedRadius", 800.0) / 100.0)
		"guardactor", "guardplayer":
			var at: Variant = main.player.global_position if what == "guardplayer" else spot(String(p.get("GuardTargetTag", "")))
			if "guard" in who and at != null:
				who.guard = [null if what == "guardplayer" else at, clampf(p.get("GuardFocusRange", 1000.0) / 100.0, 2.5, 30.0)]
		"waitforanimend":
			var left := 9.0
			while left > 0 and is_instance_valid(who) and who.get("arms") and who.arms.is_playing() and who.arms.current_animation_length - who.arms.current_animation_position > 0.05 and not (skip and scene_on):
				left -= get_process_delta_time()
				await get_tree().process_frame
		"stopanimation":
			if who.get("arms"):
				who.arms.stop()
		"stopshooting":
			who.enemy = null
		"changebotweapon":
			if who.has_method("rearm"):
				who.rearm(object(p.get("newWeapon")).get_extension().to_lower())
		"forcebotenemy":
			var foe: Node3D = main.person(String(p.get("NewEnemyTag", "")))
			if foe and "ordered" in who:
				who.ordered = foe
				who.awake = true
		"usescriptrotation":
			for a in by_tag.get(who_script(who), []):
				who.face_way(main.heading(a["properties"].get("Rotation", [0, 0, 0])))
		"useactor":
			await use_it(who, String(p.get("UseTag", "")))
		"hack":
			await main.devices.bot_hacks(who, String(p.get("HackingPawnTag", "")))
		"vehicleenter", "vehicleexit":
			who.visible = what == "vehicleexit"
		"movetopoint", "squadmoveinformation":
			var at: Variant = spot(String(p.get("DestinationTag", "")))
			if at != null:
				await who.travel(at)
		"setviewtarget":
			who.look_point = spot(String(p.get("ViewTargetTag", "")))
		"turntowardplayer":
			who.look_point = main.player.global_position
			await pause(0.4)
		"playanim":
			who.gesture(String(p.get("BaseAnim", "")), maxf(p.get("AnimRate", 1.0), 0.3))
		"shoottarget":
			var at: Variant = spot(String(p.get("ViewTargetTag", "")))
			for n in int(p.get("NumShots", 1)):
				if at == null or not is_instance_valid(who) or who.health <= 0:
					return
				who.look_point = at
				await get_tree().create_timer(0.7, false).timeout
				if is_instance_valid(who) and who.health > 0 and who != main.player:      # he only looks there: his own gun belongs to whoever plays
					who.shoot(at, 0.6)
		"leavesequence":
			who.free_will()
		"destroypawn":
			who.queue_free()


## Whom somebody looks at: who speaks; and who speaks, the one that spoke before or O'Neill.
func whom(who: Node3D) -> Variant:
	if is_instance_valid(talker):
		if talker != who:
			listener = who if who.global_position.distance_to(talker.global_position) < 5.0 and not is_instance_valid(listener) else listener
			return talker if who.global_position.distance_to(talker.global_position) < 12.0 else null
		if is_instance_valid(addressed) and addressed != who:
			return addressed
		if who != main.player:
			return main.player
		return listener if is_instance_valid(listener) else null
	listener = null
	if who != main.player and not scene_on and who.global_position.distance_to(main.player.global_position) < 3.5:
		return main.player if fmod(Time.get_ticks_msec() / 1000.0 + who.get_instance_id() % 97, 9.0) < 3.0 else null
	return null


func someone_shot() -> bool:
	for who in get_tree().get_nodes_in_group("people"):
		if who.get("fallen"):
			return true
	return false


var by_foot := false                                       # whether what goes off now is the player's own step


func section_end(actions: Array, i: int) -> int:
	while i < actions.size():
		i += 1
		if String(main.actors.get(object(actions[i - 1]), {}).get("class", "")).to_lower() == "action_endsection":
			break
	return i


func who_script(who: Node3D) -> String:
	return String(main.actors.get(who.script_of, {}).get("properties", {}).get("Tag", "")).to_lower()


## Where a tag is on the ground, and which way it looks.
func place_of(tag: String) -> Variant:
	for a in by_tag.get(tag.to_lower(), []):
		if a["properties"].has("Location"):
			return [main.devices.where(a), main.heading(a["properties"].get("Rotation", [0, 0, 0]))]
	var one: Node3D = main.person(tag)
	return [one.global_position, one.rotation.y + PI / 2] if one else null


## Somebody goes to a thing and uses it: sits down at a cannon, sounds the alarm, opens a pod.
func use_it(who: Node3D, tag: String) -> void:
	var gun: Node3D = main.devices.turret_by(tag)
	if gun:
		if gun.global_position.distance_to(who.global_position) > 3.0:
			await who.travel(gun.seat())
		if is_instance_valid(who) and who.health > 0 and is_instance_valid(gun):
			gun.man(who)
		return
	for a in by_tag.get(tag.to_lower(), []):
		if who.global_position.distance_to(main.devices.where(a)) > 3.0:
			await who.travel(main.devices.where(a))
		if not is_instance_valid(who) or who.health <= 0:
			return
		if a["class"] == "HaakenPod":
			main.devices.thaw(a)
		elif not main.devices.used(a):
			if has_kind(a, ["sgusetrigger"]):
				use(a)
			else:
				trigger(a)
		return


## Somebody waits for O'Neill, calls him now and then, and in the end goes back to look for him.
func call_him(a: Dictionary, p: Dictionary, who: Node3D) -> void:
	var clock := 0.0
	var close := maxf(p.get("Distance", 300.0) / 100.0, 3.5)
	while who and is_instance_valid(who) and who.script_of == a["name"] and not over and who.global_position.distance_to(main.player.global_position) > close:
		await get_tree().create_timer(0.3, false).timeout
		clock += 0.3
		if clock > p.get("ImpatienceTime", 12.5):
			clock = 0.0
			if is_instance_valid(who):
				var line := object(p.get("Sound", p.get("ImpatienceSound"))).get_extension().to_lower()
				if line:
					main.say(line, who.global_position + Vector3.UP * 1.5, 0.0, 1.0, 0.0, 16.0, "Voice")


func already(what: String) -> bool:
	var by: String = ALREADY.get(main.MAP + "/" + what.to_lower(), "")
	return by != "" and state[by]["used"]


## His own scene shuts a door behind the player. If he never got through it, for whatever reason, he is set down where the scene was taking him:
## nothing opens that door again.
func bring_through(done: Array, door: String) -> void:
	var to: Variant = null
	for ref in done:
		var act_: Dictionary = main.actors.get(object(ref), {})
		if String(act_.get("class", "")).to_lower().ends_with("movetopoint"):
			to = spot(String(act_["properties"].get("DestinationTag", "")))
	for m in main.movers.get(door, []):
		if to == null or not m["open"] or m["how"] != "TriggerToggle":
			continue
		var leaf: MeshInstance3D = main.nodes[m["name"]][0]
		var box: AABB = leaf.global_transform * leaf.get_aabb()
		var across := Vector3.RIGHT if box.size.x < box.size.z else Vector3.BACK      # it slides along itself, so this holds for the open door too
		var middle := box.get_center()
		if (main.player.global_position - middle).dot(across) * (to - middle).dot(across) <= 0:
			main.player.put(to)


func talk(p: Dictionary) -> void:
	var name_ := String(p.get("DialogueName", "")).to_lower()
	if already(name_):
		fire(p.get("DialogueFinishedEvent", ""))
		return
	await besides(name_, "before")
	while talking > 0 or someone_shot():      # nobody goes on about the shotgun when shot
		await get_tree().process_frame
	talking += 1
	var line: AudioStreamWAV = main.speech(name_)
	var words := String(p.get("SubTitleText", "")).strip_edges()
	var long: float = line.get_length() if line else 1.0 + words.length() * 0.06
	main.screen.subtitle(main.full_name(voice(p)), words, long + 0.4)
	if line and not (skip and scene_on):
		speaker.stream = line
		speaker.volume_db = main.evened(name_, true)
		speaker.play()
		talker = main.person(voice(p))
		if talker:
			talker.speak(name_, line)
	await pause(long + 0.15)
	if skip and scene_on:
		speaker.stop()
		if is_instance_valid(talker) and talker.face:
			talker.face.hush()
	talker = null
	talking -= 1
	await besides(name_, "after")
	said[String(p.get("DialogueFinishedEvent", "")).to_lower()] = Time.get_ticks_msec()
	fire(p.get("DialogueFinishedEvent", ""))


## Lines that were recorded and that no map asks for, said beside one that a map does ask for (tools/talks.py). The words are in captions.json.
const BESIDE := {
	"prol_11_f_oneill": {"before": ["prol_11_d_oneill", "prol_11_e_dr"], "after": ["prol_11_g_dr", "prol_11_h_oneill"]},
	"m02_22_i_oneill": {"before": ["m02_22_a_oneill", "m02_22_b_daniel", "m02_22_c_oneill", "m02_22_d_daniel", "m02_22_e_oneill", "m02_22_f_daniel", "m02_22_g_oneill", "m02_22_h_daniel"]},
	"m02_22_j_daniel": {"after": ["m02_22_k_oneill"]},
	"m04_01_l_oneill": {"before": ["m04_01_a_grunt1", "m04_01_b_oneill", "m04_01_c_grunt", "m04_01_d_oneill", "m04_01_e_grunt", "m04_01_f_oneill", "m04_01_g_grey", "m04_01_h_oneill", "m04_01_i_grey", "m04_01_j_oneill", "m04_01_k_carter"], "after": ["m04_01_m_daniel"]},
	"m16_17_c_colonelganesford": {"before": ["m16_17_a_carter", "m16_17_b_oneill"]},
	"m16_17_m_oneill": {"before": ["m16_17_g_daniel", "m16_17_h_daniel", "m16_17_i_oneill", "m16_17_j_colonelganesford", "m16_17_j2_colonelganesford", "m16_17_k_carter", "m16_17_l_carter"], "after": ["m16_17_n_tealc", "m16_17_o_oneill"]},
	"m17_03_d_oneill": {"before": ["m17_01_a_carter", "m17_02_a_walter", "m17_02_b_hammond", "m17_02_c_walter", "m17_02_d_hammond", "m17_03_a_oneill", "m17_03_b_hammond", "m17_03_c_oneilltealc"]},
	"m17_05_a_carter": {"after": ["m17_05_b_carter", "m17_05_c_oneill", "m17_05_d_carter"]}}
const SPEAKERS := {"dr": "Female_Doctor", "daniel": "jackson", "colonelganesford": "ColonelGanesford", "oneilltealc": "oneill", "grunt": "soldier", "grunt1": "soldier"}


func besides(name_: String, when: String) -> void:
	for l in BESIDE.get(name_, {}).get(when, []):
		if not FileAccess.file_exists(main.content.path_join("speech/" + l + ".wav")):
			continue
		var ends: String = l.get_slice("_", l.get_slice_count("_") - 1)
		await talk({"DialogueName": l, "TalkerTag": SPEAKERS.get(ends, ends), "SubTitleText": captions().get(l, "")})


## The same, where the player comes to a place (in M14B the way ends high over the ground, and they jump): map, where (the original's centimetres), how near in metres.
const THERE := {"M14B": [[4463, -606, -4856], 9.0, ["m14_10_a_tealc", "m14_10_b_carter", "m14_10_c_oneill", "m14_10_d_carter", "m14_10_e_oneill", "m14_10_f_carter"]]}


func wait_there() -> void:
	var t: Array = THERE.get(main.MAP, [])
	if t.is_empty() or main.brief or not FileAccess.file_exists(main.content.path_join("speech/" + t[2][0] + ".wav")):
		return
	while main.player.global_position.distance_to(main.place(t[0])) > t[1] or scene_on:
		await get_tree().create_timer(0.5, false).timeout
	if OS.has_environment("SG1_TEST"):
		print("piece talk there: ", t[2][0])
	for l in t[2]:
		if over:
			return
		var ends: String = l.get_slice("_", l.get_slice_count("_") - 1)
		await talk({"DialogueName": l, "TalkerTag": SPEAKERS.get(ends, ends), "SubTitleText": captions().get(l, "")})


var heard_words := {}

func captions() -> Dictionary:
	if heard_words.is_empty():
		heard_words = JSON.parse_string(FileAccess.get_file_as_string(main.content.path_join("captions.json")))
	return heard_words


# ---- scenes: a camera that goes from point to point

static func aim(at: Vector3, r: Array) -> Transform3D:
	var pitch: float = wrapf(r[0] * PI / 32768.0, -PI, PI)
	var yaw: float = r[1] * PI / 32768.0
	var ahead := Vector3(cos(pitch) * cos(yaw), sin(pitch), cos(pitch) * sin(yaw))
	return Transform3D(Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.99 else Vector3.RIGHT), at)


static func inner(list: Variant, key: String) -> Variant:
	if list is Array:
		for x in list:
			if x is Dictionary and x.get("name") == key:
				return x.get("value")
	return null


## Scene cameras the original has so close that they stand inside somebody here: another place, and what they look at.
const CLOSE := {"M00/InterpolationPoint11": [[990.0, 7548.0, 88.0], [868.0, 7571.0, 84.0]]}


func point(ref: Variant) -> Variant:
	var a: Dictionary = main.actors.get(object(ref), {})
	if a and CLOSE.has(main.MAP + "/" + a["name"]):
		var c: Array = CLOSE[main.MAP + "/" + a["name"]]
		return Transform3D(Basis.IDENTITY, main.place(c[0])).looking_at(main.place(c[1]))
	return aim(main.devices.where(a), a["properties"].get("Rotation", [0, 0, 0])) if a else null


## A scene that moves a thing of the map, not the camera. Here only its events and its time count.
func background(p: Dictionary) -> void:
	fire(p.get("EventStart", ""))
	var moved: Node3D = main.devices.thing(object(p.get("AffectedActor")))
	if moved:
		if moved.has_method("free_will") and "goal" in moved:
			moved.goal = Vector3.INF
		moved.show()
	var last: Variant = null
	for ref in p.get("Actions", []):
		var action: Dictionary = main.actors.get(object(ref), {})
		if action.is_empty():
			continue
		for s in action["properties"].get("SubActions", []):
			var sub: Dictionary = main.actors.get(object(s), {})
			if sub and sub["class"] == "SubActionTrigger":
				get_tree().create_timer(sub["properties"].get("Delay", 0.0) + 0.01, false).timeout.connect(fire.bind(sub["properties"].get("EventName", "")))
		var to: Variant = point_as_is(action["properties"].get("IntPoint"))
		if moved and is_instance_valid(moved) and to != null:
			last = await glide(moved, last, to, action["properties"])
			continue
		await get_tree().create_timer(action["properties"].get("Duration", 0.0) + 0.01, false).timeout
	if moved == null or is_instance_valid(moved):
		fire(p.get("EventEnd", ""))
		fire(p.get("NextSceneTag", ""))


## Where such a scene brings a thing, with the thing's own axes.
func point_as_is(ref: Variant) -> Variant:
	var a: Dictionary = main.actors.get(object(ref), {})
	return Transform3D(main.turned(a["properties"].get("Rotation", [0, 0, 0])), main.place(a["properties"]["Location"])) if a else null


## Carries a thing from one point to the next, along the curve the original gives it.
func glide(what: Node3D, from: Variant, to: Transform3D, q: Dictionary) -> Transform3D:
	var time: float = q.get("Duration", 0.0)
	var ship: bool = what.has_method("bomb") or what in main.cars      # those look along another axis than the pieces of the map
	var own := Basis(Vector3.UP, -PI / 2) if ship else Basis.IDENTITY
	var size_ := what.global_basis.get_scale()
	var begin_: Transform3D = from if from != null else Transform3D(what.global_basis.orthonormalized() * own.inverse(), what.global_position)
	var clock := 0.0
	var before := what.global_position
	while clock < time and is_instance_valid(what) and not over:
		var t := clock / time
		var at := begin_.origin.lerp(to.origin, t)
		if q.get("PathStyle", 0) == 1:
			at = begin_.origin.bezier_interpolate(begin_.origin + main.place(q.get("StartControlPoint", [0, 0, 0])), to.origin + main.place(q.get("EndControlPoint", [0, 0, 0])), to.origin, t)
		what.global_transform = Transform3D((begin_.basis.orthonormalized().slerp(to.basis.orthonormalized(), t) * own).scaled_local(size_), at)
		var d := get_physics_process_delta_time()
		if "velocity" in what:
			what.velocity = (at - before) / d
		before = at
		clock += d
		if scene_on and skip:
			break
		await get_tree().physics_frame
		while get_tree().paused:
			await get_tree().physics_frame
		if is_instance_valid(what) and what.get("dead") != null and what.dead > 0:
			return to
	if is_instance_valid(what):
		what.global_transform = Transform3D((to.basis.orthonormalized() * own).scaled_local(size_), to.origin)
	return to


func play_scene(a: Dictionary) -> void:
	if a["properties"].get("Affect", 0) == 1:
		background(a["properties"])
		return
	var asked := Time.get_ticks_msec()
	if main.later_map and scene_on and not state[a["name"]]["used"]:      # one scene calls the next with its last words: that one comes when it is over
		state[a["name"]]["used"] = true
		while scene_on and Time.get_ticks_msec() - asked < 30000:
			await get_tree().process_frame
		state[a["name"]]["used"] = scene_on
	if scene_on or state[a["name"]]["used"]:
		return
	state[a["name"]]["used"] = true
	var p: Dictionary = a["properties"]
	var steps: Array = p.get("Actions", [])
	if steps.is_empty():
		return
	scene_on = true
	hero_moved = false
	skip = false
	scene_tag = String(a["properties"].get("Tag", "")).to_lower()
	scene_began = asked                                        # what was said since the call counts
	main.screen.fade(0.0, 0.8)
	fire(p.get("EventStart", ""))
	var player: CharacterBody3D = main.player
	var camera := Camera3D.new()
	camera.fov = 48
	camera.near = 0.05
	main.add_child(camera)
	camera.current = not main.front                          # the menu looks from its own place
	player.scripted = true
	main.screen.cinema(true)
	player.leave_car()
	# The original plays each mission as one of the four. Whoever that is here has his part; the player has O'Neill's.
	var part := String(p.get("PlayerScriptTag", ""))
	var actor: Node3D = main.person(part.get_slice("_", 1))
	if not actor and main.later_map and hero() != "oneill" and part.containsn(hero()):
		actor = main.person(hero())
	give(actor if actor else player, part)
	if waiting and Time.get_ticks_msec() - waiting_since < 400:
		give(player, waiting)
		if main.later_map and hero() != "oneill" and main.person(hero()) and main.person(hero()).script_of == player.script_of:      # not both
			main.person(hero()).script_of = ""
	waiting = ""
	if main.later_map:                                        # the script that called the scene gets to its own waiting first, as in the original
		await get_tree().process_frame
		await get_tree().process_frame
	var here: Variant = null
	var look := [0, null]
	to_come = steps.filter(func(r): return String(r).to_lower().begins_with("matactionwaitforevent")).size()
	for ref in steps:
		var action: Dictionary = main.actors.get(object(ref), {})
		if action.is_empty():
			continue
		var q: Dictionary = action["properties"]
		var time: float = q.get("Duration", 0.0)
		for s in q.get("SubActions", []):
			extra(main.actors.get(object(s), {}), time, look, camera)
		var to: Variant = point(q.get("IntPoint"))
		if String(action["class"]).to_lower() == "matactionwaitforevent":
			if to != null:
				camera.global_transform = view(to, look)
				here = to
			if heard.get(String(q.get("ExternalEvent", "")).to_lower(), -1) < scene_began:      # they may have been quicker than the camera
				if can_come(String(q.get("ExternalEvent", "")).to_lower()):
					await until(q.get("ExternalEvent", ""), time * 2.0 + 10.0)
				else:
					await quiet(time)
			to_come -= 1
		elif to != null:
			var from: Transform3D = here if here != null else to
			var clock := 0.0
			while clock < time and not skip:
				var t := clock / time
				var at: Vector3 = from.origin.lerp(to.origin, t)
				if q.get("PathStyle", 0) == 1:
					at = from.origin.bezier_interpolate(from.origin + main.place(q.get("StartControlPoint", [0, 0, 0])), to.origin + main.place(q.get("EndControlPoint", [0, 0, 0])), to.origin, t)
				camera.global_transform = view(Transform3D(from.basis.slerp(to.basis, smoothstep(0.0, 1.0, t)), at), look)
				if not get_tree().paused:                        # else the scene is over before he has walked his way, and the door shuts before him
					clock += get_process_delta_time()
				await get_tree().process_frame
			here = to
			camera.global_transform = view(to, look)
	for n in 3:
		await get_tree().process_frame
	scene_on = false
	if skip:
		skipped_at = Time.get_ticks_msec()
	skip = false
	player.scripted = false
	player.free_will()
	if hero_moved:                                            # as in mission 19, where the rings take only the map's own player away: the two change places
		var stand: Node3D = main.person(hero())
		if stand and stand.global_position.distance_to(player.global_position) > 15.0:
			var old: Vector3 = player.global_position
			player.put(stand.global_position)
			player.yaw = stand.rotation.y
			player.facing = player.yaw
			stand.put(old)
	hero_moved = false
	player.camera.current = true
	camera.queue_free()
	main.screen.cinema(false)
	scene_done.emit()
	fire(p.get("EventEnd", ""))                               # many maps of the later missions go on only at this
	fire(p.get("NextSceneTag", ""))
	if String(p.get("Tag", "")) == "Mat_brig":
		once_more(a)


## Whether anything in the map calls that event. Some scenes wait for lines that were cut: mission 2 began with fifty seconds in which nobody did anything.
func can_come(event_: String) -> bool:
	return event_ != "" and main.actors.values().any(func(a): return a["properties"].keys().any(func(k): return k != "ExternalEvent" and names(a["properties"][k], event_)))


func names(what: Variant, event_: String) -> bool:
	if what is String:
		return what.to_lower() == event_
	if what is Array:
		return what.any(func(x): return names(x, event_))
	if what is Dictionary:
		return what.values().any(func(x): return names(x, event_))
	return false


## Until nobody has said anything for three seconds, but no longer than the map itself would wait.
func quiet(longest: float) -> void:
	var clock := 0.0
	var still := 0.0
	while clock < longest and still < 3.0 and not skip:
		if not get_tree().paused:
			clock += get_process_delta_time()
			still = 0.0 if talking > 0 else still + get_process_delta_time()
		await get_tree().process_frame


## A shot of the player goes on for a bit behind what it hits, through a wire or a pane, and somebody of the base stands there.
func shot_through(from: Vector3, to: Vector3) -> void:
	if scene_on or marks.is_empty():
		return
	to += (to - from).normalized() * 1.2
	for m in marks:
		var s: Dictionary = state[m["actor"]["name"]]
		if s["used"] or not s["on"]:
			continue
		if main.later_map:                                      # out there such a place is a thing to be shot at
			var q: Dictionary = m["actor"]["properties"]
			var near_: Vector3 = Geometry3D.get_closest_point_to_segment(m["at"], from, to) - m["at"]
			if Vector2(near_.x, near_.z).length() < q.get("CollisionRadius", 40.0) / 100.0 + 0.1 and absf(near_.y) < q.get("CollisionHeight", 40.0) / 100.0 + 0.1:
				s["used"] = q.get("bTriggerOnceOnly", false)
				fire(q.get("Event", ""))
			continue
		for who in get_tree().get_nodes_in_group("people"):
			if who == main.player or who.get("down") == null or who.down > 0 or who.global_position.distance_to(m["at"]) > 2.0:
				continue
			var feet: Vector3 = who.global_position
			var near := Geometry3D.get_closest_points_between_segments(from, to, feet + Vector3.UP * 0.2, feet + Vector3.UP * 1.7)
			if near[0].distance_to(near[1]) < 0.35:
				s["used"] = true
				fire(m["actor"]["properties"].get("Event", ""))
				return


## After the cell the original loads the last checkpoint. Here everybody stands up again and the scripts that watch for such a shot begin anew.
func once_more(scene: Dictionary) -> void:
	state[scene["name"]]["used"] = false
	for m in marks:
		var event := String(m["actor"]["properties"].get("Event", "")).to_lower()
		if state[m["actor"]["name"]]["used"]:
			state[m["actor"]["name"]]["used"] = false
			heard.erase(event)
			for a in main.actors.values():
				if has_kind(a, ["scriptedtrigger"]) and waits_for(a, event):
					run(a, null)
	for who in get_tree().get_nodes_in_group("people"):
		if who.get("fallen"):
			who.fallen = false
			who.stunned = false
			who.down = 0.0
			who.get_up_now()
	main.revive()
	main.screen.fade(0.0, 0.8)
	main.note("Back at the last checkpoint. Do not shoot your own people.", 5.0)


func waits_for(a: Dictionary, event: String) -> bool:
	for ref in a["properties"].get("Actions", []):
		var act: Dictionary = main.actors.get(object(ref), {})
		if act and String(act["properties"].get("ExternalEvent", "")).to_lower() == event:
			return true
	return false


func view(t: Transform3D, look: Array) -> Transform3D:
	if look[0] == 1 and look[1] != null and t.origin.distance_to(look[1]) > 0.2:
		return t.looking_at(look[1])
	return t


func extra(s: Dictionary, _time: float, look: Array, camera: Camera3D) -> void:
	if s.is_empty():
		return
	var p: Dictionary = s["properties"]
	await pause(p.get("Delay", 0.0))
	match String(s["class"]):
		"SubActionCameraShake":
			main.devices.shake(camera.global_position if is_instance_valid(camera) else main.player.global_position, 1000.0, 0.05, maxf(p.get("Duration", 1.0), 0.3))
		"SubActionTrigger":
			fire(p.get("EventName", ""))
		"SubActionFade":
			while p.get("bFadeOut", true) and to_come > 0 and scene_on:      # the original counts seconds here, and would go dark while they still talk
				await get_tree().process_frame
			if not scene_on:
				return
			main.screen.fade(1.0 if p.get("bFadeOut", true) else 0.0, 0.1 if skip else p.get("Duration", 1.0))
		"SubActionFOV":
			var wide: Variant = inner(p.get("FOV"), "Max")
			if wide and is_instance_valid(camera):
				camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(wide) / 2.0) * 0.75))
		"SubActionOrientation":
			look[0] = inner(p.get("CamOrientation"), "CamOrientation")
			var a: Dictionary = main.actors.get(object(inner(p.get("CamOrientation"), "LookAt")), {})
			look[1] = main.place(a["properties"]["Location"]) if a else null

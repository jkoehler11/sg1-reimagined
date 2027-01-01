extends Node
## What to do now, in plain words, for missions whose own aims leave gaps. The original of mission 4 names four aims in half an hour, with a mark where one has
## to stand; that the Jaffa across the valley have to be shot, and which, it leaves to the player. Here each stretch has an aim that stays on the screen, a mark
## in red over everybody who has to fall, and the Humvee that is to be protected is marked as well. The map's own script goes on as it is: STEPS only listen to it.
## Tests: the log says "piece goal" for each new aim, and how many are marked, and a picture of the screen is taken twice.

# name: the aim; more: a line below it at first; from: the events of the map that begin it (any of them); to: those that end it; at: where to go (the original's
# centimetres); foes: whoever came from these places, or sits at a cannon ("posts"), or anybody who fights ("all").
const STEPS := {
	"M04A": [
		{"name": "Climb with Daniel to the ledge above the valley", "more": "From there you cover Carter and Teal'c, who drive through the valley below.", "from": [], "to": ["vp1_matinee"], "at": [-3854, -7999, -4927]},
		{"name": "Protect the Humvee: shoot the Jaffa across the valley", "more": "Red marks show them. Hold the right mouse button (LT) to look through the sights.", "from": ["vp1_matinee"], "to": ["vp1_soldier1_rescued", "objective_vantagepoint2"], "at": [-3854, -7999, -4927], "foes": ["vp1_j_is1", "vp1_j_is2", "vp1_j_is4", "posts"], "car": true},
		{"name": "Go along the ridge to the next lookout", "more": "Carter has the first man. Now she needs cover further on.", "from": ["vp1_soldier1_rescued", "objective_vantagepoint2"], "to": ["bridge_pathing"], "at": [-1549, -6975, -4820], "car": true},
		{"name": "Fight your way past the snipers to the lever of the drawbridge", "more": "The Jaffa lie on the rocks. The bridge is up: a lever on this side lowers it.", "from": ["bridge_pathing"], "to": ["lever1"], "at": [623, -3306, -4413], "foes": ["is_prevp2ambush_jsniper1", "is_prevp2ambush_jsniper2", "is_prevp2ambush_jsniper3", "is_prevp2ambush_jsniper4"], "walk": true},
		{"name": "Cross the drawbridge to the next lookout", "from": ["lever1"], "to": ["objective2_vantagepoint2"], "at": [1080, -8073, -4723]},
		{"name": "Shoot the Jaffa at the staff cannons that pin Carter down", "more": "There are two cannons on the other side of the valley. Red marks show who sits at them.", "from": ["objective2_vantagepoint2"], "to": ["objective2_vantagepoint2complete"], "at": [1240, -8064, -4560], "foes": ["vp2_j_is1", "posts"], "car": true},
		{"name": "Go on along the ridge towards the ruins", "more": "The way ahead is free for Carter. Meet her at the next lookout.", "from": ["objective2_vantagepoint2complete"], "to": ["vp2_jmed_is1"], "at": [5432, -6983, -4816]},
		{"name": "Ambush! Fight off the Jaffa", "more": "The door ahead opens when they are beaten.", "from": ["vp2_jmed_is1"], "to": ["vp2_jmed_door"], "at": [7300, -6950, -4800], "foes": ["vp2_jmed_is1", "vp2_jmed_is2", "vp2_jmed_is3", "vp2_jmed_is4"], "walk": true},
		{"name": "Go through the door to the last lookout", "from": ["vp2_jmed_door"], "to": [], "at": [7619, -6397, -4804]},
	],
	"M04B": [
		{"name": "Go to the edge above the valley", "more": "Carter is on her way to Lieutenant Sheridan, who was shot down there.", "from": [], "to": ["rt_junction2_jaffa1"], "at": [8208, -6640, -5400]},
		{"name": "Shoot the Jaffa snipers before they get Sheridan", "more": "Carter cannot drive on until they are gone. Red marks show them.", "from": ["rt_junction2_jaffa1"], "to": ["counter_junction2_jaffasnipersdead"], "at": [8208, -6640, -5400], "foes": ["rt_junction2_jaffa1", "rt_junction2_jaffa2", "rt_junction2_jaffa3", "rt_junction2_jaffa4", "vp4_j_is5", "posts"], "car": true},
		{"name": "Keep the way to Sheridan clear for the Humvee", "from": ["counter_junction2_jaffasnipersdead"], "to": ["vp4_hummvee_objective"], "at": [8208, -6640, -5400], "foes": ["all"], "car": true},
		{"name": "Shoot the Jaffa at the staff cannon so that Carter can drive on", "from": ["vp4_hummvee_objective"], "to": ["vehiclepath4"], "at": [8208, -6640, -5400], "foes": ["posts", "vp4_j_is1", "vp4_j_is2", "vp4_j_is5"], "car": true},
		{"name": "Hold the lookout while Carter gets Grey's men out of the ruins", "more": "Watch your back: Jaffa are looking for you as well.", "from": ["vehiclepath4"], "to": ["objective_returntrip"], "at": [8208, -6640, -5400], "foes": ["all"]},
		{"name": "Cover the Humvee on its way out: shoot the Jaffa at the bridge", "more": "They have everybody on board. Red marks show who is in their way.", "from": ["objective_returntrip"], "to": ["hummvee_escaped_mat_t"], "at": [8208, -6640, -5400], "foes": ["all"], "car": true},
		{"name": "They are through! Run back to the Stargate with Daniel", "from": ["hummvee_escaped_mat_t"], "to": [], "at": [7148, -5992, -5464]},
	],
}
var main: Node3D
var steps: Array = []
var now := -1
var foes: Array = []                                       # who is marked
var next := 0.0
var car: Node3D
var hit_at := -10.0                                        # when the Humvee was last shot at (seconds)


static func has(map: String) -> bool:
	return STEPS.has(map)


func _ready() -> void:
	steps = STEPS[main.MAP]


func _process(delta: float) -> void:
	if not main.mission or main.mission.over:
		return
	next -= delta
	if next > 0.0:
		return
	next = 0.12
	var heard: Dictionary = main.mission.heard
	var at := 0
	for i in steps.size():                                    # the last one that has begun; what has ended is behind us, whatever was skipped
		var s: Dictionary = steps[i]
		if i == 0 or s["from"].any(func(e): return heard.has(e)):
			at = i
	while at < steps.size() - 1 and steps[at]["to"].any(func(e): return heard.has(e)) and at + 1 < steps.size():
		at += 1
	if at != now:
		now = at
		if OS.has_environment("SG1_TEST"):
			print("piece goal %d of %d: %s" % [now + 1, steps.size(), steps[now]["name"]])
			for wait in [2.5, 14.0]:
				get_tree().create_timer(wait).timeout.connect(photo.bind("goal%02d-%02d" % [now + 1, int(wait)]))
	var many := foes.size()
	foes = marked()
	if OS.has_environment("SG1_TEST") and foes.size() != many:
		print("piece goal %d: %d marked" % [now + 1, foes.size()])
	if not is_instance_valid(car):
		for c in main.cars:
			if c.kind == "Hummvee":
				car = c


## Who has to fall now.
func marked() -> Array:
	var from: Array = steps[now].get("foes", [])
	if from.is_empty() or main.mission.scene_on:
		return []
	var out := []
	for who in get_tree().get_nodes_in_group("team1"):
		if not who.visible or who.dead > 0 or who.health <= 0:
			continue
		if "all" in from or String(who.get_meta("came_by", "")) in from or "posts" in from and who.get("post"):
			out.append(who)
	return out


## The aim as mission.gd gives it to the screen, the compass and the map.
func goal() -> Dictionary:
	if now < 0:
		return {}
	var s: Dictionary = steps[now]
	var o := {"name": s["name"], "more": s.get("more", ""), "at": main.place(s["at"]), "stays": true, "foes": foes, "car": car if s.get("car") and is_instance_valid(car) else null}
	return o


func photo(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join(name_ + ".jpg"), 0.9)

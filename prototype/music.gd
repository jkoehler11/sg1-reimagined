extends Node
## The original's music: pieces of a bar or two, each of which names what may follow it. The map's script asks for a mood (calm, tense, fight),
## and the music finds its way there from bar to bar, over the bridges made for it. The rules are those of the game's IMusicActor and IMusicController.

const NONE := 0
const CALM := 1
const TENSE := 2
const FIGHT := 3
const MOODS := ["silence", "calm", "tense", "fight"]
const RATE := 44100
# Scenes of our own staging have mission 2's music, but these: the prologue has the score of mission 20, Anubis's stronghold, which no map of the original plays.
const LENT := {"PROLOGUE": ["m20", "20"], "HOMECOMING": ["m20", "20"], "FINALE": ["m21", "21"]}
var main: Node3D
var pieces := {}                                           # tag of the music actor: {folder, list, number of a name}
var current := {}
var target := {}
var mood := NONE
var piece := -1
var file: FileAccess
var start_in := -1.0
var fade := 1.0
var stopping := false
var out := AudioStreamPlayer.new()
var feed: AudioStreamGeneratorPlayback
var played := []                                           # for tests
var pause_ := 0                                            # what the sound missed while nothing was to be heard, between two pieces
var short := 0                                             # how often the sound ran dry


static func fields(list: Array) -> Dictionary:
	var d := {}
	for x in list:
		d[String(x["name"]).to_lower()] = x["value"]
	return d


func _ready() -> void:
	var from: Array = main.actors.values() if not main.brief else JSON.parse_string(FileAccess.get_file_as_string(main.content.path_join("M02A/actors.json")))["actors"]      # the talk has the music of the mission it leads to
	for a in from:
		if a["class"] != "IMusicActor":
			continue
		var p: Dictionary = a["properties"]
		var m := {"folder": main.content.path_join("music/" + String(p.get("myDirectory", "")).to_lower()), "list": [], "number": {}}
		for s in p.get("segments", []):
			var f := fields(s)
			m["number"][String(f["segmentname"]).to_lower()] = m["list"].size()
			m["list"].append({"name": String(f["segmentname"]).to_lower(), "mood": int(f.get("state", 0)), "starts": f.get("typestart", false), "loops": f.get("typeloop", false), "next": f.get("transition", [])})
		for s in m["list"]:
			var after := []
			for t in s["next"]:
				var n: int = m["number"].get(String(fields(t).get("filename", "")).to_lower(), -1)
				if n >= 0:
					after.append(n)
			s["next"] = after
		for s in m["list"]:                                      # to which moods it leads
			s["to"] = s["next"].map(func(n): return m["list"][n]["mood"]) + ([s["mood"]] if s["loops"] else [])
		pieces[String(p.get("Tag", "")).to_lower()] = m
	if main.brief and LENT.has(main.staged):
		var m := whole(LENT[main.staged][0], LENT[main.staged][1])
		if m["list"]:
			pieces["imusicactora"] = m
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = RATE
	stream.buffer_length = 1.0
	out.stream = stream
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	out.bus = "Music"
	if OS.has_environment("SG1_RECORD"):
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), AudioEffectRecord.new(), 0)
		(AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0) as AudioEffectRecord).set_recording_active(true)
	add_child(out)


## A score as a whole. What may follow what is as in all the others: calm bars (n) one after the other, one that leads into the fight (nc), the fight (c), one that leads out of it (cn).
func whole(folder: String, number: String) -> Dictionary:
	var m := {"folder": main.content.path_join("music/" + folder), "list": [], "number": {}}
	var bars := 0
	while FileAccess.file_exists(m["folder"].path_join("%s_%02d_n.f32" % [number, bars + 1])):
		bars += 1
	var kinds := [["n", 1, ["n", "nc"]], ["nc", 1, ["c"]], ["c", 3, ["c", "cn"]], ["cn", 3, ["n"]]]
	var first := {}
	for k in kinds.size():
		first[kinds[k][0]] = k * bars
	for k in kinds:
		for i in bars:
			m["list"].append({"name": "%s_%02d_%s" % [number, i + 1, k[0]], "mood": k[1], "starts": i == 0 and k[1] == 1, "loops": false, "next": k[2].map(func(n): return first[n] + (i + 1) % bars)})
	for s in m["list"]:
		s["to"] = s["next"].map(func(n): return m["list"][n]["mood"])
	return m


## No score of the original has pieces for "tense": whoever asks for it hears the calm ones. at_once: without the usual moment of quiet before the first bar.
func ask_mood(to: int, at_once := false) -> void:
	if to == TENSE:
		to = CALM
	mood = to
	if to == NONE:
		stopping = piece >= 0
		start_in = -1.0
	elif current and (piece < 0 or stopping) and target.is_empty():
		start_in = 0.1 if at_once else 2.0


func ask_piece(tag: String) -> void:
	var m: Dictionary = pieces.get(tag.to_lower(), {})
	if m.is_empty() or m == current and target.is_empty():
		return
	if piece < 0:
		current = m
		if mood != NONE:
			start_in = 2.0
	elif m == current:
		target = {}
	else:
		target = m
		stopping = true


## The first bar: one that may begin and leads to the mood.
func begin() -> void:
	var fit := []
	for i in current["list"].size():
		if current["list"][i]["starts"] and mood in current["list"][i]["to"]:
			fit.append(i)
	if fit:
		if feed and out.playing:
			pause_ = feed.get_skips() - short
		stopping = false
		fade = 1.0
		enter(fit.pick_random())


func enter(n: int) -> void:
	piece = n
	file = null
	if n < 0:
		return
	var s: Dictionary = current["list"][n]
	file = FileAccess.open(current["folder"].path_join(s["name"] + ".f32"), FileAccess.READ)
	if OS.has_environment("SG1_TEST"):
		played.append(s["name"])
	if not out.playing:
		out.play()
		feed = out.get_stream_playback()
		pause_ = -short
	if not file:
		piece = -1


func following() -> int:
	var list: Array = current["list"]
	var here: Dictionary = list[piece]
	var fit := []
	if here["mood"] == mood and mood in here["to"]:
		fit = here["next"].filter(func(n): return list[n]["mood"] == mood and mood in list[n]["to"])
		if here["loops"]:
			fit.append(piece)
	else:
		for far in [1, 2]:
			fit = here["next"].filter(func(n): return list[n]["mood"] == mood if far == 1 else mood in list[n]["to"])
			if fit:
				break
	return fit.pick_random() if fit else -1


func _process(delta: float) -> void:
	if start_in > 0 and not stopping:
		start_in -= delta
		if start_in <= 0 and current and mood != NONE:
			begin()
	if piece < 0 or not feed:
		return
	if stopping:
		fade -= delta / 2.0
		if fade <= 0:
			stopping = false
			fade = 1.0
			piece = -1
			file = null
			out.stop()
			feed = null
			if target:
				current = target
				target = {}
				if mood != NONE:
					start_in = 0.5
			return
	out.volume_db = linear_to_db(maxf(main.options.values["music"] * 0.55 * maxf(fade, 0.0), 0.0001))
	var before := short
	short = maxi(short, feed.get_skips() - pause_)
	if short > before and OS.has_environment("SG1_TEST"):
		print("piece music gap at %.1f s: %d, frame of %.0f ms" % [Time.get_ticks_msec() / 1000.0, short - before, get_process_delta_time() * 1000.0 / Engine.time_scale])
	var room := feed.get_frames_available()
	while room > 0 and file:
		var part := file.get_buffer(mini(room, 8192) * 8)
		if part.size() >= 8:
			var frames := part.to_vector2_array()
			feed.push_buffer(frames)
			room -= frames.size()
		if file.eof_reached() or file.get_position() >= file.get_length():
			enter(following())

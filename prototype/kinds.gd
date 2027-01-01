extends RefCounted
## Who the enemies and allies of the later missions are: which model stands for which mesh of the original, what they carry, how they move, how fast they are.

## The first word found in the name of the original's mesh decides.
const BY_MESH := [
	["jaffa_horus_heavy", "horush"], ["jaffa_horus_medium", "horusm"], ["jaffa_horus", "horusl"],
	["jaffa_jackal_heavy", "jackalh"], ["jaffa_jackal_medium", "jackalm"], ["jaffa_jackal", "jackall"],
	["jaffa_serpent_heavy", "serpenth"], ["jaffa_captain", "captain"], ["jaffa", "jaffa"],
	["super_soldier", "kull_"], ["haaken_grunt", "haaken"], ["haaken_warrior", "warrior"], ["haaken_leader", "leader"],
	["goauld_firstprime", "goauld"], ["tokra_selmak", "selmak"], ["tokra_generic", "tokra"], ["councilor_male", "councillor"], ["councilor_female", "councillorf"],
	["langaran", "langaran"], ["oma", "oma"], ["goa_drone", "drone"], ["veh_teltak", "teltak"], ["veh_deathglider", "glider"], ["veh_alkesh", "alkesh"],
	["grey", "grey"], ["doctor", "doctor"], ["hammond", "hammond"], ["walter", "walter"], ["engineer", "engineer"],
	["crew_tealc", "tealc"], ["crew_carter", "carter"], ["crew_jackson", "jackson"], ["crew_oneill", "oneill"]]
const JAFFA := ["jaffa", "prime", "horusl", "horusm", "horush", "jackall", "jackalm", "jackalh", "serpenth", "captain"]
const BARE := ["doctor", "hammond", "walter", "engineer", "siler", "goauld", "selmak", "councillor", "councillorf", "oma", "jonas", "shifu"]
## Never against O'Neill, whatever the original leaves unsaid.
const FRIENDS := ["soldier", "doctor", "hammond", "walter", "engineer", "siler", "tokra", "selmak", "councillor", "councillorf", "langaran", "oma", "tealc", "carter", "jackson", "grey"]
## How much some bear, from the original's System/tweak/Pawns. A shot of its P90 takes 50 there and 15 here, so these are 0.3 of its numbers.
## The classes themselves say 100 for all of them, and missions 1, 2 and 5 are played with that.
const TOUGH := {"serpentl": 90, "serpentm": 210, "serpenth": 720, "horusl": 105, "horusm": 240, "horush": 780, "jackall": 135, "jackalm": 285, "jackalh": 900,
	"captain": 1020, "haaken": 450, "haaken_warrior": 750, "haakenleader": 3000, "goauldgrahamcoulder": 1800, "goauld": 1500, "goauldfirstprime": 3000}
const FLIES := ["teltak", "glider", "alkesh", "drone"]
## Who plays with O'Neill, where it is not all three.
const TEAMS := {"M04A": ["jackson"], "M04B": ["jackson"]}
## Classes of the original by which its scripts spawn or arm somebody.
const WEAPONS := {"staffweapon": "staff", "p90prototype": "p90", "zatgun": "zat", "shotgun": "spas12", "pistolprototype": "pistol", "sniperrifle": "p90", "shockgrenade": "", "goauldribbondevice": "ribbon", "kulldisruptor": "disruptor", "handoflight": "ribbon", "binoculars": "", "stinger": "stinger"}
## What each energy weapon does: metres a second, damage, colour, how far its blast reaches, and its sounds.
const BOLTS := {
	"haaken": {"speed": 34.0, "damage": 34.0, "glow": Color(0.35, 1.0, 0.5), "core": Color(1.2, 7.0, 2.2), "size": [0.06, 0.5], "fire": "haakenchargefire", "hit": "haakenimpact"},
	"kull": {"speed": 45.0, "damage": 30.0, "glow": Color(1.0, 0.45, 0.2), "core": Color(8.0, 2.4, 0.8), "size": [0.06, 0.7], "fire": "kullfire", "hit": "kullimpact"},
	"cannon": {"speed": 100.0, "damage": 150.0, "glow": Color(1.0, 0.55, 0.2), "core": Color(9.0, 3.6, 1.0), "size": [0.16, 1.4], "blast": 3.0, "fire": "staffcannonfire", "hit": "staffimpact"},
	"drone": {"speed": 40.0, "damage": 40.0, "glow": Color(1.0, 0.7, 0.3), "core": Color(7.0, 4.0, 1.4), "size": [0.08, 0.5], "fire": "drone_fire1", "hit": "drone_impact1"},
	"disruptor": {"speed": 60.0, "damage": 750.0, "glow": Color(0.4, 0.6, 1.0), "core": Color(2.0, 4.0, 9.0), "size": [0.07, 0.8], "fire": "kullfire", "hit": "zatimpact"},
	"stinger": {"speed": 38.0, "damage": 600.0, "glow": Color(1.0, 0.7, 0.4), "core": Color(6.0, 4.5, 2.5), "size": [0.09, 0.9], "blast": 8.0, "fire": "stingerfire", "hit": "explosion1"},
	"bomb": {"speed": 26.0, "damage": 260.0, "glow": Color(1.0, 0.5, 0.2), "core": Color(8.0, 3.2, 1.0), "size": [0.35, 0.9], "blast": 7.0, "fire": "alkeshbomb", "hit": "explosion1"}}


static func file_of(mesh: String) -> String:
	for w in BY_MESH:
		if mesh.contains(w[0]):
			return w[1]
	return "soldier"


static func arm_of(file: String) -> String:
	if file in JAFFA or file in ["tealc"]:
		return "staff"
	return "" if file in BARE or file in FLIES else {"haaken": "haaken", "warrior": "haaken", "leader": "haaken", "kull_": "kull"}.get(file, "p90")


## Which moves he has: body.gd, SETS.
static func moves_of(file: String, arm: String) -> String:
	if file in JAFFA:
		return "jaffa"
	return {"haaken": "haaken", "warrior": "haaken", "leader": "haaken", "kull_": "kull"}.get(file, {"staff": "staff", "": "bare", "zat": "zat", "spas12": "spas12"}.get(arm, "p90"))


static func pace_of(file: String) -> float:
	if file in JAFFA:
		return 3.75
	return {"kull_": 3.2, "haaken": 5.4, "warrior": 4.4, "leader": 4.4}.get(file, 5.6)


## The model that is seen in his hands, if there is one.
static func model_of(arm: String) -> String:
	return {"haaken": "haakenmk1", "kull": "", "ribbon": "", "disruptor": "p90", "": ""}.get(arm, arm)


static func voice_of(file: String, kind: String) -> String:
	if file in ["haaken", "warrior", "leader"]:
		return "haaken"
	if file == "kull_":
		return "kull"
	if kind.ends_with("H") or kind.contains("Captain"):         # as in the original; the light ones, who are most, get any voice
		return "heja"
	return "meja" if kind.ends_with("M") else ""


## The name of somebody who stands above all other enemies, for the bar at the top of the screen (boss.gd), or "".
static func boss(who: Node3D) -> String:
	if who.get("file") == "queen":
		return "Replicator Queen"
	if who.get("file") == "alkesh":
		return "Al'kesh"
	var kind := String(who.kind).to_lower()
	if str(who.get("leads")).containsn("firstprime"):
		return "First Prime"
	for k in [["captain", "Jaffa Captain"], ["haakenleader", "Haaken Leader"], ["goauldgraham", "Graham Coulder"], ["supersoldier", "Super Soldier"]]:
		if kind.contains(k[0]):
			return k[1]
	return ""


## Everybody whom a map may bring: read before it begins.
static func who_comes(actors: Dictionary, cast: Dictionary) -> Array:
	var out := {}
	for a in actors.values():
		var p: Dictionary = a["properties"]
		for key in ["Squad", "SpawnRoster", "SpawnSquad"]:
			var name_ := ref(p.get(key))
			if name_ == "":
				continue
			var group: Dictionary = actors.get(name_, {})
			var kind := String(group.get("class", String(p[key]).get_slice("'", 0)))
			if kind.contains("Replicator") or kind.contains("Reetou"):
				out["reetou" if kind.contains("Reetou") else "queen" if kind.contains("Queen") else "replicator"] = true
				continue
			for m in group.get("properties", {}).get("Members", cast["squads"].get(kind, [])):
				var file := member(actors, cast, m)["file"] as String
				out[file] = true
				if model_of(arm_of(file)):
					out[model_of(arm_of(file))] = true
		var cls := String(a["class"]).to_lower()
		for w in [["deathglider", "glider"], ["alkeshbomber", "alkesh"], ["staffcannon", "cannon"], ["m60turretemplacement", "m60"], ["train", "train"], ["mindcontrolcrystal", "crystal"], ["hackingpawn", "hackpanel"], ["decipheringpawn", "fresco"], ["c4mission", "c4"], ["stingerpickup", "stinger"]]:
			if cls == w[0]:
				out[w[1]] = true
		if cls == "action_spawnactor":
			for w in [["deathglider", "glider"], ["alkesh", "alkesh"], ["staffcannon", "cannon"]]:
				if ref(p.get("actorClass")).to_lower().contains(w[0]):
					out[w[1]] = true
	return out.keys()


static func ref(what: Variant) -> String:
	return String(what).get_slice("'", 1) if what else ""


## One member of a squad: its model, its class and what the original says about it.
static func member(actors: Dictionary, cast: Dictionary, which: Variant) -> Dictionary:
	var entry: Dictionary = actors.get(ref(which), {})
	var kind := String(which).get_slice("'", 0)
	var roster: Dictionary = cast["rosters"].get(kind, {})
	var name_ := ref(roster.get("pawnclass"))
	var body: Dictionary = cast["pawns"].get(name_.get_extension() if name_.contains(".") else name_, {})
	var own := ref(entry.get("properties", {}).get("PawnClass")).get_extension()
	if own == "":
		own = ref(entry.get("properties", {}).get("PawnClass"))
	if cast["pawns"].has(own):                                    # this one entry is somebody else
		body = cast["pawns"][own]
		name_ = own
	return {"file": file_of(String(body.get("mesh", "jaffa")).to_lower()), "kind": kind, "body": body, "own": entry.get("properties", {})}


## The health of a squad's member by the name of his roster entry, or what his class says.
static func health_of(kind: String, body: Dictionary) -> float:
	var short := kind.to_lower().trim_prefix("roster_").trim_prefix("jaffa").trim_prefix("_")
	return TOUGH.get(short, clampf(String(body.get("health", "100")).to_float(), 1.0, 10000.0))

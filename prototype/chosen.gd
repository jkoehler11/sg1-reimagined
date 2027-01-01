extends RefCounted
## Which missions are built. A player can leave some out and build them later (tools/build.py --missions); content/build.json says which are there.
## A checkout without that file, or one from before missions could be chosen, has them all. SG1_MISSIONS=3,8 pretends that only these are there, for tests.
const Setup := preload("res://setup.gd")
static var offer := ""                                     # the part that was to come and is not built: the menu asks for it (title.gd)


## 7 for M07B and for the talks of mission 7, 0 for what belongs to none.
static func number(map: String) -> int:
	var name_: String = load("res://title.gd").PARTS.get(map, "")
	return name_.get_slice(":", 0).get_slice(" ", 1).to_int() if name_.begins_with("Mission ") else 0


## The numbers beside the start, or null when all are there.
static func built() -> Variant:
	if OS.has_environment("SG1_MISSIONS"):
		return Array(OS.get_environment("SG1_MISSIONS").split(",", false)).map(func(k): return int(k))
	var file := ProjectSettings.globalize_path("res://").path_join("../content/build.json")
	if not Setup.can() or not FileAccess.file_exists(file):
		return null
	var book: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	return book["missions"].map(func(k): return int(k)) if book is Dictionary and book.has("missions") else null


static func missing(map: String) -> bool:
	var n := number(map)
	if n in [0, 1, 2, 5]:                                      # START in tools/build.py
		return false
	var list: Variant = built()
	return list != null and not n in list


## What the game goes on with: MAP, or the menu when its mission is not built. "Continue" then leads there once it is.
static func hold(map: String, session: Script) -> String:
	if map == "" or not missing(map):
		return map
	offer = map
	session.map = map
	session.keep()
	return ""

## What outlives a map.
static var map := ""
static var died := 0
static var kit := {}                                       # the weapons O'Neill takes along into the next part
static var arm := "p90"
static var began := {}                                     # what he came into this part with, for a new start (lost.gd)
static var began_arm := "p90"
static var aside := {}                                     # they wait here while a talk between two missions is on (talks.gd)
static var FILE := file("progress.cfg")


## Where a file of settings or progress is: in the folder a launcher gave (installer/src-tauri/src/launcher.rs), else where the engine keeps such things.
static func file(name_: String) -> String:
	var folder := OS.get_environment("SG1_SAVES")
	return folder.path_join(name_) if folder else "user://" + name_


static func keep() -> void:
	if OS.has_environment("SG1_TEST"):                          # a test does not move the place where he goes on
		return
	var f := ConfigFile.new()
	f.set_value("progress", "map", map)
	f.save(FILE)


## The engine adds "(DEBUG)" to the title of the window, since the game runs in the engine's own program. It does so again after the first scene is ready, so this comes later.
static func named() -> void:
	DisplayServer.window_set_title.call_deferred(String(ProjectSettings.get_setting("application/config/name")))


const BEFORE := "Alliance Reimagined (prototype)"          # the game's name up to 0.1.0

## The engine keeps settings and progress in a folder with the game's name. What the game kept under its earlier name is copied once; the old folder stays for the old version.
static func bring() -> void:
	if OS.has_environment("SG1_SAVES"):
		return
	var here := OS.get_user_data_dir()
	var old := here.get_base_dir().path_join(BEFORE)
	for name_: String in ["settings.cfg", "progress.cfg", "update.cfg"]:
		var from := old.path_join(name_)
		var to := here.path_join(name_)
		if FileAccess.file_exists(from) and not FileAccess.file_exists(to):
			DirAccess.copy_absolute(from, to)


static var closing := false                                # the game is about to end
static var reading := false                                # threads read a map (main.busy)


## Ends the game. The engine cannot do that well at once: threads that still read a map crash it, and it leaves every sound that plays in memory.
static func close(tree: SceneTree) -> void:
	if closing:
		return
	closing = true
	tree.paused = true
	while reading:
		await tree.process_frame
	var until := Time.get_ticks_msec() + 150                  # a sound that was stopped goes with the next piece that is mixed
	while Time.get_ticks_msec() < until:
		for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
			for s in tree.root.find_children("*", kind, true, false):
				s.stop()                                         # not only if it is playing: a paused one says that it is not
		await tree.process_frame
	tree.quit()


static var later_sounds: Variant = null

## Names of the sounds that only the missions after the second need.
static func sounds_of(content: String) -> Array:
	if later_sounds == null:
		var file := content.path_join("sounds_later.json")
		later_sounds = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else []
	return later_sounds


static func last() -> String:
	var f := ConfigFile.new()
	return f.get_value("progress", "map", "") if f.load(FILE) == OK else ""

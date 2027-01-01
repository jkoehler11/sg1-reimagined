extends RefCounted
## The way to the setup, the window that builds the game (installer/). The game itself builds nothing: what is missing, it sends the player there for.
## The setup starts the game and tells it where it is: SG1_OPENER is the program, SG1_OPENER_TO the word it needs. Started in another way there is none.

const Session := preload("res://session.gd")


## Whether this copy can be built at all: it has the tools and a Python beside it.
static func can() -> bool:
	return not python().is_empty() and FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../tools/build.py"))


static func python() -> String:
	var top := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	for p in [".venv/bin/python", "python/bin/python3", "python/python.exe", ".venv/Scripts/python.exe"]:
		if FileAccess.file_exists(top.path_join(p)):
			return top.path_join(p)
	return ""


static func there() -> bool:
	return FileAccess.file_exists(OS.get_environment("SG1_OPENER"))


## Opens the setup and ends the game.
static func open(tree: SceneTree) -> void:
	var to := OS.get_environment("SG1_OPENER_TO")
	OS.create_process(OS.get_environment("SG1_OPENER"), PackedStringArray([to] if to else []))
	Session.close(tree)

extends RefCounted
## Where the content is: beside this folder, or beside the program in a release (tools/release.py), where the scripts are in a .pck and have no folder of their own.
static var shipped := ProjectSettings.globalize_path("res://") in ["", "res://"]      # nothing can have changed there since it was packed, and unpacking may have mixed up the dates


static func content() -> String:
	if OS.has_environment("SG1_CONTENT"):
		return OS.get_environment("SG1_CONTENT")
	if shipped:
		return OS.get_executable_path().get_base_dir().path_join("content")
	return ProjectSettings.globalize_path("res://").path_join("../content")

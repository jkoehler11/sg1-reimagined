extends Control
## Asks GitHub once at the start whether there is a newer version (tools/updates.py) and offers it: Update, Later or Skip this version. Only in an installed copy.
## What was built stays. Then the setup opens, which builds what the new version changed.

const Options := preload("res://options.gd")
const Setup := preload("res://setup.gd")
const Session := preload("res://session.gd")
static var FILE := Session.file("update.cfg")
static var asked := false                                  # once in a run, not at each return to the menu
var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
var asking := Thread.new()
var note := Label.new()
var buttons := HBoxContainer.new()
var found := {}


static func can() -> bool:
	var top := ProjectSettings.globalize_path("res://").path_join("..")
	if OS.has_environment("SG1_SAVES"):                       # a launcher started the game and brings its updates
		return false
	return not asked and Setup.can() and FileAccess.file_exists(top.path_join("VERSION")) and not FileAccess.file_exists(top.path_join(".git")) and not DirAccess.dir_exists_absolute(top.path_join(".git"))


func _ready() -> void:
	asked = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	call_tool(["check"], heard)


func _exit_tree() -> void:
	if asking.is_started():
		asking.wait_to_finish()


## The tool on a thread of its own, so that a slow network does not hold the menu.
func call_tool(words: Array, then: Callable) -> void:
	if asking.is_started():
		asking.wait_to_finish()
	asking.start(func():
		var out := []
		OS.execute(Setup.python(), PackedStringArray([root.path_join("tools/updates.py")] + words), out)
		var lines: PackedStringArray = String(out[0] if out else "").strip_edges().split("\n")
		var x: Variant = JSON.parse_string(lines[lines.size() - 1])
		then.call_deferred(x if x is Dictionary else {"kind": "failed", "text": "The update could not be started."}))


func heard(x: Dictionary) -> void:
	print("piece update %s %s" % [x["kind"], x.get("version", "")])
	var kept := ConfigFile.new()
	kept.load(FILE)
	if x["kind"] != "new" or kept.get_value("update", "skip", "") == x["version"]:
		queue_free()
		return
	found = x
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(middle)
	var panel := PanelContainer.new()
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.02, 0.045, 0.07, 0.98)
	look.border_color = Color(0.42, 0.82, 1.0, 0.7)
	look.border_width_top = 2
	look.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", look)
	middle.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var head := Label.new()
	head.text = "Version %s is there" % String(x["version"]).trim_prefix("v")
	head.add_theme_font_size_override("font_size", 32)
	box.add_child(head)
	note.text = String(x["text"]).left(900) + "\n\n%d MB to load. Then the setup opens and builds only what this version changed." % ceili(x["bytes"] / 1e6)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 720
	note.add_theme_font_size_override("font_size", 19)
	box.add_child(note)
	buttons.add_theme_constant_override("separation", 20)
	box.add_child(buttons)
	for one in [["Update", take], ["Later", queue_free], ["Skip this version", skip]]:
		var b := Button.new()
		b.text = one[0]
		Options.dress(b)
		b.pressed.connect(one[1])
		buttons.add_child(b)
	show()
	var last: Array[Control] = [buttons.get_child(0)]
	last[0].grab_focus()
	get_viewport().gui_focus_changed.connect(func(c: Control):      # the menu behind wants it too
		if is_ancestor_of(c):
			last[0] = c
		elif buttons.visible:
			last[0].grab_focus.call_deferred())
	if OS.has_environment("SG1_TEST") and OS.has_environment("SG1_UPDATE"):
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SG1_TEST").path_join("update.png"))
		(buttons.get_child(["take", "later", "skip"].find(OS.get_environment("SG1_UPDATE"))) as Button).pressed.emit()


func skip() -> void:
	var kept := ConfigFile.new()
	kept.set_value("update", "skip", found["version"])
	kept.save(FILE)
	queue_free()


func take() -> void:
	buttons.hide()
	note.text = "Loading version %s ..." % String(found["version"]).trim_prefix("v")
	call_tool(["install", found["version"]], func(x: Dictionary):
		print("piece update %s %s" % [x["kind"], x.get("text", "")])
		if x["kind"] == "installed":
			if Setup.there():
				Setup.open(get_tree())
				return
			OS.set_restart_on_exit(true, ["--path", root.path_join("prototype")])
			Session.close(get_tree())
			return
		note.text = String(x.get("text", "The update failed."))
		buttons.show()
		(buttons.get_child(1) as Button).grab_focus())

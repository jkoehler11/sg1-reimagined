extends Node
## Captions (SG1_WORDS=1): short, long, without a name, in each size, and in a scene; and the settings page they are set on.
var main: Node3D


func shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SG1_TEST").path_join("w-%s.jpg" % name_), 0.93)


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	while not main.begun:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	var long_ := "Those are Apophis' guards. If they are here, he cannot be far away, and he will have brought more of them than we can fight in the open. We should go around the pyramid and find another way inside."
	for l in [["short", "O'Neill", "Alright kids, pile in. Teal'c, you can drive.", 2, 3.0, 0.8], ["long1", "Teal'c", long_, 2, 9.0, 1.0], ["long2", "", "", 2, 0.0, 3.6], ["large", "Carter", "Sir, I'm picking up some kind of energy reading. It's coming from below us.", 3, 4.0, 0.8],
			["small", "Daniel", "That's Goa'uld. A very old dialect.", 1, 3.0, 0.8], ["grey", "Grey", "Sir, we've just come under attack.", 2, 3.0, 0.8], ["doctor", "Dr. Fraiser", "Follow my finger, please.", 2, 3.0, 0.8], ["none", "", "The ground is shaking.", 2, 3.0, 0.8]]:
		main.options.values["captions"] = l[3]
		if l[2]:
			main.screen.subtitle(l[1], l[2], l[4])
		await get_tree().create_timer(l[5]).timeout
		await shot(l[0])
	main.options.values["captions"] = 2
	main.menu(true)
	main.options.show_page(2)
	await get_tree().create_timer(0.8).timeout
	await shot("page")
	get_tree().quit()

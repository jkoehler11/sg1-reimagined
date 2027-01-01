extends SceneTree
## Packs the large pictures of content/hd and content/people as the graphics card reads them (BC7: a quarter of the memory, and quicker to draw), into content/packed;
## and the scans of content/free/raw4 and the plants' pictures of content/free/leaf4, 4096 wide, into content/free/fine. What is there and newer than its source is kept.
##   pack-pictures.sh
var content := ProjectSettings.globalize_path("res://").path_join("../content")
const Free := preload("res://bake_free.gd")
var done := 0
var lock := Mutex.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(content + "/packed")
	DirAccess.make_dir_recursive_absolute(content + "/free/fine")
	var jobs := []
	for d in ["people", "hd"]:                                 # what people.py made of a picture goes before the picture
		for f in DirAccess.get_files_at(content + "/" + d):
			if f.get_extension() == "png" and not (d == "hd" and FileAccess.file_exists(content + "/people/" + f)):
				var to := "%s/packed/%s.res" % [content, f.get_basename()]
				if fresh(to, "%s/%s/%s" % [content, d, f]):
					continue
				jobs.append(plain.bind("%s/%s/%s" % [content, d, f], to))
	var large := []
	for n in DirAccess.get_directories_at(content + "/free/raw4"):
		var from := "%s/free/raw4/%s/" % [content, n]
		if not fresh("%s/free/fine/%s_n.res" % [content, n], from + "nor.jpg"):
			large.append(scan.bind(from, "%s/free/fine/%s" % [content, n]))
	for n in DirAccess.get_directories_at(content + "/free/leaf4"):
		var from := "%s/free/leaf4/%s/" % [content, n]
		if not fresh("%s/free/fine/%s_n.res" % [content, n], from + "nor.jpg"):
			large.append(leaf.bind(from, "%s/free/fine/%s" % [content, n]))
	print("to pack: %d pictures, %d scans" % [jobs.size(), large.size()])
	for set_ in [[jobs, 6], [large, 2]]:
		if set_[0]:
			var list: Array = set_[0]
			WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i): list[i].call(), list.size(), set_[1]))
	print("packed")
	quit()


func fresh(to: String, from: String) -> bool:
	return FileAccess.file_exists(to) and FileAccess.get_modified_time(to) >= FileAccess.get_modified_time(from)


func write(i: Image, to: String, colour: bool, even := false, apart := false) -> void:
	i.generate_mipmaps(even)
	if apart:                                                  # red and green each by itself (BC5): clouds and water of a world (tools/planet.py)
		i.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RG)
	else:
		i.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB if colour else Image.COMPRESS_SOURCE_GENERIC)
	ResourceSaver.save(i, to + ".part.res", ResourceSaver.FLAG_COMPRESS)
	DirAccess.rename_absolute(to + ".part.res", to)            # never half a file
	lock.lock()
	done += 1
	if done % 25 == 0:
		print(done)
	lock.unlock()


func plain(from: String, to: String) -> void:
	var i := Image.load_from_file(from)
	if i.get_width() % 4 or i.get_height() % 4:
		return
	i.convert(Image.FORMAT_RGBA8)
	var kind := from.get_basename().right(2)
	write(i, to, not kind in ["_n", "_d", "_k"], false, kind == "_k")


func mix(into: PackedByteArray, channel: int, from: Image, which: int) -> void:
	var b := from.get_data()
	for k in range(0, into.size(), 4):
		into[k + channel] = b[k + which]


func read(path: String) -> Image:
	var i := Image.load_from_file(path)
	i.convert(Image.FORMAT_RGBA8)
	return i


func scan(from: String, to: String) -> void:
	for part in [["diff", [[3, "disp", 0]], "_a"], ["nor", [[2, "arm", 1], [3, "arm", 0]], "_n"]]:
		var name_: String = part[0]                          # types, since two of these run side by side (CLAUDE.md: Threads)
		var end: String = part[2]
		var i := read(from + name_ + ".jpg")
		if name_ == "diff" and from.get_base_dir().get_file() in Free.GREYED:
			i = Free.greyed(i)
		var d := i.get_data()
		for m in part[1]:
			var second: String = m[1]
			var other := read(from + second + ".jpg")
			if other.get_size() != i.get_size():
				other.resize(i.get_width(), i.get_height())
			mix(d, m[0], other, m[2])
		write(Image.create_from_data(i.get_width(), i.get_height(), false, Image.FORMAT_RGBA8, d), to + end + ".res", end == "_a")


## A plant's: colour with what is see-through, relief with roughness in its blue, as in bake_free.gd.
func leaf(from: String, to: String) -> void:
	var c := read(from + "diff.jpg")
	if FileAccess.file_exists(from + "alpha.png"):
		c = joined(c, 3, read(from + "alpha.png"), 0)
		c.fix_alpha_edges()
	write(c, to + "_a.res", true)
	write(joined(read(from + "nor.jpg"), 2, read(from + "arm.jpg"), 1), to + "_n.res", false, true)


func joined(i: Image, channel: int, other: Image, which: int) -> Image:
	if other.get_size() != i.get_size():
		other.resize(i.get_width(), i.get_height())
	var d := i.get_data()
	mix(d, channel, other, which)
	return Image.create_from_data(i.get_width(), i.get_height(), false, Image.FORMAT_RGBA8, d)

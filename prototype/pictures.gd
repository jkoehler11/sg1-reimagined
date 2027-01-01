extends RefCounted
## Reads the large pictures: packed for the graphics card if tools have done that (bake_pictures.gd), else as they are. No larger than the settings want.
const SIDE := [1024, 2048, 4096]
const KEEP := 600                                          # MB of the graphics card left free: for what comes later in the map, and for other programs
const Where := preload("res://where.gd")
static var fine := 1                                       # which of them


static func read(path: String, most: int = SIDE[fine]) -> Image:
	var packed := path.get_base_dir().path_join("../packed/" + path.get_file().get_basename() + ".res")
	if FileAccess.file_exists(packed) and (Where.shipped or FileAccess.get_modified_time(packed) >= FileAccess.get_modified_time(path)):
		var ready: Image = ResourceLoader.load(packed, "", ResourceLoader.CACHE_MODE_IGNORE)
		if ready:
			return fit(ready, most)
	var i := Image.load_from_file(path)
	if i:
		i.generate_mipmaps()
	return fit(i, most)


## Leaves out the largest of the sizes a picture has in it, until it is small enough.
static func fit(i: Image, most: int = SIDE[fine]) -> Image:
	if not (i and i.has_mipmaps()):                          # not "i == null": several threads are here at once (CLAUDE.md: Threads)
		return i
	var n := 0
	while maxi(i.get_width() >> n, i.get_height() >> n) > most and n < i.get_mipmap_count():
		n += 1
	if n == 0:
		return i
	return Image.create_from_data(i.get_width() >> n, i.get_height() >> n, true, i.get_format(), i.get_data().slice(i.get_mipmap_offset(n)))


## How many MB more may go to the graphics card. A Radeon says in a file what is left of its memory, with what other programs hold; elsewhere 4 GB are taken to be ours.
static func room() -> int:
	var left := -1
	for card in DirAccess.get_directories_at("/sys/class/drm") if DirAccess.dir_exists_absolute("/sys/class/drm") else PackedStringArray():      # Windows has none
		var d := "/sys/class/drm/%s/device/mem_info_vram_" % card
		if FileAccess.file_exists(d + "total"):
			var total := number(d + "total")
			var used := number(d + "used")
			if total > 0 and used >= 0 and used <= total:
				left = maxi(left, (total - used) >> 20)
	if left >= 0:
		return left - KEEP
	return 4000 - int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576)


## Only the first line: such a file says it is 4096 long, and what comes after the number is whatever was in memory.
static func number(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	var line := f.get_line() if f else ""
	return line.to_int() if line.is_valid_int() else -1

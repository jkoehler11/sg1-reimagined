extends Node
## For perf_test.gd: one at the start and one at the end of every step and frame, so that the time between them is what the scripts took.
var last: Node                                             # only the first one has it
var sum := [0, 0]
var since := [0, 0]
var steps := 0
var peaks := []


func _physics_process(_d: float) -> void:
	note(0)


func _process(_d: float) -> void:
	note(1)


func note(k: int) -> void:
	if last:
		last.since[k] = Time.get_ticks_usec()
	else:
		var t: int = Time.get_ticks_usec() - since[k]
		sum[k] += t
		steps += 1 - k
		if t > 9000:
			peaks.append("%s %.0f" % ["step" if k == 0 else "frame", t / 1000.0])

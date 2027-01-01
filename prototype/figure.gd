extends Node3D
## Somebody in a scene who has nothing to do but be there: Anubis in his cloak, and Kull warriors on guard. No capsule, no steps, no lips.

const Face := preload("res://face.gd")

var main: Node3D
var file := ""
var clip := ""                                             # what he does all the time; without one he stands as he was made
var face = null                                            # the others have one that knows their lips
var look_point = null
var model: Node3D
var skeleton: Skeleton3D
var spine := -1
var rest := Quaternion()
var clock := 0.0
var loud := 0.0
var lines := PackedFloat32Array()
var stirred: Array = []
var says := 0.0                                            # how long he still speaks


func _ready() -> void:
	model = main.copy_of(file)
	add_child(model)
	model.rotation.y = PI
	for m in main.meshes(model):
		m.layers = 2
		if file == "anubis":
			stirred.append(m)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	spine = skeleton.find_bone("Bip01 Head")
	var moves := model.find_children("*", "AnimationPlayer", true, false)
	if clip and moves:
		moves[0].get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		moves[0].play(clip, -1, 0.55)
		moves[0].advance(randf() * 2.0)
	var low := INF                                             # on his soles, whatever the model's middle is
	for b in ["L Toe0", "R Toe0", "L Foot", "R Foot"]:
		var n := skeleton.find_bone("Bip01 " + b)
		if n >= 0:
			low = minf(low, (model.transform * under(skeleton) * skeleton.get_bone_global_pose(n)).origin.y)
	model.position.y = 0.02 - low if low < INF else 0.0


func under(node: Node3D) -> Transform3D:
	var t := Transform3D()
	while node != model:
		t = node.transform * t
		node = node.get_parent()
	return t


func head() -> Vector3:
	return (skeleton.global_transform * skeleton.get_bone_global_pose(spine)).origin + Vector3.UP * 0.075


func speak(_line: String, sound: AudioStreamWAV) -> void:
	says = sound.get_length() if sound else 0.0
	lines = Face.loudness(sound) if sound else PackedFloat32Array()
	clock = 0.0


## What he says stirs the energy in his hood.
func _process(delta: float) -> void:
	clock += delta
	var i := int(clock * 25.0)
	loud = lerpf(loud, lines[i] if i < lines.size() else 0.0, minf(delta * 9.0, 1.0))
	for m in stirred:
		m.set_instance_shader_parameter("voice", loud)

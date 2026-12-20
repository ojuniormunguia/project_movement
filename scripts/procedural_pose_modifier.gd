class_name ProceduralPoseModifier
extends SkeletonModifier3D
## Runs inside Godot 4.4's SkeletonModifier3D pipeline right after AnimationTree evaluation.

var callback: Callable


func _process_modification() -> void:
	var skel := get_skeleton()
	if skel != null and callback.is_valid():
		callback.call(skel)

extends RefCounted
## Call once after Visual has instantiated the model. Coordinates are in bind space.
## A socket is a plain Node3D under a private bone follower, with bone-local axes.
static func install(rig: Skeleton3D) -> Dictionary:
	var points := {}
	if rig.find_bone("Forearm.R") >= 0:
		_add(points, rig, &"MaoDireita", &"Forearm.R", Vector3(-0.404, 0.796, 0.12))
		_add(points, rig, &"MaoEsquerda", &"Forearm.L", Vector3(0.404, 0.796, 0.12))
		_add(points, rig, &"Costas", &"Chest", Vector3(0, 0.91, -0.179))
	elif rig.find_bone("TailTip") >= 0:
		_add(points, rig, &"Pescoco", &"Body", Vector3(0, 0.437, 0.175))
		# The P5.1 follower "Focinho" stays private to CharacterPlay.
		_add(points, rig, &"Focinho", &"Head", Vector3(0, 0.035, 0.337), true)
	return points

static func _add(points: Dictionary, rig: Skeleton3D, key: StringName, bone: StringName, offset: Vector3, local := false) -> void:
	var index := rig.find_bone(bone)
	assert(index >= 0)
	var path := "Socket_" + String(key)
	var follower := rig.get_node_or_null(path) as BoneAttachment3D
	if follower == null:
		follower = BoneAttachment3D.new()
		follower.name = path
		follower.bone_name = bone
		rig.add_child(follower)
		var socket := Node3D.new()
		socket.name = key
		socket.position = offset if local else rig.get_bone_global_rest(index).affine_inverse() * offset
		follower.add_child(socket)
	points[key] = follower.get_node(NodePath(key))

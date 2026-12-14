extends Node3D

@export var model: PackedScene
@export var clips := {&"idle": &"idle", &"walk": &"walk", &"rest": &"rest"}
var player: AnimationPlayer

func _ready() -> void:
	var instance := model.instantiate()
	add_child(instance)
	player = instance.find_children("*", "AnimationPlayer", true, false)[0]
	for clip: StringName in clips.values():
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

func play(state: StringName, rate := 1.0) -> void:
	player.play(clips[state], 0.20, rate)

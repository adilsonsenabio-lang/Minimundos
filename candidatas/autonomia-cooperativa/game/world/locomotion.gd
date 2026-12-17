extends RefCounted

# Presentation only. Measure horizontal travel after both slide and toy contact.
var phase := &"idle"
var speed := 0.0
var stop_left := 0.0

func present(actor: CharacterBody3D, measured: float, delta: float) -> void:
	var previous := speed
	speed = measured
	var walking: float = actor.walk_speed()
	var visual: Node3D = actor.visual
	var player: AnimationPlayer = visual.player
	var moving: bool = speed > 0.025 and actor.state in [&"walk", &"nudge"]
	if actor.state == &"rest":
		phase = &"rest"
		stop_left = 0.0
	elif moving:
		stop_left = 0.16
		if actor.turning:
			phase = &"turn"
		elif previous - speed > 0.012:
			phase = &"brake"
		elif speed > walking * 1.18:
			phase = &"run"
		elif speed < walking * 0.82:
			phase = &"start"
		else:
			phase = &"walk"
	elif actor.turning:
		phase = &"turn"
	elif stop_left > 0.0:
		phase = &"stop"
		stop_left -= delta
	else:
		phase = &"idle"
	var clip := &"walk" if moving else (&"rest" if phase == &"rest" else &"idle")
	if player.current_animation != visual.clips[clip]:
		player.play(visual.clips[clip], 0.12)
	# custom_speed is kept at 1.0 for these clips. Avoid restarting the cycle.
	player.speed_scale = speed * actor.cadence / walking if moving else 1.0
	var lean := smoothstep(1.02, 1.75, speed / walking) if moving else 0.0
	actor.pose.running = move_toward(actor.pose.running, lean, 6.0 * delta) if moving else 0.0

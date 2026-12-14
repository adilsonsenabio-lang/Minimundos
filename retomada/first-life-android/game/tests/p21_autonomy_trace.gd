extends "res://tests/first_life_integration.gd"

var trace: Array = []
var frame := 0


func autonomy() -> void:
	physics_frame.connect(sample)
	await super()
	physics_frame.disconnect(sample)
	var serialized := JSON.stringify({"frames": trace, "terminals": events}, "", true, true)
	print("TRACE SHA-256 ", serialized.sha256_text(), " frames=", trace.size(), " terminals=", events.size())


func sample() -> void:
	frame += 1
	if frame % 6 != 0:
		return
	var actors_now := []
	for actor: Actor in [acacia, favo]:
		actors_now.append([str(actor.actor_id), str(actor.state), actor.activity, actor.activity_origin,
				coordinates(actor.position), coordinates(actor.target), actor.brain.fatigue,
				actor.brain.curiosity, actor.company, actor.partnered])
	trace.append([frame, life.active_seconds, life.phase, coordinates(life.ball.position), actors_now])


func coordinates(point: Vector3) -> Array[float]:
	return [point.x, point.y, point.z]

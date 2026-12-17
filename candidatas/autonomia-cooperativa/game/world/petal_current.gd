extends Node
## The visual clock belongs to the existing tree. This node offers an optional
## camera walk and supplies a candidate at the normal idle decision boundary.
const Actor := preload("res://world/island_actor.gd")
const Petals := preload("res://atmosphere/petalas.gd")
const Trail := Petals.Trail
const HIT_RADIUS := 19.0
@onready var life = get_parent()
@onready var petals: Petals = life.get_node("../FirstLife/BlossomTree/PetalasP0")
@onready var camera = life.get_node("../Camera3D")
var button: Button
var visited := {}
var watching := {}
var remark_until := 0.0
var path := PackedVector3Array()
var walked := false
var route_warning := 0.0
var marks: Array[Label] = []

func _ready() -> void:
	button = life.acacia_invites.make_button("Soltar pétalas ao vento", Color("#863e60"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.hide()
	life.invite_picker.get_node("Row").add_child(button)
	life.interaction_finished.connect(on_result)
	life.get_node("../Interface/ResetCamera").pressed.connect(stop_walk)
	for i in Trail.BANK.size():
		var mark: Label = life.hints.marks.puddle.duplicate()
		mark.name = "PetalBank%d" % i
		mark.text = life.hints.symbol
		life.get_node("Status").add_child(mark)
		marks.append(mark)

func bank_point(index: int) -> Vector3:
	return petals.to_global(petals.landing + Trail.BANK[index])

func available() -> bool:
	return petals.marks_open() and not life.foreground_owned() and not life.p1_mirante_visible() \
			and not life.discoveries.guide and not life.emotion_diagnostic.visible \
			and life.get_node("../MiranteVivo").gesture_left <= 0.0

func clear_ray(hit: Object) -> bool:
	# Keep the regular targets, especially toys and visitors, reachable.
	return hit == life.puddle_pick or (not life.target_for.has(hit) \
			and not (hit is StaticBody3D and hit.collision_layer == life.hints.OCCLUDER))

func aim_mark(point: Vector2) -> int:
	var best := -1
	var distance := HIT_RADIUS
	for i in marks.size():
		if marks[i].visible:
			var d := point.distance_to(marks[i].get_global_rect().get_center())
			if d < distance:
				distance = d
				best = i
	return best

func pick(point: Vector2, hit: Object) -> bool:
	if not available() or life.hints.blocked(point) or not clear_ray(hit):
		return false
	var index := aim_mark(point)
	if index < 0:
		# The first glyph has disappeared. A double click there is still
		# part of this turn, never a new island request.
		var first := petals.trail.first
		return first >= 0 and point.distance_to(camera.unproject_position(bank_point(first))) < HIT_RADIUS
	petals.trail.touch(index, petals.elapsed)
	return true

func show_marks() -> void:
	var show := available()
	for i in marks.size():
		var mark := marks[i]
		mark.hide()
		if not show or i == petals.trail.first:
			continue
		var world := bank_point(i)
		var point: Vector2 = camera.unproject_position(world)
		if not camera.is_position_in_frustum(world) or not get_viewport().get_visible_rect().grow(-14).has_point(point) \
				or life.hints.blocked(point) or not clear_ray(life.collider_at(point)):
			continue
		mark.show()
		mark.position = (point - mark.size * 0.5).round()
	if not show:
		return
	var pointer: Vector2 = life.hints.pointer
	var hover := aim_mark(pointer)
	if hover >= 0 and (life.hints.blocked(pointer) or not clear_ray(life.collider_at(pointer))):
		hover = -1
	if hover >= 0:
		life.hints.caption = "Trilha das pétalas" if petals.trail.first < 0 else "Fechar a trilha    ·    Esc para sair"
		life.hints.marks.puddle.hide()
	for i in marks.size():
		var mark := marks[i]
		var size := 32 if i == hover else 25
		if mark.visible and mark.get_theme_font_size("font_size") != size:
			mark.add_theme_font_size_override("font_size", size)
			mark.add_theme_color_override("font_color", Color("#ffe17a") if i == hover else Color("#ffd2dd"))
			mark.reset_size()
			mark.position = (camera.unproject_position(bank_point(i)) - mark.size * 0.5).round()

func open_menu(id: String) -> void:
	button.visible = id == "flowers"
	if button.visible:
		refresh()
		life.picker_input.bind_button(button, launch)

func refresh() -> void:
	button.disabled = petals.active()
	button.text = "Soltar pétalas ao vento" if not button.disabled else (
			"Pétalas na poça" if petals.landed() else "Pétalas ao vento")

func launch() -> void:
	if life.pending_object != "flowers" or not life.invite_picker.visible or petals.active():
		return
	if petals.launch(life.flowers.global_position, life.puddle.global_position, life.get_node("../FirstLife/VentoNaturalP1")):
		visited.clear()
		watching.clear()
		walked = false
		life.close_invite()

func hint() -> String:
	if not petals.active() or life.message_time > 0.0:
		return ""
	if petals.trail.state == Trail.State.STARTED:
		return "Trilha das pétalas    ·    Esc para sair"
	if petals.trail.state == Trail.State.CLOSING:
		return ""
	if remark_until > life.active_seconds and petals.landed() and life.hints.seen("princess"):
		return "Acácia · “Olha as pétalas boiando na poça!”"
	if not path.is_empty():
		return "A caminho da poça    ·    C para parar"
	if life.active_seconds < route_warning:
		return "Sem caminho daqui    ·    R para recentrar"
	if not walked and petals.elapsed < petals.FLIGHT + petals.STAY:
		return ("Pétalas na poça" if petals.landed() else "Pétalas ao vento") + "    ·    C para caminhar até a margem"
	return ""

func suggest(actor: Actor, choices: Dictionary) -> void:
	if petals.elapsed < 0.4 or visited.has(actor.actor_id) or not life.wishes.ready_for_choice(actor) \
			or life.active_seconds < life.refusal_until or actor.brain.curiosity < 0.55 \
			or actor.blocked or not actor.is_on_floor() or life.recall.box or life.acacia_invites.open_now():
		return
	var point := focus_point()
	if actor.position.distance_to(point) > Actor.Brain.Snapshot.SIGHT:
		return
	# Approach opposite stretches of the dry bank, never the water itself.
	var side := Vector3(0.88, 0, -0.48) if actor.actor_id == &"pet" else Vector3(0.32, 0, -0.95)
	var goal := Actor.flat(life.puddle.position) + side.normalized() * (Actor.PUDDLE_RADIUS + actor.body.radius + 0.18)
	if not actor.dry(goal, actor.body.radius):
		return
	var travel: float = life.route_duration(actor, actor.route_to(goal))
	if travel + 0.8 >= life.TRAVEL_TIMEOUT or life.needs_break(actor, travel, 1.6) \
			or actor.brain.fatigue + (travel + 0.8) * actor.brain.WALK_FATIGUE >= 0.67 \
			or petals.elapsed + travel + 3.0 >= petals.FLIGHT + petals.STAY:
		return
	choices["petals"] = goal

func focus_point() -> Vector3:
	return petals.to_global(petals.stream_point(Petals.GROUP / 2)) if not petals.landed() else petals.to_global(petals.landing)

func on_result(event: Dictionary) -> void:
	watching.erase(event.actor)
	if event.id != "petals" or event.origin != "autonomous" or event.outcome != "completed":
		return
	var actor: Actor = life.targets[event.actor]
	if actor.available() and petals.active() and not actor.partnered and not life.discoveries.busy() \
			and not life.acacia_invites.open_now() and actor.dry(actor.position, actor.body.radius) \
			and actor.position.distance_to(life.puddle.position) < 2.6:
		# Interruptible idle, like the lookout. No invitation, ticket or fact.
		actor.remaining = 2.3
		watching[event.actor] = true

func observe(actor: Actor, delta: float) -> void:
	actor.pose.petal_gesture = 0.0
	var walking := actor.state == &"walk" and actor.activity == "petals"
	var looking := actor.state == &"idle" and watching.has(actor.actor_id)
	if (not walking and not looking) or not petals.active() or not actor.available() or actor.partnered \
			or actor.blocked or actor.activity_origin != "autonomous" or life.discoveries.busy() \
			or life.discoveries.guide or life.acacia_invites.open_now() or life.recall.box:
		actor.pose.petal_pitch = 0.0
		actor.pose.petal_yaw = 0.0
		watching.erase(actor.actor_id)
		if actor.actor_id == &"princess":
			remark_until = 0.0
		return
	var point := focus_point()
	var dog := actor.actor_id == &"pet"
	# Use only the interruptible pause after a native visit. No new order,
	# invitation or extension of the actor's idle time.
	var indicate: bool = looking and available() and life.wishes.ready_for_choice(actor) \
			and actor.brain.curiosity >= 0.55 and life.active_seconds >= life.refusal_until \
			and (dog or petals.trail.first >= 0)
	if indicate:
		var nearest := INF
		for i in Trail.BANK.size():
			var distance := actor.position.distance_to(bank_point(i))
			if i != petals.trail.first and distance < nearest:
				nearest = distance
				point = bank_point(i)
	var offset := point - actor.position
	var heading := atan2(offset.x, offset.z)
	if looking:
		actor.visual.rotation.y = rotate_toward(actor.visual.rotation.y, heading, 4.0 * delta)
	var turn := angle_difference(actor.visual.rotation.y, heading)
	if indicate and absf(turn) < 0.38:
		var weight := smoothstep(0.0, 0.32, actor.remaining) * smoothstep(0.0, 0.4, 2.3 - actor.remaining)
		actor.pose.petal_gesture = weight * (0.5 + 0.5 * sin(actor.remaining * 6.0) if dog else 1.0)
	actor.pose.petal_yaw = move_toward(actor.pose.petal_yaw, clampf(turn, -0.56, 0.56), delta * 3.0)
	var dip := atan2(actor.body.height * 0.85 - offset.y, maxf(0.1, Actor.flat(offset).length()))
	if looking and actor.actor_id == &"pet" and petals.landed():
		dip += 0.25 + 0.13 * sin(actor.remaining * 7.0)
	actor.pose.petal_pitch = move_toward(actor.pose.petal_pitch, clampf(dip, -0.42, 0.62), delta * 2.0)
	if looking and not dog and petals.landed() and not indicate and absf(turn) < 0.32:
		remark_until = life.active_seconds + actor.remaining

func stop_walk() -> void:
	path.clear()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C \
			and petals.active() and not life.invite_picker.visible and not life.p1_mirante_visible() \
			and not life.character_play.active() and not life.discoveries.guide:
		if not path.is_empty():
			stop_walk()
		else:
			var bank := Actor.flat(life.puddle.position) + Vector3(1.375, 0.0, -1.975)
			path = life.actors[0].terrain.ground_paths().route(camera.focus, bank)
			if path.is_empty():
				route_warning = life.active_seconds + 2.5
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_reset") or event.is_action_pressed("cancel") \
			or event is InputEventScreenTouch or (event is InputEventMouseButton and event.pressed):
		stop_walk()

func _physics_process(delta: float) -> void:
	if petals.trail.pending() and (life.invite_picker.visible or life.character_play.active() \
			or life.p1_mirante_visible() or life.discoveries.guide):
		petals.trail.cancel()
	show_marks()
	if button.is_visible_in_tree():
		refresh()
	for actor: Actor in life.actors:
		observe(actor, delta)
	if path.is_empty():
		return
	if not petals.active() or life.p1_mirante_visible() or life.invite_picker.visible:
		stop_walk()
		return
	camera.focus = camera.focus.move_toward(path[0], 2.0 * delta)
	camera.set_zoom_size(move_toward(camera.size, camera.island_radius * 0.59, 1.6 * delta))
	camera._update_pose()
	if camera.focus.is_equal_approx(path[0]):
		path.remove_at(0)
		walked = path.is_empty()

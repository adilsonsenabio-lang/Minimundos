extends Node
## Read-only view of the island's native offer, invitation and arrival states.
const ACTIONS := {
	"ball": "Jogar bola", "ring": "Brincar de argola", "flowers": "Visitar as flores",
	"rest": "Descansar no tapete", "puddle": "Observar a poça", "explore": "Ir ao Mirante"
}
const LANDMARKS := {"ball": "Bola", "ring": "Argola", "explore": "Mirante", "flowers": "Pétalas"}
const INK := Color("#1b322d")
const PAPER := Color("#fff9dd")
const OCCLUDER := 1 << 28
@onready var life = get_parent()
@onready var ui = life.acacia_invites
@onready var choices = life.get_node("Status/InvitePicker/Row/Choices")
@onready var reset = life.get_node("../Interface/ResetCamera")
var marks := {}
var tag := StyleBoxFlat.new()
var plain := StyleBoxEmpty.new()
var captions := {}
var available := {}
var hover := ""
var caption := ""
var pointer := Vector2(-1, -1)
var next_refresh := 0.0
var symbol := "✦"
var wish := {}
var next_wish := {}
var thought: Control

const LINES := {
	"flowers": "Quero ver as flores de perto.",
	"puddle": "Quero olhar a água da margem.",
	"ball": "Vou dar um toque na bola.",
	"ring": "Vou ver a argola de perto.",
	"explore": "Quero explorar um pouco.",
	"exploracao_viva": "Quero ver a encosta.",
}
const INVESTIGATIONS := {
	"flowers": "as flores", "puddle": "a margem da poça", "ball": "a bola",
	"ring": "a argola", "explore": "a trilha", "exploracao_viva": "a encosta",
}

func show_wish(actor: Node, id: String) -> void:
	var key := String(actor.actor_id)
	if life.get_node("../MiranteVivo").watching or not LINES.has(id) or not wish.is_empty() or actor.state != &"walk" or actor.blocked \
			or actor.brain.curiosity < 0.55 or not actor.available() or life.message_time > 0 \
			or life.active_seconds < next_wish.get(key, 0.0) or not seen(key) or life.recall.box \
			or life.invite_picker.visible or ui.open_now() or life.discoveries.guide \
			or life.character_play.active() or not life.player_requests.is_empty() or life.p1_mirante_visible():
		return
	var line := "Acácia · “%s”" % LINES[id] if key == "princess" else "Curioso, Favo vai investigar %s." % INVESTIGATIONS[id]
	if key == "pet" and id == "ball":
		line = "Favo vai brincar com a bola."
	if id == "explore" and not actor.view_stop.is_empty():
		var place: String = {"cascata": "a cascata", "copa": "a copa da árvore", "margem": "a margem", "canteiro": "o canteiro"}[actor.view_stop.key]
		line = "Acácia · “Quero ver %s.”" % place if key == "princess" else "Favo olha para %s." % place
	wish = {"actor": key, "id": id, "line": line, "until": life.active_seconds + 3.2}
	next_wish[key] = life.active_seconds + 14.0
	if key == "pet" and id in ["ball", "puddle"] and seen(id):
		var rect: Rect2 = life.recall.placement(key)
		if rect.has_area():
			thought = life.recall.make_bubble(rect, true, "", centre(id), 2.4 if id == "ball" else 6.5)

func update_wish() -> void:
	if wish.is_empty():
		return
	var actor = life.targets[wish.actor]
	var visiting: bool = life.observer == actor and life.shared_activity() == wish.id
	if life.get_node("../MiranteVivo").watching or life.active_seconds >= wish.until or not actor.available() or actor.blocked \
			or (not visiting and (actor.activity != wish.id or actor.activity_origin != "autonomous")) \
			or life.message_time > 0 or life.p1_mirante_visible() or ui.open_now() or life.invite_picker.visible \
			or life.discoveries.guide or life.character_play.active() or not life.player_requests.is_empty() \
			or life.recall.box or life.emotion_diagnostic.visible or not seen(wish.actor):
		wish.clear()
	if thought:
		var rect: Rect2 = life.recall.placement("pet")
		if wish.is_empty() or not rect.has_area() or not seen(wish.id):
			thought.hide()
			thought.queue_free()
			thought = null
		else:
			thought.position = rect.position
			thought.modulate.a = clampf((wish.until - life.active_seconds) / 0.35, 0, 1)

func refusal_line(refusal: Dictionary) -> String:
	var cause: String = refusal.cause
	if refusal.actor == &"pet":
		# Third-person HUD caption accompanies the existing silent badge.
		return {"partner_interest": "Acácia prefere não passear", "company_interest": "Sem vontade de passear",
			"position_adjustment": "Precisa se reposicionar",
			"object_interest": "Sem interesse agora", "trip_needs_rest": "Precisa descansar antes de ir",
			"trip_too_long": "Percurso demorado demais"}.get(cause, reason(cause))
	var line: String = {
		"resting": "Estou descansando.", "needs_rest": "Preciso descansar.",
		"trip_needs_rest": "Preciso descansar antes de ir.", "partner_rest": "Favo precisa descansar.",
		"busy": "Estou ocupada.", "already_doing": "Já estou fazendo isso.",
		"shared_busy": "Já tem gente brincando.", "partner_busy": "Favo está ocupado.",
		"activity_cooldown": "Vamos esperar um pouco.", "visitor_cooldown": "Ainda estou dando um tempo.",
		"no_safe_path": "Não achei um caminho seguro.", "out_of_reach": "Não alcanço daqui.",
		"trip_too_long": "Esse caminho leva tempo demais.", "position_adjustment": "Preciso mudar de lugar.",
		"rest_not_needed": "Ainda tenho energia.", "exploration_interest": "Prefiro ficar por aqui.",
		"company_interest": "Não estou a fim de passear.", "partner_interest": "Favo prefere não passear.",
		"object_interest": "Não estou a fim disso agora.",
	}.get(cause, reason(cause))
	return "“%s”" % line

func _ready() -> void:
	# Only the picking ray sees these existing art meshes. Walking masks exclude them.
	for path in ["../FirstLife/LakeAndFalls", "../FirstLife/BlossomTree"]:
		for model: MeshInstance3D in life.get_node(path).find_children("*", "MeshInstance3D", true, false):
			var obstruction := StaticBody3D.new()
			obstruction.collision_layer = OCCLUDER
			obstruction.collision_mask = 0
			obstruction.input_ray_pickable = false
			var shape := CollisionShape3D.new()
			shape.shape = model.mesh.create_trimesh_shape()
			obstruction.add_child(shape)
			model.add_child(obstruction)
			if path.ends_with("LakeAndFalls"):
				life.target_for[obstruction] = "explore"
	tag.bg_color = Color("#203f3bef")
	tag.set_corner_radius_all(10)
	tag.content_margin_left = 8
	tag.content_margin_right = 8
	tag.content_margin_top = 2
	tag.content_margin_bottom = 2
	for key: String in life.targets:
		var mark := Label.new()
		mark.name = "Hint_" + key
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.add_theme_color_override("font_outline_color", INK)
		mark.add_theme_constant_override("outline_size", 5)
		mark.hide()
		life.get_node("Status").add_child(mark)
		marks[key] = mark
	if not marks.ball.get_theme_font("font").has_char(symbol.unicode_at(0)):
		symbol = "+"
	life.request_label.add_theme_color_override("font_color", PAPER)
	life.request_label.add_theme_color_override("font_outline_color", INK)
	life.request_label.add_theme_constant_override("outline_size", 5)
	for button: Button in [choices.get_node("Acacia"), choices.get_node("Favo"), choices.get_node("Automatic")]:
		button.add_theme_color_override("font_disabled_color", Color("#534d4a"))
		button.add_theme_stylebox_override("disabled", choices.get_node("Cancel").get_theme_stylebox("normal"))

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position
	elif event is InputEventScreenTouch or event.is_action_pressed("cancel"):
		pointer = Vector2(-1, -1)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		pointer = Vector2(-1, -1)

func blocked(point: Vector2) -> bool:
	return not life.get_node("Tap").outside_controls(point) or ui.contains_point(point)

func key_at(point: Vector2) -> String:
	return life.target_for.get(life.collider_at(point), "")

func centre(key: String) -> Vector3:
	var target: Node3D = life.targets[key]
	if key in life.ACTOR_NAMES:
		return target.get_node("CollisionShape3D").global_position
	if key == "flowers":
		return target.get_node("Footprint").global_position
	return target.global_position

func seen(key: String) -> bool:
	var camera := get_viewport().get_camera_3d()
	var point := centre(key)
	return camera != null and camera.is_position_in_frustum(point) and key_at(camera.unproject_position(point)) == key

func reason(cause: String) -> String:
	match cause:
		"no_safe_path": return "Sem caminho seguro"
		"trip_too_long": return "Percurso demorado demais"
		"out_of_reach": return "Fora de alcance"
		"position_adjustment": return "Precisa se reposicionar"
		"trip_needs_rest": return "Precisa descansar antes de ir"
	return life.REFUSAL_TEXT.get(cause, "Indisponível agora")

func describe(key: String) -> void:
	if key in life.ACTOR_NAMES:
		var cause: String = life.offer("company", life.targets[key], true, true).cause
		available[key] = cause == "eligible"
		var who: String = life.ACTOR_NAMES[key]
		captions[key] = ("Pedir companhia a %s" % who if available[key] else "%s · Companhia · %s" % [who, reason(cause)])
		return
	var names := PackedStringArray()
	var details := PackedStringArray()
	for actor in life.actors:
		var cause: String = life.offer(key, actor, true, true).cause
		var who: String = life.ACTOR_NAMES[String(actor.actor_id)]
		if cause == "eligible":
			names.append(who)
		else:
			details.append(who + " · " + reason(cause))
	available[key] = key == "explore" or not names.is_empty()
	captions[key] = ACTIONS[key] + " com " + " ou ".join(names) if available[key] else ACTIONS[key] + " · Indisponível"
	if key == "explore":
		captions[key] = "Mirante · Ver a cachoeira" + (" ou convidar " + " ou ".join(names) if not names.is_empty() else "")
	if key == "flowers":
		available[key] = true
		captions[key] = "Canteiro · Soltar pétalas ao vento" if not life.current.petals.active() else "Canteiro · Visitar as flores"
		if not names.is_empty():
			captions[key] += " · Convidar " + " ou ".join(names)
	if not details.is_empty():
		captions[key] += "\n" + "     ".join(details)

func update_choices(opening := false) -> void:
	var key: String = life.pending_object
	var enabled := false
	var first: Button = choices.get_node("Cancel")
	var reasons := PackedStringArray()
	for i in 2:
		var actor = life.actors[i]
		var button: Button = choices.get_child(i)
		var cause: String = life.offer(key, actor, true, true).cause
		button.disabled = cause != "eligible"
		var who: String = life.ACTOR_NAMES[String(actor.actor_id)]
		button.tooltip_text = reason(cause) if button.disabled else ACTIONS[key] + " com " + who
		if button.disabled:
			reasons.append(who + " · " + reason(cause))
		elif not enabled:
			first = button
			enabled = true
	var auto: Button = choices.get_node("Automatic")
	# Direct and automatic offers differ only with the experimental affinity bonus.
	auto.disabled = not enabled
	if life.invite_affinity_bonus > 0.0:
		auto.disabled = not life.actors.any(func(actor): return life.offer(key, actor, true).cause == "eligible")
	auto.tooltip_text = "Indisponível agora" if auto.disabled else "Escolher quem está mais disposto"
	for b: Button in [choices.get_child(0), choices.get_child(1), auto]:
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
	if key == "explore":
		first = life.get_node("../MiranteVivo").solo
	if key == "flowers" and not life.current.button.disabled:
		first = life.current.button
	if opening:
		first.grab_focus()
	life.invite_prompt.text = life.TITLES[key] + (" · Quem convidar?" if enabled else " · Indisponível agora")
	if key == "explore":
		life.invite_prompt.text = "Mirante · Ver a cachoeira ou convidar"
	if key == "flowers":
		life.invite_prompt.text = "Canteiro · Soltar pétalas ou convidar" if not life.current.button.disabled else "Canteiro · Visitar as flores"
	if key in ["ring", "ball"] and enabled:
		var partner := "Favo" if key == "ring" else "Acácia"
		var verb := "deslizar" if key == "ring" else "devolver"
		life.invite_prompt.text = life.TITLES[key] + " · Com " + partner + " você pode " + verb
	caption = "\n".join(reasons)

func stage() -> String:
	var play = life.character_play
	if ui.open_now():
		if ui.signaling:
			return ui.alternative
		var who: String = life.ACTOR_NAMES[String(ui.invited.actor_id)]
		var action: String = "Acompanhar " + who if ui.discovery_offer else ACTIONS[ui.activity] + " com " + who
		var prefix: String = ui.alternative + "\n" if not ui.alternative.is_empty() else ""
		if ui.invited.actor_id == &"pet":
			action += "    ·    E aceita"
		return prefix + action + "    ·    Esc recusa    ·    %d s" % ceili(maxf(0, ui.until - life.active_seconds))
	if life.discoveries.guide:
		return life.discoveries.hint()
	if play.active():
		var who: String = life.ACTOR_NAMES[String(play.actor.actor_id)]
		if ui.action_button.visible:
			return "Sua vez com %s    ·    %d s    ·    Esc para sair" % [who, ceili(maxf(0, play.deadline - life.active_seconds))]
		if play.toy == "ball":
			if play.returning:
				return "A bola está voltando para " + who + "."
			if play.deadline > 0.0:
				return "Espere a bola parar."
			return who + " vai até a bola."
		if life.ring_result == "pausa final":
			return ""
		if play.fetching:
			match life.ring_result:
				"busca", "coleta":
					return "Favo vai buscar a argola."
				"transporte", "devolução":
					return "Favo traz a argola de volta."
		return "A argola está deslizando." if life.playing else who + " vai até a argola."
	if not life.player_requests.is_empty():
		var ticket: Dictionary = life.player_requests.values().back()
		var who: String = life.ACTOR_NAMES[String(ticket.actor)]
		if ticket.id == "company":
			return "Acácia e Favo · Companhia"
		return who + " · " + ACTIONS[ticket.id]
	var breeze: String = life.current.hint()
	if not breeze.is_empty():
		return breeze
	return "" if thought else wish.get("line", "")

func _physics_process(_delta: float) -> void:
	if not life.session:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	hover = ""
	caption = ""
	var d = life.discoveries
	var modal: bool = life.invite_picker.visible or ui.open_now()
	update_wish()
	if modal or life.character_play.active() or life.get_node("../MiranteVivo").watching:
		life.request_label.hide()
	if life.request_badge.visible:
		var key: String = life.target_for.get(life.request_badge.target, "")
		if modal or key == "" or not seen(key) or (life.character_play.active() and life.request_badge.form == "accepted"):
			life.request_badge.hide()
	var lookout: bool = life.get_node("../MiranteVivo").watching or life.p1_mirante_visible() or (life.get_node("../MiranteVivo").gesture_left > 0 and not d.guide)
	if modal or lookout or life.emotion_diagnostic.visible or d.guide or life.character_play.active():
		for mark: Label in marks.values():
			mark.hide()
	if life.invite_picker.visible:
		update_choices()
		return
	if d.phase == "encontro":
		place_meeting(camera, d.guide)
	caption = stage()
	if lookout or life.emotion_diagnostic.visible or ui.open_now() or d.guide or life.character_play.active():
		return
	if not blocked(pointer):
		hover = key_at(pointer)
	var refresh: bool = life.active_seconds >= next_refresh
	if refresh:
		next_refresh = life.active_seconds + 0.2
	var used: Array[Rect2] = []
	var order: Array = life.targets.keys()
	if hover != "":
		order.erase(hover)
		order.push_front(hover)
	for key: String in order:
		var focus := key == hover
		var mark: Label = marks[key]
		var dog_pose = life.targets.pet.pose
		if not focus and ((key == "pet" and dog_pose.running > 0.0) or (key in ["pet", "ball"] and dog_pose.wagging)):
			mark.hide()
			continue
		if (key == "princess" and life.recall.current.get("actor") == key) or (not focus and not seen(key)):
			mark.hide()
			continue
		if refresh or focus or not captions.has(key):
			describe(key)
		var point := camera.unproject_position(centre(key))
		if focus:
			caption = "" if life.message_time > 0 and life.request_label.text.contains(captions[key]) else captions[key]
		var flower_hint: bool = key == "flowers" and not life.current.petals.active() and life.active_seconds <= 30.0
		if blocked(point) or (not focus and not flower_hint and (key not in LANDMARKS or key == "flowers" or life.active_seconds > 12.0 or (key != "explore" and (not available[key] or not wish.is_empty())))):
			mark.hide()
			continue
		var glyph := symbol if available[key] else "…"
		var named: bool = key in LANDMARKS and (focus or key == "explore" or flower_hint)
		if named:
			glyph = LANDMARKS[key] + "  " + glyph
		var font_size := (16 if focus else 14) if named else (22 if focus else 15)
		if mark.text != glyph or mark.get_theme_font_size("font_size") != font_size:
			mark.add_theme_stylebox_override("normal", tag if named else plain)
			mark.add_theme_constant_override("outline_size", 4 if named else 5)
			mark.text = glyph
			mark.add_theme_font_size_override("font_size", font_size)
			mark.add_theme_color_override("font_color", Color("#ffe17a") if focus else PAPER)
			mark.reset_size()
		var lift := 0.0
		if key == "explore":
			lift = 0.78
		elif key in life.ACTOR_NAMES:
			lift = life.targets[key].body.height * 0.5
		elif key in ["ball", "flowers"]:
			lift = 0.4
		var above := camera.unproject_position(centre(key) + Vector3.UP * lift)
		var anchor := above - Vector2(0, (29 if key == "ring" else 24) if named else (10 if available[key] else 14))
		mark.visible = place_mark(mark, key, anchor, used, focus)
		# A visitor can stand directly above the ball in the opening view.
		if focus and key == "ball" and not mark.visible:
			mark.visible = place_mark(mark, key, point + Vector2(0, 38), used, true)

func place_mark(mark: Label, key: String, origin: Vector2, used: Array[Rect2], focus: bool) -> bool:
	var half := mark.size * 0.5 if mark.text.length() > 1 else (Vector2(14, 13) if focus else Vector2(10, 9))
	# Try either shoulder before dropping a mark. Never redirect the click.
	for offset: Vector2 in [Vector2.ZERO, Vector2(-17, 4), Vector2(17, 4)]:
		var anchor := origin + offset
		if not get_viewport().get_visible_rect().grow(-half.x).has_point(anchor) or blocked(anchor):
			continue
		var bounds := Rect2(anchor - half, half * 2)
		if used.any(func(area): return bounds.intersects(area)):
			continue
		var behind = life.collider_at(anchor)
		if behind is StaticBody3D and behind.collision_layer == OCCLUDER:
			continue
		if life.target_for.has(behind) and life.target_for[behind] != key:
			continue
		used.append(bounds)
		mark.position = (anchor - mark.size * 0.5).round()
		return true
	return false

func place_meeting(camera: Camera3D, guide: Node3D) -> void:
	var button: Button = ui.action_button
	if not button.visible:
		return
	var anchor := camera.unproject_position(guide.global_position)
	var view := get_viewport().get_visible_rect().size
	var pos := anchor + Vector2(-button.size.x / 2, 14)
	if pos.y + button.size.y > view.y - 58:
		pos.y = camera.unproject_position(guide.global_position + Vector3.UP * guide.body.height).y - button.size.y - 14
	pos.x = clampf(pos.x, 8, view.x - button.size.x - 8)
	if Rect2(pos, button.size).intersects(reset.get_global_rect()):
		pos.y = reset.get_global_rect().end.y + 8
	button.position = pos.round()

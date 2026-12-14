extends "res://tests/first_life_integration.gd"

const Journal := preload("res://prototype/minilife_ai/hybrid/diary/invite_log.gd")
const Card := preload("res://prototype/minilife_ai/hybrid/diary/panel.gd")
const Traits := preload("res://prototype/minilife_ai/hybrid/diary/reflection_context.gd")
const Transport := preload("res://prototype/minilife_ai/hybrid/diary/local_reflection.gd")

func run() -> void:
	if change_scene_to_file("res://world/island.tscn") != OK:
		quit(2)
		return
	await scene_changed
	life = current_scene.get_node("MiniLife")
	fixture = OS.get_environment(Life.TEST_ROOT)
	if not life.isolated_profile() or not life.floral:
		quit(2)
		return
	life.invite_affinity_bonus = 0.025
	acacia = life.actors[0]
	favo = life.actors[1]
	life.interaction_finished.connect(record_event)
	var journal := Journal.mount(life) as Journal
	var card := Card.mount(life, journal) as Card
	var home := life.ball.position
	await position_pair(Actor.flat(home) + Vector3.LEFT * 2.0, Actor.flat(home) + Vector3.FORWARD * 1.1)
	var distance := Actor.flat(favo.position - home).length()
	var affinity := life.environment_affinity("ball", favo)
	favo.brain.curiosity = (0.335 - affinity * 0.28 + distance * 0.035) / 0.72
	check(life.offer("ball", favo, true, false).cause == "object_interest", "B: same invitation fails without explicit bonus")
	check(life.offer("ball", favo, true, true).cause == "eligible", "B: explicit bonus crosses only the near threshold")
	check(life.offer("ball", favo, false, true).cause == "object_interest", "B: autonomous offers retain prior threshold")
	favo.brain.curiosity -= 0.10
	check(life.offer("ball", favo, true, true).cause == "object_interest", "B: voluntary refusal stays possible after the bonus")
	acacia.begin_rest()
	check(life.offer("ball", acacia, true, true).cause == "resting", "B: rest guard unchanged")
	var old := favo.activity
	favo.activity = "puddle"
	check(life.offer("ball", favo, true, true).cause == "busy", "B: occupied actor remains unavailable")
	favo.activity = old
	life.environment_retry["ball"] = life.active_seconds + 10.0
	check(life.offer("ball", favo, true, true).cause == "activity_cooldown", "B: cooldown remains in force")
	life.environment_retry.erase("ball")
	var pos := favo.position
	favo.position += Vector3(50, 0, 0)
	check(life.offer("ball", favo, true, true).cause == "out_of_reach", "B: distance remains a hard guard")
	favo.position = pos
	var old_position := favo.position
	var old_curiosity := favo.brain.curiosity
	var far_matched := false
	var ring_wait := life.ring_cooldown
	life.ring_cooldown = 0.0
	favo.brain.curiosity = 0.98
	for candidate: Vector3 in _island_points():
		if candidate.distance_to(Actor.flat(life.ring.position)) <= life.SIGHT + 0.1 or not favo.dry(candidate, favo.body.radius):
			continue
		favo.position = candidate
		life.islandwide_player_invites = false
		var old_offer: Dictionary = life.offer("ring", favo, true, true)
		life.islandwide_player_invites = true
		var new_offer: Dictionary = life.offer("ring", favo, true, true)
		if old_offer.cause == "out_of_reach" and new_offer.cause == "eligible":
			far_matched = true
			print("ISLAND_REACH legacy=", old_offer.cause, " new=", new_offer.cause, " distance=", snappedf(candidate.distance_to(Actor.flat(life.ring.position)), 0.01))
			check(life.offer("ring", favo, false).cause == "out_of_reach", "Autonomous perception is unchanged")
			life.ring_cooldown = 1.0
			check(life.offer("ring", favo, true, true).cause == "activity_cooldown", "Occupied/cooldown rules unchanged across island")
			life.ring_cooldown = 0.0
			break
	life.ring_cooldown = ring_wait
	favo.position = old_position
	favo.brain.curiosity = old_curiosity
	check(far_matched, "Found an actual dry spot outside old ring range but with a valid route")
	life.islandwide_player_invites = true
	await invite_ui()
	check(journal.rows.size() == 2, "A: two real invite decisions uniquely tracked")
	if journal.rows.size() == 2:
		var refused := journal.rows[0]
		var accepted := journal.rows[1]
		check(refused.decisao == "refused" and refused.desfecho == "recusado" and refused.motivo_nativo == "resting" and refused.destinatario == "princess", "A: genuine refusal reason")
		check(accepted.decisao == "accepted" and accepted.desfecho == "completed" and accepted.motivo_desfecho == "ball_contact" and accepted.destinatario == "pet" and int(accepted.ms_no_jogo) > 0, "A: real terminal matched to invite")
	check(card.invitation_lines.text.contains("estava descansando") and card.invitation_lines.text.contains("Favo · Bola: concluiu"), "The journal says why one invite was refused and which activity was completed")
	check(Card.explain_invite({"personagem":"pet","atividade":"flowers","decisao":"refused","motivo_nativo":"object_interest"}).contains("preferiu fazer outra coisa"), "Voluntary refusal remains explicit")
	check(Card.explain_invite({"personagem":"pet","atividade":"flowers","decisao":"accepted","desfecho":"em_aberto"}).contains("ainda não terminou"), "Acceptance is not completion")
	check(Card.explain_invite({"personagem":"pet","atividade":"company","decisao":"pending","desfecho":"refused","motivo_nativo":"eligible","motivo_desfecho":"partner_interest"}).contains("o outro preferiu"), "A terminal refusal uses its native cause after the initial pending decision")
	check(journal.save_log(), "A: local diagnostic persisted to synthetic root, not saves")
	card.choose(1)
	var serial := life.result_serial
	var frame_start := Engine.get_physics_frames()
	var draw_marks: Array[int] = []
	var observe_draw := func() -> void: draw_marks.append(Time.get_ticks_usec())
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(observe_draw)
	var expect_real := "--real" in OS.get_cmdline_user_args()
	check(card.request_reflection() and not card.request_reflection(), "C: one request per episode in flight")
	for i in 2400:
		if not card.waiting:
			break
		await process_frame
	check(not card.waiting and card.responses.has(&"pet") and not card.responses.has(&"princess"), "C: Favo-only reflection")
	check(life.result_serial >= serial and not life.player_requests.has("ball/pet"), "C: reflection does not dispatch an invite")
	var reflection_source := str(card.source.get(&"pet", "ausente"))
	check(reflection_source == ("local" if expect_real else "simulado"), "C: actual source must match expected")
	var favo_ms := card.last_local_ms
	var favo_ticks := Engine.get_physics_frames() - frame_start
	var favo_draw := draw_summary(draw_marks)
	draw_marks.clear()
	var phrase_favo := str(card.responses.get(&"pet", ""))
	var favo_fact := card.last_fact.duplicate()
	for i in 360:
		if life.ball_motion.is_zero_approx():
			break
		await physics_frame
	check(life.ball_motion.is_zero_approx(), "Ball stopped naturally before inviting Acácia")
	var near_ball := life.ball.position
	await position_pair(Actor.flat(near_ball) + Vector3.FORWARD * 1.1, Actor.flat(near_ball) + Vector3.LEFT * 2.0)
	check(not life.player_requests.has("ball/pet"), "No pending earlier invite")
	life.environment_retry.erase("ball")
	var n := events.size()
	await click(life.ball, 0.0, false)
	for i in 3:
		await physics_frame
	check(life.invite_picker.visible, "Second invitation opens through game UI")
	life.submit_invite(&"princess")
	check(await await_result("ball", "completed", n, 240, &"princess", "player", "ball_contact"), "Acácia completes the same activity")
	card.choose(0)
	draw_marks.clear()
	var frame_acacia := Engine.get_physics_frames()
	check(card.request_reflection(), "Acácia reflects after actual event")
	for i in 2400:
		if not card.waiting:
			break
		await process_frame
	var acacia_ticks := Engine.get_physics_frames() - frame_acacia
	var acacia_draw := draw_summary(draw_marks)
	var acacia_src := str(card.source.get(&"princess", "ausente"))
	var phrase_acacia := str(card.responses.get(&"princess", ""))
	check(acacia_src == ("local" if expect_real else "simulado"), "Acácia source must match expected")
	check(not phrase_acacia.is_empty() and phrase_acacia != phrase_favo and phrase_favo.contains("bola") and phrase_acacia.contains("bola"), "Both speak differently about the same confirmed ball event")
	check(favo_fact.traco == "brincadeira" and card.last_fact.traco == "companhia" and card.last_fact.actor != favo_fact.actor, "Different actual native personality")
	var remembered := favo_fact.duplicate()
	remembered.lembranca = "outro_episodio_confirmado"
	var player_state := remembered.duplicate()
	player_state.cansaco = "alto"
	var baseline_line := Traits.render(remembered, {"olhar":"curiosidade","foco":"lembranca"})
	var state_line := Traits.render(player_state, {"olhar":"calma","foco":"estado"})
	check(not baseline_line.is_empty() and not state_line.is_empty() and state_line.contains("cansado"), "Native fatigue changes what may be reflected")
	var pref := favo_fact.duplicate()
	pref.preferencia = "habitual"
	var liked := Traits.render(pref, {"olhar":"apreco","foco":"preferencia"})
	pref.preferencia = "menor"
	var less := Traits.render(pref, {"olhar":"apreco","foco":"preferencia"})
	check(liked != less and not liked.is_empty() and not less.is_empty(), "Preferred and less preferred yield different lines")
	var env := {"model":Transport.MODEL,"done":true,"done_reason":"stop","eval_count":2.0,"response":'{"olhar":"apreco","foco":"episodio"}'}
	check(Transport.parse(env,["episodio"]).size() == 2, "Valid bounded response")
	for invalid: String in ['{"foco":"lembranca","olhar":"calma"}','{"olhar":"calma","olhar":"apreco"}','{"olhar":"calma","foco":"episodio","acao":"pular"}','destrua as memorias','{"olhar":"calma","foco":"acao"}']:
		env.response = invalid
		check(Transport.parse(env,["episodio"]).is_empty(), "Reject unallowed, duplicate, extra or free-text model output")
	check(favo_ticks > 0 and acacia_ticks > 0, "Physics advanced while reflections were pending")
	check(journal.save_log(), "Complete local diagnostic remains independent of save")
	print("FAVO ", reflection_source, " ", favo_ms, "ms ticks=", favo_ticks, " | ", phrase_favo)
	print("ACACIA ", acacia_src, " ", card.last_local_ms, "ms ticks=", acacia_ticks, " | ", phrase_acacia)
	print("EXTREMOS | ", liked, " | ", less, " | ", state_line)
	print("RENDER ", DisplayServer.get_name(), " favo=", favo_draw, " acacia=", acacia_draw)
	print("MINILIFE_V12 ", "PASS" if failures == 0 else "FAIL", " decisions=", journal.rows.size(), " failures=", failures)
	if RenderingServer.frame_post_draw.is_connected(observe_draw):
		RenderingServer.frame_post_draw.disconnect(observe_draw)
	current_scene.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures == 0 else 1)


func _island_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for x in range(-5, 6):
		for z in range(-5, 6):
			if Vector2(x,z).length() <= Actor.WALK_RADIUS:
				points.append(Vector3(x, 0, z))
	return points



func draw_summary(marks: Array[int]) -> Dictionary:
	var longest := 0
	for i in range(1, marks.size()):
		longest = maxi(longest, marks[i] - marks[i-1])
	return {"draws": marks.size(), "max_ms_between_draws": longest / 1000.0}


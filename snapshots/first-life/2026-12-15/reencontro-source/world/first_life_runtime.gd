extends "res://pilot/multi_persistent/multi_persistent.gd"

signal interaction_finished(event: Dictionary)
signal request_decided(event: Dictionary)
signal ball_contact(actor: StringName, point: Vector3)
signal favo_ring_reencounter(memory_serial: int)

const FavoRingMemory := preload("res://world/favo_ring_memory.gd")
var favo_ring_memory := FavoRingMemory.new()

const AcaciaInvites := preload("res://world/acacia_invites.gd")
const FavoInvites := preload("res://world/favo_invites.gd")
var acacia_invites: CanvasLayer
const CharacterPlay := preload("res://world/character_play.gd")
var character_play: CharacterPlay
const Emotion := preload("res://world/first_life_emotion.gd")
const Relationship := preload("res://world/first_life_relationship.gd")
const PAIR_PROFILE := "user://minilife_first_life_relationship_v1"
const IslandActor := preload("res://world/island_actor.gd")
const TEST_ROOT := "MINIMUNDOS_FIRST_LIFE_TEST_ROOT"
const WORLD_PROFILE := "user://minilife_first_life_v1"
const TITLES := {"company": "Companhia", "ring": "Argola", "flowers": "Flores", "explore": "Exploração",
		"rest": "Descanso", "ball": "Bola", "puddle": "Poça"}
# Exploration has no emotional outcome. Reactions to other activities never boost their own source.
const EMOTIONAL_TENDENCIES := {
	"Alegria": ["ball", -0.04],
	"Curiosidade": ["explore", 0.05],
	"Tranquilidade": ["explore", 0.03],
	"Aconchego": ["company", -0.04],
	"Encanto": ["flowers", -0.04],
}
const ENVIRONMENT := ["ball", "puddle"]
const BALL_RADIUS := 0.40
const BALL_DECELERATION := 1.65
const BALL_LIMIT := 5.35
const ENVIRONMENT_PAUSE := 7.0

const ACTOR_NAMES := {"princess": "Acácia", "pet": "Favo"}
const REFUSAL_TEXT := {
	"resting": "Está descansando", "needs_rest": "Precisa descansar",
	"partner_rest": "O outro precisa descansar", "trip_needs_rest": "Está longe para quem está cansado",
	"busy": "Está em outra atividade", "partner_busy": "O outro está em outra atividade",
	"shared_busy": "Já tem uma atividade em andamento", "already_doing": "Já está nessa atividade",
	"activity_cooldown": "Daqui a pouco", "visitor_cooldown": "Dando um tempinho",
	"out_of_reach": "Não consigo me aproximar daqui", "no_safe_path": "Não encontrei um caminho seguro", "trip_too_long": "Não consigo chegar por esse caminho agora",
		"position_adjustment": "Preciso me posicionar melhor primeiro",
	"rest_not_needed": "Ainda tem energia", "exploration_interest": "Prefere ficar por aqui",
	"company_interest": "Prefere ficar só", "partner_interest": "O outro prefere explorar",
	"object_interest": "Prefere brincar de outra coisa",
}

@export var emotional_influence_enabled := false

@onready var stops := get_node("../FirstLife/Approaches")
@onready var ball: CharacterBody3D = $"../FirstLife/Ball"
@onready var ball_visual: Node3D = $"../FirstLife/Ball/Visual"
@onready var puddle: Node3D = $"../FirstLife/Puddle"
@onready var puddle_pick: Area3D = $"../FirstLife/Puddle/Pick"
@onready var request_label: Label = $Status/Request
@onready var request_badge := $Status/RequestBadge
@onready var emotion_diagnostic: Label = $Status/EmotionDiagnostic
@onready var invite_picker: PanelContainer = $Status/InvitePicker
@onready var invite_prompt: Label = $Status/InvitePicker/Row/Prompt
var relationship := Relationship.new(PAIR_PROFILE)
@export var relationship_enabled := true
var pending_object := ""
var pending_hit := ""
var invite_dispatch: Dictionary = {}
var request_serial := 0
var feedback_request := 0
# Only the experimental entry enables this; the default remains identical.
var invite_affinity_bonus := 0.0
var islandwide_player_invites := false
const ReflectionInfluence := preload("res://prototype/minilife_ai/hybrid/diary/reflection_influence.gd")
var reflection_influence_enabled := false
var reflection_influence := ReflectionInfluence.new()

func register_valid_local_reflection(actor: StringName, fact: Dictionary, interpretation: Dictionary) -> void:
	if not reflection_influence_enabled:
		return
	var entry := reflection_influence.accept(actor, fact, interpretation, Time.get_ticks_msec())
	if not entry.is_empty():
		_log_reflection_influence(entry)

func _log_reflection_influence(entry: Dictionary) -> void:
	if OS.get_environment("MM_V11_LOG") == "1":
		print("MINILIFE_V13 ", JSON.stringify(entry))

func nearby() -> bool:
	# Only the pending player rendezvous uses island-wide invitation rules.
	if islandwide_player_invites and phase == &"convite" and origin == "jogador" and inviter and partner and not observer:
		return player_requests.has(request_key("company", inviter))
	return super()


func invited_score(score: float, direct: bool) -> float:
	return score + clampf(invite_affinity_bonus, 0.0, 0.03) if direct else score

var player_requests: Dictionary = {}
var company_retry_at := -1.0
var flower_revisit_after: Dictionary = {}
var result_serial := 0
var message_time := 0.0
var environment_retry: Dictionary = {}
var ball_motion := Vector3.ZERO
var last_autonomous_decisions: Dictionary[StringName, Dictionary] = {}
var emotions: Dictionary[StringName, Emotion] = {
	&"princess": Emotion.new(&"princess"),
	&"pet": Emotion.new(&"pet"),
}

func _init() -> void:
	folder = ""

func _ready() -> void:
	if OS.has_environment(TEST_ROOT):
		if not isolated_profile():
			push_error("First Life: perfil sintético inválido.")
			get_tree().quit(2)
			return
		folder = WORLD_PROFILE
	super()
	if not folder.is_empty() and floral:
		relationship.load_profile(session.writable and writable and flower_writable)
	if OS.get_environment("MM_ACACIA_INVITES") == "1" and isolated_profile():
		acacia_invites = FavoInvites.new() if OS.get_environment("MM_FAVO_INVITES") == "1" else AcaciaInvites.new()
		acacia_invites.name = "AcaciaInvites"
		add_child(acacia_invites)
		character_play = CharacterPlay.new(self, acacia_invites.action_button)
	interaction_finished.connect(remember_favo_ring)
	proxy.collision_layer = 2
	proxy.collision_mask = 11
	ring_query.collision_mask = 11
	var buttons := $Status/InvitePicker/Row/Choices
	buttons.get_node("Acacia").pressed.connect(submit_invite.bind(&"princess"))
	buttons.get_node("Favo").pressed.connect(submit_invite.bind(&"pet"))
	buttons.get_node("Automatic").pressed.connect(submit_invite.bind(&""))
	buttons.get_node("Cancel").pressed.connect(close_invite)
	if not folder.is_empty():
		print("First Life: ", get_parent().scene_file_path, " · princess / pet · perfil sintético")

func profile_admitted() -> bool:
	# The regular entry has an in-memory session. Only the isolated run opens V1 files.
	return folder.is_empty() or isolated_profile()

func isolated_profile() -> bool:
	var fixture := OS.get_environment(TEST_ROOT).replace("\\", "/").trim_suffix("/")
	var temp := OS.get_environment("TEMP").replace("\\", "/").trim_suffix("/")
	var user_temp := OS.get_environment("USERPROFILE").replace("\\", "/").path_join("AppData/Local/Temp")
	var project := ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	var local_profiles := project.get_base_dir().path_join("logs/profiles")
	var prefix := "MiniMundos-FirstLife-P0-"
	var suffix := fixture.get_file().trim_prefix(prefix)
	if not temp.is_absolute_path() or temp not in [user_temp, local_profiles] or fixture.simplify_path() != fixture \
			or fixture.get_base_dir() != temp or not fixture.get_file().begins_with(prefix) \
			or suffix.length() != 32 or not suffix.is_valid_hex_number(false):
		return false
	var roaming := fixture.path_join("roaming")
	var local := fixture.path_join("local")
	var userdata := roaming.path_join("Godot/app_userdata/MiniMundos")
	if OS.get_environment("APPDATA").replace("\\", "/") != roaming \
			or OS.get_environment("LOCALAPPDATA").replace("\\", "/") != local \
			or OS.get_user_data_dir().replace("\\", "/") != userdata \
			or not DirAccess.dir_exists_absolute(roaming) or not DirAccess.dir_exists_absolute(local):
		return false
	for leaf: String in [local, userdata.path_join(WORLD_PROFILE.get_file()), userdata.path_join(PAIR_PROFILE.get_file())]:
		var path := leaf
		while path.length() > 3:
			var parent := DirAccess.open(path.get_base_dir())
			if parent and parent.is_link(path.get_file()):
				return false
			path = path.get_base_dir()
	return true

func _physics_process(delta: float) -> void:
	if not session:
		return
	message_time -= delta
	request_label.visible = message_time > 0.0
	if message_time > 0.0:
		request_badge.place_badge()
	else:
		request_badge.hide()
	dispatch_invite()
	for emotion: Emotion in emotions.values():
		emotion.advance(delta)
	super(delta)
	if emotion_diagnostic.visible:
		refresh_emotion_diagnostic()
	var ball_path_clear := roll_ball(delta)
	if character_play:
		character_play.update_ball(ball_path_clear)
	$Feedback.hide()

# The inherited state machines execute and record outcomes. Only decide() admits autonomous work.
func select_initiator() -> Actor:
	return null

func choose_environment() -> void:
	pass

func decide(actor: IslandActor) -> void:
	var local_rest := IslandActor.flat(actor.position)
	var rest_goal: Vector3 = stops.get_node("Rest").position
	if actor.position.distance_to(rest_goal) > 2.5 or actor.route_to(rest_goal).is_empty():
		rest_goal = local_rest
	var choices := {"rest": rest_goal}
	var need := {"rest": actor.brain.fatigue, "explore": actor.brain.curiosity}
	var affinity := {"rest": 0.5, "explore": 0.5}
	var weights := {}
	for i in 5:
		var theta := actor.rng.randf_range(-PI, PI)
		var radius := sqrt(actor.rng.randf()) * IslandActor.WALK_RADIUS
		var point := Vector3(cos(theta), 0.0, sin(theta)) * radius
		var goal := local_rest.move_toward(point, 3.4)
		if goal.distance_to(local_rest) > 0.8 and not actor.route_to(goal).is_empty():
			choices["explore"] = goal
			break
	var visits := {}
	for id: String in ["company", "ring", "flowers", "ball", "puddle"]:
		var candidate := offer(id, actor, false)
		if candidate.cause == "eligible":
			choices[id] = candidate.goal
			visits[id] = candidate
	var personality := personalities[actor.actor_id]
	need.merge({"company": actor.company, "ring": actor.brain.curiosity, "flowers": actor.brain.curiosity})
	affinity.merge({"company": 0.5 + personality.company, "ring": 0.5 + personality.ring, "flowers": 0.5})
	weights.merge({"company": session.duo.profiles[actor.actor_id].weight, "ring": interests[actor.actor_id].weight,
			"flowers": flower_interests[actor.actor_id].weight})
	for id: String in ENVIRONMENT:
		need[id] = actor.brain.curiosity
		affinity[id] = environment_affinity(id, actor)
	var here := Vector2(local_rest.x, local_rest.z)
	var places := {}
	var options: Array[Actor.Brain.Action] = []
	var rest_required := not actor.available()
	for id: String in choices:
		if rest_required and id != "rest":
			continue
		var point: Vector3 = choices[id]
		places[id] = Vector2(point.x, point.z)
		options.append(Actor.Brain.Action.new(id, id, 4.0 + 10.0 * actor.brain.fatigue if id == "rest" else 0.0))
	if relationship_enabled and not rest_required and visits.has("company"):
		affinity["company"] += relationship.affinity_bonus()
	var snapshot := Actor.Brain.Snapshot.new(here, false, places, {}, need, affinity)
	var emotion := emotions[actor.actor_id].snapshot()
	var adjustments := emotional_adjustments(emotion) if emotional_influence_enabled and not rest_required else {}
	var scorer := actor.brain.scorer
	var taken := {}
	var combined := adjustments
	if reflection_influence_enabled:
		var eligible: Array[String] = []
		for option: Actor.Brain.Action in options:
			if option.eligible(snapshot):
				eligible.append(option.id)
		taken = reflection_influence.take(actor.actor_id, eligible, rest_required, Time.get_ticks_msec())
		combined = ReflectionInfluence.overlay(adjustments, taken)
	var choice := scorer.choose(snapshot, options, actor.brain.memory, weights, combined)
	var chosen_id: String = choice.id if choice else ""
	var baseline_id := chosen_id
	var learned_revisit := visits.has("ring") and favo_can_revisit(actor) and favo_ring_memory.pick(baseline_id, scorer.factors)
	if learned_revisit:
		chosen_id = "ring"
	if not taken.is_empty():
		taken["selected"] = chosen_id
		taken["applied"] = 0.0
		if taken.status == "consumed":
			var target := String(taken.activity)
			var capped_before := clampf(float(adjustments.get(target, 0.0)), -scorer.MAX_SCORE_ADJUSTMENT, scorer.MAX_SCORE_ADJUSTMENT)
			var parts: Dictionary = scorer.factors.get(target, {})
			# Derive effect from the same score before/after the extra influence; no second RNG draw.
			var fit_total := clampf(0.40 * float(parts.get("fit", 0.0)) + 0.25 * float(parts.get("novelty", 0.0)) + 0.20 * float(parts.get("access", 0.0)) + 0.15 * float(parts.get("weight", 0.0)), 0.0, 1.0)
			var without := clampf(fit_total + capped_before, 0.0, 1.0)
			taken["applied"] = maxf(0.0, float(parts.get("total", without)) - without)
		_log_reflection_influence(taken)
	var influence := "ligada, sem efeito"
	if not emotional_influence_enabled:
		influence = "desligada"
	elif rest_required:
		influence = "descanso obrigatório"
	elif emotion.intensity == 0.0:
		influence = "neutra"
	var contribution: float = scorer.factors.get(chosen_id, {}).get("emotion", 0.0)
	if taken.get("status") == "consumed" and taken.get("activity") == chosen_id:
		contribution -= float(taken.get("applied", 0.0))
	for adjusted_id: String in adjustments:
		var applied: float = scorer.factors.get(adjusted_id, {}).get("emotion", 0.0)
		if applied != 0.0:
			influence = "%+.3f" % contribution
			if adjusted_id != chosen_id:
				influence += " (%s %+.3f)" % [TITLES[adjusted_id], applied]
	last_autonomous_decisions[actor.actor_id] = {"action": chosen_id, "contribution": contribution,
			"status": influence}
	if learned_revisit:
		last_autonomous_decisions[actor.actor_id].merge({"baseline": baseline_id, "ring_revisit": true})
		start_favo_revisit(actor, visits["ring"].goal)
		return
	if ((chosen_id == "ball" and actor.actor_id == &"princess") or (chosen_id == "ring" and actor.actor_id == &"pet" and OS.get_environment("MM_FAVO_INVITES") == "1")) and is_instance_valid(acacia_invites) and acacia_invites.propose(actor):
		return
	if choice == null:
		actor.remaining = IslandActor.RETRY_DELAY
	elif visits.has(choice.id):
		start_interaction(choice.id, actor, visits[choice.id].goal, false)
	else:
		actor.start_individual(choice.id, choices[choice.id], choice.duration, "autonomous")

func remember_favo_ring(event: Dictionary) -> void:
	favo_ring_memory.record(event, active_seconds)

func favo_can_revisit(actor: IslandActor) -> bool:
	return actor.actor_id == &"pet" and actor.state == &"idle" and actor.activity.is_empty() \
			and actor.available() and not actor.partnered and not invite_picker.visible \
			and invite_dispatch.is_empty() and is_instance_valid(acacia_invites) \
			and not acacia_invites.open_now() and not character_play.active() \
			and favo_ring_memory.eligible(active_seconds, actor.brain.fatigue)

func start_favo_revisit(actor: IslandActor, goal: Vector3) -> void:
	# The native decision has already admitted this route. No synthetic ticket.
	start_interaction("ring", actor, goal, false)
	if observer != actor:
		return
	favo_ring_memory.consume()
	character_play.begin_revisit(actor)
	var visual_node: Node3D = actor.visual
	var rest_angle := visual_node.rotation.x
	var cue := create_tween()
	cue.tween_property(visual_node, "rotation:x", rest_angle + 0.36, 0.25).set_trans(Tween.TRANS_SINE)
	cue.tween_interval(0.16)
	cue.tween_property(visual_node, "rotation:x", rest_angle, 0.30).set_trans(Tween.TRANS_SINE)
	favo_ring_reencounter.emit(favo_ring_memory.used)

func emotional_adjustments(emotion: Dictionary) -> Dictionary:
	var tendency: Array = EMOTIONAL_TENDENCIES.get(emotion.emotion, [])
	if tendency.is_empty() or emotion.intensity == 0.0:
		return {}
	return {tendency[0]: float(tendency[1]) * float(emotion.intensity)}

func offer(id: String, actor: IslandActor, player: bool, direct := false) -> Dictionary:
	if actor.state == &"rest" or actor.activity == "rest":
		return {"cause": "resting"}
	if actor.partnered or (phase == &"convite" and actor in [inviter, partner]):
		return {"cause": "busy", "activity": shared_activity()}
	if actor.activity == id:
		return {"cause": "already_doing", "activity": id}
	if actor.activity in ENVIRONMENT:
		return {"cause": "busy", "activity": actor.activity}
	if id == "rest":
		var pad: Vector3 = stops.get_node("Rest").position
		if actor.brain.fatigue < 0.27:
			return {"cause": "rest_not_needed", "score": actor.brain.fatigue}
		return offer_route(actor, pad, actor.brain.fatigue)
	if not actor.available():
		return {"cause": "needs_rest"}
	if character_play and character_play.holds_ball_turn(actor):
		return {"cause": "busy", "activity": "ball"}
	if id in ENVIRONMENT:
		return offer_environment(id, actor, player, direct)
	if id == "explore":
		var marker: Vector3 = stops.get_node("Lookout").position
		if actor.brain.curiosity < 0.25:
			return {"cause": "exploration_interest", "score": actor.brain.curiosity}
		return offer_route(actor, marker.limit_length(IslandActor.WALK_RADIUS - 0.1), actor.brain.curiosity)
	if observer or phase != &"livre":
		return {"cause": "shared_busy", "activity": shared_activity()}
	if id == "company":
		return offer_company(actor, player, direct)
	return offer_visit(id, actor, player, direct)

func offer_route(actor: IslandActor, point: Vector3, score: float) -> Dictionary:
	if actor.route_to(point).is_empty():
		return {"cause": "no_safe_path"}
	return {"cause": "eligible", "goal": point, "score": score}

func offer_company(actor: IslandActor, player: bool, direct := false) -> Dictionary:
	var other: IslandActor = actors[1] if actor == actors[0] else actors[0]
	var cooldown_left := company_wait(player)
	if cooldown_left > 0.0:
		return {"cause": "activity_cooldown", "seconds_left": cooldown_left}
	if not (player and islandwide_player_invites) and not nearby():
		return {"cause": "out_of_reach"}
	if not other.available() or other.activity == "rest":
		return {"cause": "partner_rest", "partner": other.actor_id}
	if other.partnered or other.activity in ENVIRONMENT or (character_play and character_play.holds_ball_turn(other)):
		return {"cause": "partner_busy", "partner": other.actor_id}
	if other.company < 0.22:
		return {"cause": "partner_interest", "partner": other.actor_id, "score": other.company}
	var score := company_score(actor)
	var threshold := 0.50 if player else 0.72
	if invited_score(score, player and direct) < threshold:
		return {"cause": "company_interest", "score": score, "threshold": threshold}
	var slots := company_slots(actor, other)
	if actor.lane_clear(actor.position, slots[0]) and other.lane_clear(other.position, slots[1]):
		return {"cause": "eligible", "goal": slots[0], "score": score, "threshold": threshold}
	return {"cause": "no_safe_path"}

func invitation_on_cooldown(player: bool) -> bool:
	return company_wait(player) > 0.0

func company_wait(player: bool) -> float:
	if player and company_retry_at >= 0.0:
		return minf(cooldown, maxf(0.0, company_retry_at - active_seconds))
	return cooldown

func offer_visit(id: String, actor: IslandActor, player: bool, direct := false) -> Dictionary:
	var is_ring := id == "ring"
	var cooldown_left := ring_cooldown if is_ring else flower_cooldown
	if cooldown_left > 0.0:
		return {"cause": "activity_cooldown", "seconds_left": cooldown_left}
	var actor_wait: float = actor_cooldowns.get(actor.actor_id, 0.0)
	if player and not is_ring:
		# Reserve again only after this visitor's own flower interval.
		actor_wait = maxf(0.0, float(flower_revisit_after.get(actor.actor_id, 0.0)) - active_seconds)
	if actor_wait > 0.0:
		return {"cause": "visitor_cooldown", "seconds_left": actor_wait}
	var object := ring if is_ring else flowers
	var radius := OUTER_RADIUS if is_ring else FLOWERS_RADIUS
	var offset := IslandActor.flat(actor.position - object.position)
	var distance := offset.length()
	var island_invite := player and islandwide_player_invites
	if not island_invite and (distance <= radius or distance > SIGHT):
		return {"cause": "out_of_reach", "distance": distance}
	if island_invite and distance <= radius:
		return {"cause": "position_adjustment"}
	var score_distance := minf(distance, SIGHT * 0.55) if island_invite else distance
	var score := ring_score(actor, score_distance, false) if is_ring else flower_score(actor, score_distance, false)
	var threshold := 0.18 if player else 0.30
	if invited_score(score, player and direct) < threshold:
		return {"cause": "object_interest", "score": score, "threshold": threshold}
	var direction := offset.normalized()
	var shortest := INF
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var goal := IslandActor.flat(object.position) + direction.rotated(Vector3.UP, angle) * (radius + actor.body.radius + 0.30)
		var travel := route_duration(actor, actor.route_to(goal))
		shortest = minf(travel, shortest)
		if travel + 0.5 < TRAVEL_TIMEOUT and actor.brain.fatigue + travel * 0.055 < 0.67:
			return {"cause": "eligible", "goal": goal, "score": score, "travel": travel}
	if is_inf(shortest):
		return {"cause": "no_safe_path"}
	if shortest + 0.5 >= TRAVEL_TIMEOUT:
		return {"cause": "trip_too_long", "travel": shortest}
	return {"cause": "trip_needs_rest", "travel": shortest}

func shared_activity() -> String:
	if observer:
		return "flowers" if visiting_flowers else "ring"
	return "company" if phase != &"livre" else ""

func route_duration(actor: IslandActor, route: PackedVector3Array) -> float:
	if route.is_empty():
		return INF
	var previous := IslandActor.flat(actor.position)
	var distance := 0.0
	for point in route:
		distance += point.distance_to(previous)
		previous = point
	return distance / actor.walk_speed()

func environment_affinity(id: String, actor: IslandActor) -> float:
	var personality := personalities[actor.actor_id]
	return 0.60 + 10.0 * (personality.ring if id == "ball" else personality.company)

func offer_environment(id: String, actor: IslandActor, player: bool, direct := false) -> Dictionary:
	if environment_retry.get(id, 0.0) > active_seconds or (id == "ball" and not ball_motion.is_zero_approx()):
		return {"cause": "activity_cooldown"}
	for visitor: IslandActor in actors:
		if visitor.activity == id:
			return {"cause": "shared_busy", "activity": id}
	var center := IslandActor.flat(ball.position if id == "ball" else puddle.position)
	var offset := IslandActor.flat(actor.position) - center
	var distance := offset.length()
	var radius := BALL_RADIUS if id == "ball" else IslandActor.PUDDLE_RADIUS
	var island_invite := player and islandwide_player_invites
	if not island_invite and (distance > Actor.Brain.Snapshot.SIGHT or distance < radius):
		return {"cause": "out_of_reach", "distance": distance}
	if island_invite and distance < radius:
		return {"cause": "position_adjustment"}
	var score_distance := minf(distance, Actor.Brain.Snapshot.SIGHT * 0.55) if island_invite else distance
	var score := actor.brain.curiosity * 0.72 + environment_affinity(id, actor) * 0.28 - score_distance * 0.035
	var threshold := 0.35 if player else 0.46
	if invited_score(score, player and direct) < threshold:
		return {"cause": "object_interest", "score": score, "threshold": threshold}
	var shortest := INF
	var clearance := radius + actor.body.radius + 0.17
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var goal := center + offset.normalized().rotated(Vector3.UP, angle) * clearance
		var travel := route_duration(actor, actor.route_to(goal))
		shortest = minf(travel, shortest)
		if travel + 0.8 < TRAVEL_TIMEOUT and actor.brain.fatigue + (travel + 0.8) * 0.055 < 0.67:
			return {"cause": "eligible", "goal": goal, "score": score, "travel": travel}
	if is_inf(shortest):
		return {"cause": "no_safe_path"}
	if shortest + 0.8 >= TRAVEL_TIMEOUT:
		return {"cause": "trip_too_long", "travel": shortest}
	return {"cause": "trip_needs_rest", "travel": shortest}

func update_environment(actor: IslandActor, delta: float) -> void:
	actor.interaction_time -= delta
	if not actor.available():
		actor.end_environment("cancelled", "pausa para descansar")
		return
	if actor.state == &"observe":
		var distance := IslandActor.flat(actor.position - puddle.position).length()
		if not actor.dry(actor.position, actor.body.radius) or distance > IslandActor.PUDDLE_RADIUS + actor.body.radius + 0.30:
			actor.end_environment("cancelled", "blocked")
			return
		actor.face(puddle, delta)
		if actor.interaction_time <= 0.0:
			actor.end_environment("completed", "observed_dry_bank")
		return
	actor.face(ball, delta)
	var direction := IslandActor.flat(ball.position - actor.position).normalized()
	var speed := actor.walk_speed()
	var step := direction * speed * delta
	if actor.interaction_time <= 0.0 or not actor.dry_lane(actor.position, actor.position + step, actor.body.radius):
		actor.end_environment("cancelled", "blocked")
		return
	var contact := actor.move_and_collide(step, false, 0.001)
	if not contact:
		return
	if contact.get_collider() != ball:
		actor.end_environment("cancelled", "blocked")
		return
	var normal := IslandActor.flat(contact.get_normal()).normalized()
	var push := -normal * minf(1.65, speed * maxf(0.0, -direction.dot(normal)) * 1.6)
	if push.length() <= 0.05 or not ball_step_safe(push * delta):
		actor.end_environment("cancelled", "blocked")
		return
	ball_motion = push
	ball_contact.emit(actor.actor_id, contact.get_position())
	roll_ball(delta)
	actor.end_environment("completed", "ball_contact")

func ball_step_safe(step: Vector3) -> bool:
	var guide: IslandActor = actors[0]
	return IslandActor.flat(ball.position + step).length() <= BALL_LIMIT \
			and guide.dry_lane(ball.position, ball.position + step, BALL_RADIUS) \
			and not ball.test_move(ball.global_transform, step, null, 0.001, true)

func roll_ball(delta: float) -> bool:
	if ball_motion.is_zero_approx():
		return true
	var step := ball_motion * delta
	if not ball_step_safe(step):
		ball_motion = Vector3.ZERO
		return false
	ball.position += step
	ball_visual.rotate(Vector3.UP.cross(step).normalized(), step.length() / BALL_RADIUS)
	ball_motion = ball_motion.move_toward(Vector3.ZERO, BALL_DECELERATION * delta)
	return true

func company_slots(actor: IslandActor, other: IslandActor) -> PackedVector3Array:
	var center := IslandActor.flat((actor.position + other.position) * 0.5).limit_length(4.1)
	var side := IslandActor.flat(actor.position - other.position).normalized() * 0.78
	return [center + side, center - side]

func start_interaction(id: String, actor: IslandActor, goal: Vector3, player: bool) -> void:
	if id in ["explore", "rest"] or id in ENVIRONMENT:
		actor.start_individual(id, goal, 4.0 + 10.0 * actor.brain.fatigue, "player" if player else "autonomous")
		return
	if id == "company":
		invite(actor, player)
		return
	actor.finish_individual("cancelled", "other_context")
	if id == "ring":
		start_ring_visit(Visit.new(actor, goal, 0.0), player)
	else:
		start_flowers(Visit.new(actor, goal, 0.0), "pedido do jogador" if player else "curiosidade / distância")

func begin_approach() -> void:
	var points := company_slots(inviter, partner)
	if not inviter.lane_clear(inviter.position, points[0]) or not partner.lane_clear(partner.position, points[1]):
		finish("recusa", "sem caminho seguro")
		return
	for actor: IslandActor in [inviter, partner]:
		actor.finish_individual("cancelled", "other_context")
		actor.partnered = true
	inviter.walk_to(points[0])
	partner.walk_to(points[1])
	record("aceite", str(partner.actor_id))
	result = "aceito"
	phase = &"aproximação"
	deadline = travel_timeout
	var ticket: Dictionary = player_requests.get(request_key("company", inviter), {})
	if not ticket.is_empty():
		announce_accepted(ticket)

func lanes_clear(ring_motion: Vector3, actor_motion: Vector3) -> bool:
	return observer.dry_lane(ring.position, ring.position + ring_motion, OUTER_RADIUS + SWEEP_MARGIN) \
			and observer.dry_lane(observer.position, observer.position + actor_motion, observer.body.radius) \
			and super(ring_motion, actor_motion)

func update_visit(delta: float) -> void:
	if character_play and character_play.waits_for_ring():
		character_play.update_ring(delta)
	else:
		super(delta)

func queue_tap(point: Vector2) -> void:
	if is_instance_valid(acacia_invites) and acacia_invites.contains_point(point):
		return
	super(point)

func pick_actor() -> void:
	var camera := get_viewport().get_camera_3d()
	var start := camera.project_ray_origin(tap_position)
	var ray := PhysicsRayQueryParameters3D.create(start, start + camera.project_ray_normal(tap_position) * camera.far)
	ray.collide_with_areas = true
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	var protection: StaticBody3D = get_node("../FirstLife/Protection")
	if hit.get("collider") == protection:
		var shape := protection.shape_owner_get_owner(protection.shape_find_owner(hit.shape)) as CollisionShape3D
		if shape and String(shape.name).begins_with("Rim"):
			# The invisible walking guard can cover the visible deck from this camera angle.
			ray.exclude = [protection.get_rid()]
			hit = space.intersect_ray(ray)
	tap_collider(hit.get("collider"))

func tap_collider(collider: Object) -> void:
	var hit := String(collider.name) if collider is Node else ""
	if collider is IslandActor:
		request("company", collider, hit)
	elif collider == ring or collider == $Ring/Pick:
		open_invite("ring", hit)
	elif collider == flowers:
		open_invite("flowers", hit)
	elif collider == ball:
		open_invite("ball", hit)
	elif collider == puddle_pick:
		open_invite("puddle", hit)
	elif collider == $RestPick:
		open_invite("rest", hit)
	elif collider == $ExplorePick:
		open_invite("explore", hit)
	else:
		request_serial += 1
		request_decided.emit({"request_id": request_serial, "decision": "ignored", "target": "",
				"hit_node": hit, "source": "raycast", "cause": "no_hit" if hit.is_empty() else "non_interactive_hit"})

func open_invite(id: String, hit: String) -> void:
	pending_object = id
	pending_hit = hit
	invite_prompt.text = "%s: quem você quer convidar?" % TITLES[id]
	invite_picker.show()
	$Status/InvitePicker/Row/Choices/Acacia.grab_focus()

func close_invite() -> void:
	pending_object = ""
	pending_hit = ""
	invite_picker.hide()

func submit_invite(actor_id: StringName) -> void:
	if not invite_picker.visible or pending_object.is_empty() or not invite_dispatch.is_empty():
		return
	invite_dispatch = {"id": pending_object, "hit": pending_hit, "actor": actor_id}
	close_invite()

func dispatch_invite() -> void:
	if invite_dispatch.is_empty():
		return
	var selection := invite_dispatch
	invite_dispatch = {}
	var selected: IslandActor
	if selection.actor != &"":
		for actor: IslandActor in actors:
			if actor.actor_id == selection.actor:
				selected = actor
				break
		if selected == null:
			return
	request(selection.id, selected, selection.hit)

func request(id: String, selected: IslandActor = null, hit_node := "", from_character := false) -> bool:
	if not TITLES.has(id):
		return false
	request_serial += 1
	var ticket := {"request_id": request_serial, "id": id, "hit_node": hit_node,
			"target": String(selected.actor_id) if selected else id,
			"source": "api" if hit_node.is_empty() else "raycast",
			"requested_actor": String(selected.actor_id) if selected else "automatic", "requested_at_msec": Time.get_ticks_msec()}
	var candidates: Array[Dictionary] = []
	var best := {}
	var chosen: IslandActor
	for actor: IslandActor in actors:
		if selected and actor != selected:
			continue
		var candidate := offer(id, actor, true, selected != null and not hit_node.is_empty())
		var details := candidate.duplicate()
		details.erase("goal")
		details.merge({"actor": actor.actor_id, "state": actor.state, "current_activity": actor.activity,
				"available": candidate.cause == "eligible", "fatigue": actor.brain.fatigue,
				"company": actor.company, "curiosity": actor.brain.curiosity})
		candidates.append(details)
		if candidate.cause == "eligible" and (best.is_empty() or candidate.score > best.score):
			best = candidate
			chosen = actor
	ticket["candidates"] = candidates
	feedback_request = request_serial
	if not chosen:
		var refusal := visible_refusal(candidates)
		ticket.merge({"decision": "refused", "cause": refusal.cause, "actor": refusal.actor,
				"badge": badge_for(refusal.cause)})
		request_decided.emit(ticket)
		var detail: String = REFUSAL_TEXT.get(refusal.cause, "Convite recusado")
		if invite_affinity_bonus > 0.0:
			if refusal.cause in ["object_interest", "company_interest", "exploration_interest"]:
				detail = "Prefiro fazer outra coisa agora."
			elif refusal.cause == "partner_interest":
				detail = "O outro prefere fazer outra coisa."
		var name_prefix: String = ACTOR_NAMES[String(selected.actor_id)] + ": " if selected else ""
		present_feedback(ticket, TITLES[id] + " · " + name_prefix + detail)
		return false
	ticket.merge({"decision": "pending", "cause": "eligible", "actor": chosen.actor_id, "badge": ""})
	player_requests[request_key(id, chosen)] = ticket
	if from_character and character_play:
		character_play.begin(id, chosen, request_serial)
	if id == "company":
		request_decided.emit(ticket)
		present_feedback(ticket, "Companhia · convite")
	else:
		announce_accepted(ticket)
	start_interaction(id, chosen, best.goal, true)
	return true

func announce_accepted(ticket: Dictionary) -> void:
	var event := ticket.duplicate()
	event["decision"] = "accepted"
	event["badge"] = "accepted"
	request_decided.emit(event)
	if event.request_id == feedback_request:
		present_feedback(event, TITLES[event.id] + " · pedido aceito por " + ACTOR_NAMES[String(event.actor)])

func request_key(id: String, actor: IslandActor) -> String:
	return id + "/" + String(actor.actor_id)

func visible_refusal(candidates: Array[Dictionary]) -> Dictionary:
	# Prefer an actor near a decision over a teammate who is already resting or occupied.
	var priority := ["activity_cooldown", "visitor_cooldown", "shared_busy", "busy", "already_doing",
			"partner_busy", "partner_rest", "resting", "needs_rest", "trip_needs_rest"]
	for candidate in candidates:
		if not candidate.cause in priority:
			return candidate
	for cause in priority:
		for candidate in candidates:
			if candidate.cause == cause:
				return candidate
	return candidates[0]

func badge_for(cause: String) -> String:
	match cause:
		"resting", "needs_rest", "partner_rest", "trip_needs_rest":
			return "resting"
		"busy", "partner_busy", "shared_busy", "already_doing":
			return "busy"
		"activity_cooldown", "visitor_cooldown":
			return "waiting"
		"out_of_reach", "trip_too_long":
			return "distance"
		"no_safe_path", "position_adjustment":
			return "blocked"
		"rest_not_needed", "exploration_interest", "company_interest", "partner_interest", "object_interest":
			return "disinterest"
	return ""

func present_feedback(ticket: Dictionary, message: String) -> void:
	var anchor: Node3D
	var height := 0.75
	match String(ticket.target):
		"princess", "pet":
			anchor = actors[0] if String(ticket.target) == "princess" else actors[1]
			height = anchor.get_node("CollisionShape3D").shape.height + 0.15
		"ring":
			anchor = ring
		"flowers":
			anchor = flowers
		"ball":
			anchor = ball
		"puddle":
			anchor = puddle
		"rest":
			anchor = $RestPick
		"explore":
			anchor = $ExplorePick
	request_badge.present(ticket.badge, anchor, height)
	show_message(message)

func refresh_emotion_diagnostic() -> void:
	var lines := PackedStringArray(["EMOÇÕES   ·   F4: Influência " + ("ligada" if emotional_influence_enabled else "desligada")])
	for actor_id in emotions:
		var state := emotions[actor_id].snapshot()
		var cause: Dictionary = state.event
		lines.append("%s  ·  %s %.0f%%" % [ACTOR_NAMES[actor_id], state.emotion, state.intensity * 100.0])
		if not cause.is_empty():
			lines[lines.size() - 1] += "  ·  " + TITLES[cause.id]
		var decision: Dictionary = last_autonomous_decisions.get(actor_id, {})
		if not decision.is_empty():
			lines.append("Escolha: %s  ·  %s" % [TITLES.get(decision.action, "nenhuma"), decision.status])
	var bond := relationship.snapshot()
	lines.append("")
	lines.append("VÍNCULO DA DUPLA   ·   " + ("ativo" if relationship_enabled else "desligado"))
	lines.append("Familiaridade %.1f%%   ·   Confiança %.1f%%" % [bond.familiaridade / 10.0, bond.confianca / 10.0])
	lines.append("Afinidade %.1f%%   ·   %s" % [bond.afinidade / 10.0, relationship.status])
	emotion_diagnostic.text = "\n".join(lines)

func _unhandled_key_input(event: InputEvent) -> void:
	if emotion_diagnostic.visible and event is InputEventKey and event.physical_keycode == KEY_F4 \
			and event.pressed and not event.echo:
		emotional_influence_enabled = not emotional_influence_enabled
		refresh_emotion_diagnostic()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode == KEY_F3 and event.pressed and not event.echo:
		emotion_diagnostic.visible = not emotion_diagnostic.visible
		if emotion_diagnostic.visible:
			refresh_emotion_diagnostic()
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("cancel") or event.is_echo():
		return
	if is_instance_valid(acacia_invites) and acacia_invites.open_now():
		acacia_invites.answer(false)
		get_viewport().set_input_as_handled()
		return
	if invite_picker.visible:
		close_invite()
		get_viewport().set_input_as_handled()
		return
	if character_play and character_play.cancel_ball():
		get_viewport().set_input_as_handled()
		return
	if observer:
		end_visit("cancelada pelo jogador")
	elif phase in [&"aproximação", &"passeio", &"companhia"]:
		finish("cancelamento", "cancelada pelo jogador")
	else:
		var cancelled := false
		for actor: IslandActor in actors:
			if actor.activity in ENVIRONMENT and actor.activity_origin == "player":
				actor.end_environment("cancelled", "cancelada pelo jogador")
				cancelled = true
		if not cancelled:
			return
	get_viewport().set_input_as_handled()

func finish(outcome: String, why: String) -> void:
	var actor := inviter
	var requested := origin == "jogador"
	var previous := phase
	var interrupted_route := outcome == "cancelamento" and why == "caminho ocupado ou prazo esgotado"
	var route_cause := ""
	if interrupted_route:
		route_cause = "blocked" if inviter.blocked or partner.blocked else "timeout"
	super(outcome, why)
	if previous != &"livre" and phase == &"livre":
		# Retry a later gesture after failed travel. Autonomous pacing stays at interval.
		company_retry_at = active_seconds + RETRY_INTERVAL if interrupted_route else -1.0
		var terminal: String = {"conclusão": "completed", "recusa": "refused", "cancelamento": "cancelled"}[outcome]
		publish("company", actor, "player" if requested else "autonomous", terminal, why, route_cause, partner)

func _finish_visit(id: int, outcome: String) -> void:
	var actor := observer
	var requested := ring_origin == "jogador"
	super(id, outcome)
	if id != 0 and actor and not observer:
		publish("ring", actor, "player" if requested else "autonomous",
				"completed" if outcome == "concluída" else "cancelled", outcome)

func finish_flower_visit(id: int, outcome: String) -> void:
	var actor := observer
	var requested := flower_requested
	super(id, outcome)
	if id != 0 and actor and not observer:
		flower_revisit_after[actor.actor_id] = active_seconds + ACTOR_INTERVAL
		publish("flowers", actor, "player" if requested else "autonomous",
				"completed" if outcome == "concluída" else "cancelled", outcome)

func publish(id: String, actor: IslandActor, source: String, outcome: String, cause: String,
			cause_code := "", companion: Actor = null) -> void:
	if id in ENVIRONMENT:
		environment_retry[id] = active_seconds + ENVIRONMENT_PAUSE
	result_serial += 1
	var ticket: Dictionary = {}
	if source == "player":
		var key := request_key(id, actor)
		ticket = player_requests.get(key, {})
		player_requests.erase(key)
	var event := {"serial": result_serial, "id": id, "actor": actor.actor_id,
			"origin": source, "outcome": outcome, "cause": cause, "cause_code": cause_code, "request_id": ticket.get("request_id", 0),
			"target": ticket.get("target", "")}
	if companion:
		var shared_terminal := event.duplicate()
		shared_terminal["bond_run"] = relationship.run_id
		accept_relationship_terminal(shared_terminal, companion.actor_id)
	emotions[actor.actor_id].record(event)
	if companion and outcome == "completed":
		var shared_event := event.duplicate()
		shared_event["actor"] = companion.actor_id
		emotions[companion.actor_id].record(shared_event)
	interaction_finished.emit(event)
	if not ticket.is_empty() and ticket.request_id == feedback_request:
		var feedback := ticket.duplicate()
		var presentation := terminal_feedback(outcome, cause, cause_code)
		feedback["badge"] = presentation[0]
		present_feedback(feedback, TITLES[id] + " · " + presentation[1])

func accept_relationship_terminal(event: Dictionary, companion_id: StringName) -> bool:
	if not relationship_enabled or not relationship.record_shared(event, companion_id):
		return false
	if relationship.can_write and isolated_profile():
		relationship.persist()
	return true

func terminal_feedback(outcome: String, cause: String, cause_code: String) -> PackedStringArray:
	if outcome == "completed":
		return ["accepted", "Terminou"]
	if cause_code == "blocked" or cause in ["blocked", "caminho ocupado", "sem caminho seguro"]:
		return ["blocked", "Caminho bloqueado"]
	match cause:
		"hora de descansar", "pausa para descansar":
			return ["resting", "Precisa descansar"]
		"prefere explorar":
			# Companhia reports this same cause for distance and preference before approach.
			return ["disinterest", "Prefere fazer outra coisa agora"] if nearby() or islandwide_player_invites else ["distance", "Não consigo me aproximar daqui"]
		"cancelada pelo jogador":
			return ["", "Cancelado"]
		"prazo esgotado":
			return ["", "O percurso foi interrompido"]
	if cause_code == "timeout":
		return ["", "O percurso foi interrompido"]
	return ["", "Convite recusado" if outcome == "refused" else "Atividade interrompida"]

func show_message(message: String) -> void:
	request_label.text = message
	message_time = 2.75

func _exit_tree() -> void:
	if relationship.release() != OK:
		push_error("Falha na trava de relacionamento.")
	super()

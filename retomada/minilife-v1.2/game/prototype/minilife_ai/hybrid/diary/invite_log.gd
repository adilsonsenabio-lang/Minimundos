extends Node

const Life := preload("res://world/first_life_runtime.gd")
signal changed
const MAX_ROWS := 96
const FILE := "convites-v11.json"
const ACTIVITIES := ["ball", "puddle", "ring", "flowers", "company", "rest", "explore"]
const ACTORS := ["princess", "pet"]
const REASONS := ["eligible", "object_interest", "company_interest", "partner_interest", "exploration_interest", "resting", "busy", "shared_busy", "already_doing", "needs_rest", "rest_not_needed", "partner_rest", "partner_busy", "no_safe_path", "out_of_reach", "position_adjustment", "trip_too_long", "trip_needs_rest", "activity_cooldown", "visitor_cooldown", "ball_contact", "observed_dry_bank", "blocked", "cancelled"]
var rows: Array[Dictionary] = []
var life: Life
var disk_enabled := true

static func mount(runtime: Life, write_disk := true) -> Node:
	var journal := new()
	journal.life = runtime
	journal.disk_enabled = write_disk
	runtime.add_child(journal)
	return journal

func _ready() -> void:
	if life == null or not life.isolated_profile():
		queue_free()
		return
	life.request_decided.connect(_decided)
	life.interaction_finished.connect(_finished)

func _decided(e: Dictionary) -> void:
	var id := int(e.get("request_id", 0))
	var activity := str(e.get("id", ""))
	var decision := str(e.get("decision", ""))
	if id <= 0 or not activity in ACTIVITIES or not decision in ["pending", "accepted", "refused"]:
		return
	var actor := str(e.get("actor", ""))
	var row := _find(id)
	if row.is_empty():
		row = {"id_convite": id, "ms_no_jogo": int(e.get("requested_at_msec", 0)),
			"atividade": activity, "destinatario": _allow(str(e.get("requested_actor", "")), ACTORS + ["automatic"]),
			"personagem": _allow(actor, ACTORS)}
		rows.push_back(row)
		if rows.size() > MAX_ROWS:
			rows.pop_front()
	row["decisao"] = decision
	row["motivo_nativo"] = _allow(str(e.get("cause", "")), REASONS)
	row["atividade_escolhida"] = activity if decision == "accepted" else "desconhecida"
	row["desfecho"] = "recusado" if decision == "refused" else "em_aberto"
	changed.emit()

func _finished(e: Dictionary) -> void:
	var row := _find(int(e.get("request_id", 0)))
	if row.is_empty() or str(e.get("origin", "")) != "player" or e.get("id") != row.atividade or str(e.get("actor", "")) != row.personagem:
		return
	row["desfecho"] = _allow(str(e.get("outcome", "")), ["completed", "cancelled", "refused", "interrupted"])
	var code := str(e.get("cause_code", ""))
	if code.is_empty():
		code = str(e.get("cause", ""))
	var terminal_codes := {"hora de descansar":"needs_rest", "pausa para descansar":"needs_rest", "sem caminho seguro":"no_safe_path",
			"caminho ocupado":"blocked", "cancelada pelo jogador":"cancelled", "prazo esgotado":"trip_too_long"}
	if row.atividade == "company" and e.get("outcome") == "refused" and code == "prefere explorar":
		code = "partner_interest" if life.islandwide_player_invites else ""
	row["motivo_desfecho"] = _allow(str(terminal_codes.get(code, code)), REASONS)
	if e.get("outcome") == "completed":
		row["atividade_escolhida"] = row.atividade
	changed.emit()

func _allow(value: String, allowed: Array) -> String:
	return value if value in allowed else "desconhecido"

func _find(id: int) -> Dictionary:
	for row: Dictionary in rows:
		if row.id_convite == id:
			return row
	return {}

func save_log() -> bool:
	if life == null or not life.isolated_profile():
		return false
	var path := OS.get_environment(Life.TEST_ROOT).path_join(FILE)
	var handle := FileAccess.open(path, FileAccess.WRITE)
	if handle == null:
		return false
	var snapshot: Array = rows.duplicate(true)
	for row: Dictionary in snapshot:
		if row.get("desfecho") == "em_aberto":
			row["desfecho"] = "sessao_encerrada_sem_resultado"
	handle.store_string(JSON.stringify({"schema": 1, "eventos": snapshot}, "\t"))
	handle.close()
	return true

func _notification(what: int) -> void:
	if disk_enabled and what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_log()


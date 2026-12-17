extends "res://pilot/memory/storage.gd"

const Trips := preload("res://world/living_exploration.gd")
const Ground := preload("res://world/island_ground.gd")
const PROFILE := "user://companhia_p6_v1"
const CAPACITY := 6
const PLAYS := {"princess": "returned_ball", "pet": "slid_ring"}
const OBSERVED := "observed_together"
const DELAY := 6.0

var history := {"princess": [], "pet": []}
var generation := 0
var status := "sessão"
var writable := false
var ready_at := {}
var last_trip := {}
var next_line := 0

func _init() -> void:
	super(PROFILE)
	envelope = "companhia_p6"

func load_profile() -> void:
	var owner := acquire()
	var loaded := choose(scan())
	writable = owner and loaded.writable
	status = loaded.source if owner else "somente leitura"
	if loaded.has("doc"):
		var data: Dictionary = loaded.doc[envelope]
		generation = int(data.generation)
		history = data.history
		next_line = int(data.next_line)

static func location(region: String, cell: int) -> Vector3:
	for point: Vector3 in Trips.SHELF_POINTS.get(region, []):
		if Ground.id(Ground.cell_at(point)) == cell:
			return point
	return Vector3.INF

func valid_document(doc: Variant) -> bool:
	if not Duo.keys(doc, [envelope]):
		return false
	var data: Variant = doc[envelope]
	if not Duo.keys(data, ["version", "generation", "history", "next_line"]) \
			or data.version != 1 or not Duo.integer(data.generation, Duo.LIMIT) \
			or not Duo.integer(data.next_line, 1) or not Duo.keys(data.history, Duo.IDS):
		return false
	var seen := {}
	for actor: String in Duo.IDS:
		var entries: Variant = data.history[actor]
		if not entries is Array or entries.size() > CAPACITY:
			return false
		var previous := 0
		for entry: Variant in entries:
			if not Duo.keys(entry, ["seq", "actor", "fact", "region", "cell", "recalled"]) \
					or not Duo.integer(entry.seq, int(data.generation)) or entry.seq <= previous \
					or seen.has(int(entry.seq)) or entry.actor != actor or not entry.recalled is bool \
					or not entry.region is String or not Duo.integer(entry.cell, Ground.SIDE * Ground.SIDE):
				return false
			if entry.fact == OBSERVED:
				if location(entry.region, int(entry.cell)) == Vector3.INF:
					return false
			elif entry.fact != PLAYS[actor] or entry.region != "" or entry.cell != 0:
				return false
			previous = int(entry.seq)
			seen[previous] = true
	return true

# The caller has already checked the physical result and deduplicated its ticket.
func completed_play(play: Dictionary, now: float) -> void:
	if play.result == "completed" and play.origin == "player" and PLAYS.get(play.actor) == play.fact:
		_append(play.actor, play.fact, "", 0, now)

func observed(actor: String, trip: Dictionary, now: float) -> void:
	if not PLAYS.has(actor) or trip.passeio <= last_trip.get(actor, 0) \
			or location(trip.regiao, trip.ponto) != trip.point:
		return
	last_trip[actor] = trip.passeio
	_append(actor, OBSERVED, trip.regiao, trip.ponto, now)

func _append(actor: String, fact: String, region: String, cell: int, now: float) -> void:
	if generation >= Duo.LIMIT:
		return
	var entries: Array = history[actor]
	if entries.size() == CAPACITY:
		ready_at.erase(int(entries.pop_front().seq))
	var seq := generation + 1
	entries.append({"seq": seq, "actor": actor, "fact": fact, "region": region, "cell": cell, "recalled": false})
	ready_at[seq] = now + DELAY
	_commit()

func candidate(actor: String, now: float) -> Dictionary:
	var entries: Array = history[actor]
	var wanted: String = PLAYS.princess if actor == "princess" else OBSERVED
	for i in range(entries.size() - 1, -1, -1):
		var entry: Dictionary = entries[i]
		if entry.fact == wanted and not entry.recalled and now >= ready_at.get(int(entry.seq), DELAY):
			return entry
	return {}

func mark_recalled(entry: Dictionary) -> void:
	# Older instances of this same detail need no further announcement.
	for other: Dictionary in history[entry.actor]:
		if other.seq <= entry.seq and other.fact == entry.fact and other.region == entry.region:
			other.recalled = true
	if entry.actor == "princess":
		next_line = 1 - next_line
	_commit()

func _commit() -> void:
	if generation >= Duo.LIMIT:
		writable = false
		return
	generation += 1
	if writable:
		var err := write_local({envelope: {"version": 1, "generation": generation,
			"history": history, "next_line": next_line}})
		writable = err == OK
		status = "salvo" if writable else error_string(err)

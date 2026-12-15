extends "res://pilot/memory/storage.gd"

const KEY := "acacia_favo"
const LIMIT := 1000
var familiaridade := 0
var confianca := 0
var afinidade := 0
var generation := 0
var last_serial := 0
# Local to this game instance and independent of the simulation RNG.
var run_id := Crypto.new().generate_random_bytes(16).hex_encode()
var can_write := false
var status := "sessão"

func _init(folder: String) -> void:
	super(folder)
	envelope = "pair_relationship"

func load_profile(allow_write: bool) -> void:
	var owner := allow_write and acquire()
	var chosen := choose(scan())
	can_write = owner and chosen.writable
	status = chosen.source if owner else "somente leitura"
	if chosen.has("doc"):
		var doc: Dictionary = chosen.doc[envelope]
		generation = int(doc.generation)
		familiaridade = int(doc.familiaridade)
		confianca = int(doc.confianca)
		afinidade = int(doc.afinidade)

func valid_document(doc: Variant) -> bool:
	if not doc is Dictionary or doc.size() != 1 or not doc.get(envelope) is Dictionary:
		return false
	var data: Dictionary = doc[envelope]
	if data.size() != 6 or not Duo.integer(data.get("version"), 1) or data.version != 1 \
			or data.get("pair") != KEY or not Duo.integer(data.get("generation"), Duo.LIMIT):
		return false
	for field: String in ["familiaridade", "confianca", "afinidade"]:
		if not Duo.integer(data.get(field), LIMIT):
			return false
	return true

func snapshot() -> Dictionary:
	return {"version": 1, "pair": KEY, "generation": generation, "familiaridade": familiaridade,
			"confianca": confianca, "afinidade": afinidade}

func record_shared(event: Dictionary, partner: StringName) -> bool:
	var actor: StringName = event.get("actor", &"")
	if event.get("id") != "company" or event.get("outcome") != "completed" \
			or not ([actor, partner] in [[&"princess", &"pet"], [&"pet", &"princess"]]):
		return false
	# Provenance travels with the causally emitted terminal, not the receiver.
	if run_id.length() != 32 or event.get("bond_run", "") != run_id:
		return false
	var serial: int = event.get("serial", 0)
	if serial <= last_serial:
		return false
	last_serial = serial
	if familiaridade == LIMIT and confianca == LIMIT and afinidade == LIMIT:
		return false
	familiaridade = mini(LIMIT, familiaridade + 40)
	confianca = mini(LIMIT, confianca + 25)
	afinidade = mini(LIMIT, afinidade + 18)
	return true

# Changes preference only among offers that passed all existing activity gates.
func affinity_bonus() -> float:
	return 0.06 * (0.20 * familiaridade + 0.35 * confianca + 0.45 * afinidade) / LIMIT

func persist() -> void:
	if not can_write:
		return
	if generation >= Duo.LIMIT:
		can_write = false
		status = "limite"
		return
	var data := snapshot()
	data.generation += 1
	var err := write_local({envelope: data})
	if err == OK:
		generation += 1
		status = "salvo"
	else:
		can_write = false
		status = error_string(err)


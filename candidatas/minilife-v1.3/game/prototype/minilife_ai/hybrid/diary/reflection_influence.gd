extends RefCounted

const TTL_MSEC := 45000
const BONUS := 0.025
const ACTORS := [&"princess", &"pet"]
const ACTIVITIES := ["ball", "puddle", "flowers", "company", "ring"]
const POSITIVE_FOCUS := ["episodio", "preferencia", "lembranca"]

var signals: Dictionary = {}
var last_serial: Dictionary = {}

func accept(actor: StringName, fact: Dictionary, reflection: Dictionary, now: int) -> Dictionary:
	if actor not in ACTORS or String(fact.get("actor", "")) != String(actor):
		return {}
	var activity := String(fact.get("id", ""))
	var serial := int(fact.get("serial", 0))
	if activity not in ACTIVITIES or serial <= 0 or reflection.size() != 2:
		return {}
	var lens: Variant = reflection.get("olhar")
	var focus: Variant = reflection.get("foco")
	if lens not in ["apreco", "curiosidade"] or focus not in POSITIVE_FOCUS:
		return {}
	if fact.get("preferencia") == "menor" or fact.get("cansaco") == "alto":
		return {}
	if focus == "preferencia" and fact.get("preferencia") != "habitual":
		return {}
	if focus == "lembranca" and fact.get("lembranca") != "outro_episodio_confirmado":
		return {}
	if int(last_serial.get(actor, 0)) >= serial:
		return {}
	var data := {"actor": actor, "activity": activity, "serial": serial, "amount": BONUS,
		"expires_at_ms": now + TTL_MSEC, "status": "admitted", "origin": "validated_local"}
	signals[actor] = data
	last_serial[actor] = serial
	return data.duplicate()

func take(actor: StringName, eligible: Array[String], rest_required: bool, now: int) -> Dictionary:
	if not signals.has(actor):
		return {}
	var data: Dictionary = signals[actor]
	if now >= int(data.expires_at_ms):
		signals.erase(actor)
		data["status"] = "expired"
		return data
	if rest_required or String(data.activity) not in eligible:
		return {}
	signals.erase(actor)
	data["status"] = "consumed"
	return data

static func overlay(base: Dictionary, signal_data: Dictionary) -> Dictionary:
	if signal_data.get("status") != "consumed":
		return base
	var result := base.duplicate()
	var activity := String(signal_data.activity)
	result[activity] = float(result.get(activity, 0.0)) + BONUS
	return result

static func observed(before: float, actual: float) -> float:
	return maxf(0.0, actual - clampf(before, -0.05, 0.05))


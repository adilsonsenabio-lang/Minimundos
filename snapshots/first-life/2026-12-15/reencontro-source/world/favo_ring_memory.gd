extends RefCounted
## One remembered shared play, in RAM. Never seeds itself from its own revisits.
const MIN_AGE := 12.0
const MAX_AGE := 180.0
const BONUS := 0.045
const MAX_FATIGUE := 0.50
var serial := 0
var remembered_at := 0.0
var used := 0

func record(event: Dictionary, now: float) -> void:
	if event.get("actor") == &"pet" and event.get("id") == "ring" \
			and event.get("origin") == "player" and event.get("outcome") == "completed" \
			and int(event.get("request_id", 0)) > 0 and int(event.get("serial", 0)) > serial:
		serial = int(event.serial)
		remembered_at = now

func eligible(now: float, fatigue: float) -> bool:
	var age := now - remembered_at
	return serial > used and age >= MIN_AGE and age <= MAX_AGE and fatigue < MAX_FATIGUE

func pick(baseline: String, scores: Dictionary) -> bool:
	if baseline in ["", "rest"] or not scores.has("ring") or not scores.has(baseline):
		return false
	if baseline == "ring":
		return true
	return float(scores["ring"].total) + BONUS > float(scores[baseline].total)

func consume() -> void:
	used = serial


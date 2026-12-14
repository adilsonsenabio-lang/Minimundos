extends RefCounted
## Porta de apresentação restrita do Expression Engine P0. Sem chamadas à MiniLife.
const SESSION := "first-life-expression-demo"
const MIN_GAP := 2200
const REPEAT_WINDOW := 12000
const REMEMBER := 64
const ACTIVITIES := ["bola", "poca", "flores"]
var _actors := {}
var _id := RegEx.create_from_string("^[A-Za-z0-9_-]{1,80}$")

func submit(e: Dictionary, now: int) -> Dictionary:
	var actor = e.get("actor")
	var event_id = e.get("eventId")
	var activity = e.get("activity")
	if actor not in ["acacia", "favo"] or e.get("sessionId") != SESSION or not _true(e, "confirmed") or not event_id is String or not _id.search(event_id) or activity not in ACTIVITIES or now < 0 or not _true(e, "synthetic"):
		return _deny("input")
	var kind: String
	var priority: int
	var mood: String
	match e.get("kind"):
		"interest":
			if _true(e, "tired"):
				return _deny("unverified")
			kind = "interest"
			priority = 1
			mood = "curioso"
		"invite":
			if e.get("outcome") != "refused" or e.get("reason") not in ["other_activity", "no_interest", "rest"]:
				return _deny("unverified")
			kind = {"rest": "tired", "other_activity": "other", "no_interest": "uninterested"}[e.reason]
			if kind == "other":
				if e.get("otherActivity") not in ACTIVITIES or activity == e.otherActivity:
					return _deny("unverified")
				activity = e.otherActivity
			priority = 4 if kind == "tired" else 3
			mood = "cansado" if kind == "tired" else "desinteressado"
		"completion":
			# Uma conclusão não implica experiência positiva: exige atestado explícito.
			if not _true(e, "positive"):
				return _deny("unverified")
			kind = "completed"
			priority = 3
			mood = "satisfeito"
		_:
			return _deny("unverified")
	if not _actors.has(actor):
		_actors[actor] = {"clock": -1, "visible": {}, "seen": [], "phrases": {}}
	var st: Dictionary = _actors[actor]
	if now < st.clock: return _deny("clock")
	st.clock = now
	if event_id in st.seen: return _deny("duplicate")
	if st.seen.size() >= REMEMBER: st.seen.pop_front()
	st.seen.append(event_id)
	for key in st.phrases.keys():
		if now - st.phrases[key] >= REPEAT_WINDOW: st.phrases.erase(key)
	var key := kind + "/" + ("any" if kind in ["tired", "uninterested"] else String(activity))
	if st.phrases.has(key): return _deny("repeat")
	if not st.visible.is_empty() and now - st.visible.at < MIN_GAP and (priority <= st.visible.priority or now - st.visible.at < 650):
		return _deny("frequency")
	var result := {"actor": actor, "kind": kind, "mood": mood, "activity": activity, "priority": priority, "at": now}
	st.visible = result.duplicate()
	st.phrases[key] = now
	return {"shown": true, "expression": result}

func _true(e: Dictionary, key: String) -> bool:
	return typeof(e.get(key)) == TYPE_BOOL and e[key]

func _deny(reason: String) -> Dictionary:
	return {"shown": false, "reason": reason}

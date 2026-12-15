extends "res://world/p31_reflection.gd"

var stamps := {}
var diagnostics: Array[Dictionary] = []

func trace_outcome(ticket: Variant, reason: String) -> void:
	diagnostics.append({"ticket":ticket,"reason":reason,"us":Time.get_ticks_usec()})

func mark(name: String, data: Dictionary = {}) -> void:
	var us := Time.get_ticks_usec()
	stamps[name] = us
	print("P327_MARK ", JSON.stringify({"name":name,"us":us,"data":data}))

func request(facts: Dictionary, binding: Dictionary, now: int, cancel_transport: Callable = Callable(), simulate: bool = true) -> bool:
	var cancel_hook := cancel_transport
	if cancel_transport.is_valid():
		cancel_hook = func() -> void:
			mark("invalidated_before_cancel", {"pending":pending.size(),"queued":queued.size(),"preview":preview.size()})
			mark("cancel_enter")
			cancel_transport.call()
			mark("cancel_return")
	var accepted_now := super.request(facts,binding,now,cancel_hook,simulate)
	if accepted_now:
		mark("request_admitted" if cancel_transport.is_valid() else "fixture_ticket_admitted", {"ticket":serial,"ms":now})
	return accepted_now

func watchdog(binding: Dictionary, now: int) -> bool:
	if not pending.is_empty() and now >= int(pending.started) + DEADLINE_MS:
		mark("deadline",{"elapsed_ms":now-int(pending.started),"ms":now})
	return super.watchdog(binding,now)

func receive(token: Dictionary, raw: String, binding: Dictionary, current: Dictionary, now: int) -> bool:
	mark("reply_seen",{"ticket":token.get("ticket")})
	var accepted_now := super.receive(token,raw,binding,current,now)
	mark("reply_validated",{"accepted":accepted_now,"status":status})
	return accepted_now

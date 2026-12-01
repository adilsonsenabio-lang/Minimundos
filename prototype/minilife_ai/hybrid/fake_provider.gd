extends "res://hybrid/reflection_provider.gd"

var delay: float = 0.05
var status: int = 200
var payload: String = ""
var requests: int = 0
var ticket: int = 0
var elapsed: float = 0.0
var last_facts: Dictionary = {}


func request(id: int, facts: Dictionary) -> void:
	requests += 1
	ticket = id
	elapsed = 0.0
	last_facts = facts.duplicate(true)


func advance(seconds: float) -> void:
	if ticket == 0:
		return
	elapsed += seconds
	if elapsed >= delay:
		var completed := ticket
		ticket = 0
		finished.emit(completed, status, payload)


func cancel() -> void:
	ticket = 0

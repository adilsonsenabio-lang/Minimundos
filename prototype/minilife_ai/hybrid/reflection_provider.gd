extends RefCounted

signal finished(ticket: int, status: int, payload: String)


func request(ticket: int, _facts: Dictionary) -> void:
	finished.emit(ticket, 503, "")


func advance(_seconds: float) -> void:
	pass


func cancel() -> void:
	pass

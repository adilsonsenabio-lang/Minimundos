extends RefCounted

const RADIUS := 6.0
const SIGHT := 8.0

var position: Vector2
var paused: bool
var needs: Dictionary
var affinities: Dictionary
var positions: Dictionary = {}
var open_routes: Dictionary = {}
var visit_radius: float


func _init(actor: Vector2, is_paused: bool, places: Dictionary, blocked: Dictionary,
		drives: Dictionary, traits: Dictionary, radius := RADIUS) -> void:
	position = actor
	paused = is_paused
	visit_radius = radius
	needs = drives.duplicate()
	affinities = traits.duplicate()
	for id: String in places:
		var point: Vector2 = places[id]
		if point.is_finite() and actor.distance_to(point) <= SIGHT:
			positions[id] = point
			open_routes[id] = not blocked.get(id, false)


func can_visit(id: String) -> bool:
	if paused or not position.is_finite() or position.length() > visit_radius:
		return false
	if not positions.has(id) or not open_routes[id]:
		return false
	var goal: Vector2 = positions[id]
	# O disco é convexo. Uma rota aberta liga seus dois extremos por um segmento.
	return goal.length() <= visit_radius

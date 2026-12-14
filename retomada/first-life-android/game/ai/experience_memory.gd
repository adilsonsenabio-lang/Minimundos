extends RefCounted

# Um registro agregado por lugar conhecido. A idade conta outras conclusões,
# nunca segundos. Depois de quatro, a lembrança deixa de afetar a novidade.
const HORIZON := 4
var ages: Dictionary = {}


func completed(id: String) -> void:
	for other: String in ages.keys():
		ages[other] += 1
		if ages[other] >= HORIZON:
			ages.erase(other)
	ages[id] = 0


func novelty(id: String) -> float:
	return float(ages.get(id, HORIZON)) / HORIZON

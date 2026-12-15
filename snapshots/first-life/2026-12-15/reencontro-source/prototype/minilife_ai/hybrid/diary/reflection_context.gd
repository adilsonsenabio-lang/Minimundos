extends RefCounted

const FOCUS := ["episodio", "preferencia", "estado", "lembranca"]
const LENSES := ["curiosidade", "apreco", "calma"]
const WORDS := {"ball":"brinquei com a bola", "puddle":"observei a poça", "flowers":"visitei as flores", "rest":"descansei", "company":"passeei em companhia", "ring":"brinquei de argola"}
const THEMES := {"ball":"a bola", "puddle":"a poça", "flowers":"as flores", "rest":"o descanso", "company":"o passeio", "ring":"a argola"}
const MOODS := ["Alegria", "Curiosidade", "Encanto", "Aconchego", "Tranquilidade"]

static func snapshot(life: Node, actor: Node, event: Dictionary, previous: Dictionary, at_completion: bool) -> Dictionary:
	var id := StringName(actor.actor_id)
	var activity := String(event.id)
	var affinity := 0.0
	match activity:
		"ball", "puddle": affinity = life.environment_affinity(activity, actor) - 0.60
		"ring": affinity = life.ring_memory(id) + life.ring_tendency(id)
		"flowers": affinity = life.flower_memory(id)
		"company": affinity = life.company_tendency(id)
	var pref := "habitual" if affinity >= 0.02 else "moderada"
	if affinity < -0.015:
		pref = "menor"
	var native_age: int = int(actor.brain.memory.ages.get(activity, -1))
	var memory_source := "outro_episodio_confirmado" if (previous.get("id") == activity and int(previous.get("serial", 0)) < event.serial) or native_age > 0 else "sem_lembranca_confirmada"
	var mood := String(event.get("emocao", event.get("emotion", "")))
	if at_completion:
		var em: Dictionary = life.emotions[id].snapshot()
		var em_event: Dictionary = em.get("event", {})
		mood = String(em.get("emotion", "")) if em_event.get("serial", 0) == event.serial else ""
	return {"id": activity, "serial": int(event.serial), "actor": String(id), "origem": String(event.get("origem", event.get("origin", ""))),
		"traco": "companhia" if life.company_tendency(id) > life.ring_tendency(id) else ("brincadeira" if life.ring_tendency(id) > life.company_tendency(id) else "equilibrado"),
		"preferencia": str(event.get("preferencia",pref)) if not at_completion else pref,
		"emocao": mood if mood in MOODS else "nao_registrada",
		"cansaco": "alto" if actor.brain.fatigue >= 0.58 else ("medio" if actor.brain.fatigue >= 0.33 else "baixo"),
		"curiosidade": "alta" if actor.brain.curiosity >= 0.67 else ("baixa" if actor.brain.curiosity < 0.30 else "moderada"),
		"lembranca": str(event.get("lembranca",memory_source)) if not at_completion else memory_source}

static func permitted(f: Dictionary) -> Array[String]:
	var values: Array[String] = ["episodio"]
	if f.preferencia in ["habitual", "menor"]:
		values.append("preferencia")
	if f.cansaco == "alto" or f.curiosidade == "alta":
		values.append("estado")
	if f.lembranca == "outro_episodio_confirmado":
		values.append("lembranca")
	return values

static func fallback(f: Dictionary) -> Dictionary:
	var allowed := permitted(f)
	var focus := "episodio"
	for key: String in ["estado","preferencia","lembranca"]:
		if key in allowed:
			focus = key
			break
	return {"olhar": "calma" if f.cansaco == "alto" or f.emocao == "Tranquilidade" else ("apreco" if f.traco == "companhia" else "curiosidade"), "foco": focus}

static func render(f: Dictionary, choice: Dictionary) -> String:
	var focus: String = choice.get("foco", "episodio")
	var lens: String = choice.get("olhar", "curiosidade")
	if not focus in permitted(f) or not lens in LENSES:
		return ""
	# The model chooses an interpretation. All event facts and personal details below are native.
	var companion: bool = f.traco == "companhia"
	var playful: bool = f.traco == "brincadeira"
	var fact := String(WORDS[f.id])
	if focus == "preferencia":
		if f.preferencia == "habitual":
			return "Quando %s, lembrei por que gosto dessa atividade." % fact if companion else ("Hoje %s. Essa é das minhas preferidas!" % fact if playful else "Hoje %s, uma atividade de que já gostava." % fact)
		return "Hoje %s. Não costuma ser a minha primeira escolha." % fact if companion else "%s. Costumo me interessar mais por outras coisas." % (fact.left(1).to_upper() + fact.substr(1))
	if focus == "estado":
		if f.cansaco == "alto":
			return "Lembrei de quando %s. Agora, meu corpo pede uma pausa." % fact if companion else "%s. Ufa, agora tô cansado." % (fact.left(1).to_upper() + fact.substr(1))
		return "Fiquei pensando no que reparei quando %s. Agora estou com muita curiosidade." % fact if companion else "%s. Agora fiquei curioso!" % (fact.left(1).to_upper() + fact.substr(1))
	if focus == "lembranca":
		return "Quando %s, lembrei que já tinha vivido algo parecido." % fact if companion else "Hoje %s outra vez. Essa eu já conhecia!" % fact
	if companion:
		var voices := {"curiosidade":"O que será que vou notar de diferente outra vez?", "apreco":"Gosto de lembrar dos detalhes desse momento.", "calma":"Quero guardar esse momento com calma."}
		return "Fiquei pensando em quando %s. %s" % [fact, voices[lens]]
	var voices := {"curiosidade":"Opa, fiquei pensando nisso!", "apreco":"Essa foi boa!", "calma":"Foi bom lembrar disso sem pressa."}
	if not playful:
		return "Lembrei de quando %s." % fact
	return "Hoje %s. %s" % [fact, voices[lens]]



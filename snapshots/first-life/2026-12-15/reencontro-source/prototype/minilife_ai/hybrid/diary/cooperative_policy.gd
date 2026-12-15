extends RefCounted

const Contract := preload("res://prototype/minilife_ai/hybrid/diary/cloud_memory_contract.gd")
const Traits := preload("res://prototype/minilife_ai/hybrid/diary/reflection_context.gd")
const ATTITUDES := {
	"curiosidade": ["Quero observar melhor da próxima vez.", "Da próxima vez quero ver o que muda!"],
	"apreco": ["Quero guardar esse detalhe.", "Gostei de lembrar disso!"],
	"calma": ["Vou guardar essa lembrança com calma.", "Foi bom lembrar sem pressa."],
}
const FEELINGS := {
	"Alegria":"alegria", "Curiosidade":"curiosidade", "Encanto":"encanto",
	"Aconchego":"aconchego", "Tranquilidade":"tranquilidade",
}

static func compose(event: Dictionary, local_choice: Dictionary, online: Dictionary, eligible: Array) -> Dictionary:
	var framing := Traits.fallback(event)
	var has_local: bool = local_choice.get("olhar") in Traits.LENSES
	if has_local:
		framing.olhar = local_choice.olhar
	# A valid null is also a cloud contribution: the model chose not to recall.
	var has_online: bool = online.has("memory_id") and online.get("provider","") != "" and online.get("model","") != ""
	var memory: Dictionary = {}
	if has_online and online.memory_id != null:
		for entry in eligible:
			if entry.get("id","") == online.memory_id:
				memory = entry
				break
		if memory.is_empty():
			has_online = false
	if not memory.is_empty() and "lembranca" in Traits.permitted(event):
		framing.foco = "lembranca"
	var phrase := Traits.render(event, framing)
	if not memory.is_empty() and FEELINGS.has(memory.get("mood")) and framing.foco == "lembranca":
		phrase += " Da outra vez, o que ficou foi uma sensação de %s." % FEELINGS[memory.mood]
	# Local selects only the tone here. All spoken text is local authored content.
	if has_local and framing.foco != "episodio":
		phrase += " " + ATTITUDES[framing.olhar][0 if event.actor == "princess" else 1]
	return {"text":phrase,"local":has_local,"cloud":has_online,
		"provider": online.get("provider","") if has_online else "",
		"model": online.get("model","") if has_online else ""}

## Read-only comparison. A valid null is distinct from failure, and agreement is not quality.
static func compare_memory(offer: Dictionary, online: Dictionary, accepted: bool, attempted: bool) -> Dictionary:
	var ids := PackedStringArray()
	for row in offer.get("memorias", []):
		ids.append(String(row.id))
	if ids.is_empty():
		return {}
	var baseline := Contract.native_baseline(offer)
	var native_id: Variant = null if baseline.is_empty() else baseline
	var online_id: Variant = online.get("memory_id") if accepted else null
	return {"eligible_ids":ids,"native_id":native_id,"online_id":online_id,
		"status":("igual" if native_id == online_id else "diferente") if accepted else ("sem resposta válida" if attempted else "não consultada")}

## Replay captured choices with the same inputs. No network or score updates here.
static func replay(event: Dictionary, local_choice: Dictionary, online: Dictionary, offer: Dictionary) -> Dictionary:
	var eligible: Array = offer.get("memorias", [])
	var native: Dictionary = compose(event, {}, {}, eligible)
	var only_local: Dictionary = compose(event, local_choice, {}, eligible)
	var only_online: Dictionary = compose(event, {}, online, eligible)
	var both: Dictionary = compose(event, local_choice, online, eligible)
	return {"native":native.text,"local":only_local.text,"online":only_online.text,"both":both.text,
		"local_visible":both.local and both.text != only_online.text,
		"recall_visible":both.cloud and online.get("memory_id") != null and both.text != only_local.text}

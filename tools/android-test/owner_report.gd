extends RefCounted

const REPOSITORY := "adilsonsenabio-lang/Minimundos"
const DESTINATION := "https://github.com/adilsonsenabio-lang/Minimundos/issues/10"
const CHECKS: Array[String] = [
	"Órbita com um dedo", "Pinça para zoom", "Pan com dois dedos",
	"Recentralizar", "Transições entre gestos", "Orientação", "Estabilidade",
]
const RESULTS: Array[String] = ["Não testado", "Aprovado", "Falhou"]


static func sanitize_note(raw: String) -> String:
	var note := raw.strip_edges()
	var allowed := RegEx.new()
	allowed.compile("^[A-Za-zÀ-ÖØ-öø-ÿ0-9 .,;!?()\n-]{0,240}$")
	var identifier := RegEx.new()
	identifier.compile("(?i)[a-z0-9]{24,}|(?:gh[pousr]_|github_pat_)")
	if allowed.search(note) == null or identifier.search(note) != null:
		return ""
	return note


static func render(
	metadata: Dictionary, test_id: String, seconds: int, results: Array[int], note: String
) -> String:
	var sha_pattern := RegEx.new()
	sha_pattern.compile("^[0-9a-f]{40}$")
	var base_sha: String = str(metadata.get("base_sha", ""))
	var revision_sha: String = str(metadata.get("revision_sha", ""))
	var build: String = str(metadata.get("build", ""))
	if sha_pattern.search(base_sha) == null or sha_pattern.search(revision_sha) == null \
			or build != "0.1.0-test (1)" or results.size() != CHECKS.size():
		return ""
	var report := "[OWNER_TEST]\nRepo: %s | Issue #10 | PR #11 | Preparação #16\n" % REPOSITORY
	report += "Base M1: %s\nRevisão da build: %s\nBuild instalada: %s\n" % [
		base_sha, revision_sha, build,
	]
	report += "ID: %s\nTempo desde a abertura: %d s\n" % [test_id, seconds]
	for index: int in range(CHECKS.size()):
		var result: int = results[index]
		if result < 0 or result >= RESULTS.size():
			return ""
		report += "- %s: %s\n" % [CHECKS[index], RESULTS[result]]
	var safe_note := sanitize_note(note)
	if not safe_note.is_empty():
		report += "Observação do proprietário: %s\n" % safe_note.replace("\n", " ")
	return report

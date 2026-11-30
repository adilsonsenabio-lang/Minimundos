extends SceneTree

const Report = preload("res://owner_report.gd")

var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://owner_build.json"))
	var results: Array[int] = [1, 2, 0, 0, 0, 0, 0]
	var report := Report.render(metadata, "sessao-sintetica", 42, results, "Pinça com atraso.")
	_check(report.begins_with("[OWNER_TEST]"), "Marcador")
	_check(report.contains("Issue #10 | PR #11 | Preparação #16"), "Vínculos")
	_check(report.contains(metadata.revision_sha) and report.contains(metadata.base_sha), "SHAs")
	_check(report.contains("Órbita com um dedo: Aprovado"), "Resultado informado")
	_check(report.contains("Pinça para zoom: Falhou"), "Falha informada")
	_check(report.contains("Estabilidade: Não testado"), "Sem aprovação inferida")
	_check(report.contains("42 s") and report.contains("Pinça com atraso."), "Tempo e nota")
	for private_note: String in ["pessoa@example.com", "C:/Users/test", "https://example.com",
			"abcdefghijklmnopqrstuvwxyz0123456789", "x".repeat(241)]:
		_check(Report.sanitize_note(private_note).is_empty(), "Rejeição de formato privado")
	_check(Report.DESTINATION == "https://github.com/adilsonsenabio-lang/Minimundos/issues/10",
		"Destino fixo")

	var panel := root.get_node("OwnerTest")
	panel._confirm()
	_check(not panel.pending_report.is_empty() and panel.preview.visible,
		"Primeira confirmação gera apenas prévia")
	var first_id: String = panel.test_id
	panel._reset_preview()
	_check(panel.pending_report.is_empty() and not panel.preview.visible, "Cancelar prévia")
	panel._confirm()
	_check(panel.pending_report.contains(first_id), "ID estável para nova tentativa")
	panel._save_preview()
	var local: String = FileAccess.get_file_as_string(panel.SAVED_REPORT)
	_check(local == panel.pending_report, "Salvar offline")
	panel._reset_preview()
	panel._load_saved_report()
	_check(panel.pending_report == local, "Recuperar sem comunicação externa")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(panel.SAVED_REPORT))

	metadata.revision_sha = "inválido"
	_check(Report.render(metadata, "sessao-sintetica", 42, results, "").is_empty(), "SHA inválido")
	if failures == 0:
		print("Android teste privado: relatório, prévia, cancelamento e armazenamento verificados.")
	quit(0 if failures == 0 else 1)


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("Falhou: ", description)

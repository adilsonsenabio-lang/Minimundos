extends CanvasLayer

const Report = preload("res://owner_report.gd")
const SAVED_REPORT := "user://owner_test_report.txt"

var started_ms: int = Time.get_ticks_msec()
var test_id: String = Crypto.new().generate_random_bytes(12).hex_encode()
var metadata: Dictionary = {}
var dialog: ConfirmationDialog
var form: VBoxContainer
var selections: Array[OptionButton] = []
var note: TextEdit
var preview: TextEdit
var status: Label
var save_button: Button
var pending_report: String


func _ready() -> void:
	layer = 10
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://owner_build.json"))
	if parsed is Dictionary:
		metadata = parsed
	var entry := Button.new()
	entry.position = Vector2(12, 12)
	entry.custom_minimum_size = Vector2(145, 48)
	entry.text = "Teste do proprietário"
	entry.pressed.connect(_show_form)
	add_child(entry)

	dialog = ConfirmationDialog.new()
	dialog.title = "Avaliação privada — proprietário"
	dialog.ok_button_text = "Preparar prévia"
	dialog.cancel_button_text = "Fechar"
	dialog.dialog_hide_on_ok = false
	dialog.confirmed.connect(_confirm)
	dialog.canceled.connect(_reset_preview)
	add_child(dialog)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 285)
	dialog.add_child(scroll)
	form = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(form)

	var build_label := Label.new()
	build_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build_label.text = "Build %s\nBase: %s\nRevisão: %s" % [
		metadata.get("build", "?"), metadata.get("base_sha", "?"),
		metadata.get("revision_sha", "?"),
	]
	form.add_child(build_label)

	for check: String in Report.CHECKS:
		var label := Label.new()
		label.text = check
		form.add_child(label)
		var options := OptionButton.new()
		for result: String in Report.RESULTS:
			options.add_item(result)
		options.select(0)
		form.add_child(options)
		selections.append(options)

	note = TextEdit.new()
	note.custom_minimum_size.y = 65
	note.placeholder_text = "Observação opcional. Sem informações pessoais."
	form.add_child(note)

	var saved := Button.new()
	saved.text = "Recuperar último relatório local"
	saved.pressed.connect(_load_saved_report)
	form.add_child(saved)

	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(status)

	preview = TextEdit.new()
	preview.editable = false
	preview.custom_minimum_size.y = 180
	preview.hide()
	form.add_child(preview)

	save_button = Button.new()
	save_button.text = "Salvar relatório neste aparelho"
	save_button.pressed.connect(_save_preview)
	save_button.hide()
	form.add_child(save_button)


func _show_form() -> void:
	_reset_preview()
	dialog.popup_centered(Vector2i(325, 340))


func _reset_preview() -> void:
	pending_report = ""
	preview.hide()
	save_button.hide()
	status.text = ""
	dialog.ok_button_text = "Preparar prévia"


func _confirm() -> void:
	if not pending_report.is_empty():
		_copy_and_open()
		return
	var cleaned := Report.sanitize_note(note.text)
	if not note.text.strip_edges().is_empty() and cleaned.is_empty():
		status.text = "Use até 240 caracteres de texto simples, sem links, e-mails ou caminhos."
		return
	var results: Array[int] = []
	for options: OptionButton in selections:
		results.append(options.selected)
	var elapsed := int((Time.get_ticks_msec() - started_ms) / 1000.0)
	var report := Report.render(metadata, test_id, elapsed, results, cleaned)
	if report.is_empty():
		status.text = "Identificação da build ou resultados inválidos."
		return
	_show_preview(report)


func _show_preview(report: String) -> void:
	pending_report = report
	preview.text = report
	preview.show()
	save_button.show()
	status.text = "Confira a prévia. Ao confirmar, o texto será copiado e a Issue #10 aberta. Você publica no GitHub."
	dialog.ok_button_text = "Copiar e abrir Issue #10"
	preview.grab_focus()
	var scroll := form.get_parent() as ScrollContainer
	scroll.ensure_control_visible.call_deferred(preview)


func _load_saved_report() -> void:
	var report := FileAccess.get_file_as_string(SAVED_REPORT)
	if report.begins_with("[OWNER_TEST]\nRepo: " + Report.REPOSITORY + " | Issue #10"):
		_show_preview(report)
	else:
		status.text = "Ainda não há relatório salvo."


func _save_preview() -> void:
	status.text = "Cópia local salva." if _store_preview() else "Falha ao salvar cópia local."


func _store_preview() -> bool:
	var file := FileAccess.open(SAVED_REPORT, FileAccess.WRITE)
	if file != null:
		file.store_string(pending_report)
		file.close()
	return file != null


func _copy_and_open() -> void:
	var saved := _store_preview()
	DisplayServer.clipboard_set(pending_report)
	var result := OS.shell_open(Report.DESTINATION)
	var saved_message := "Cópia local salva." if saved else "Falha ao salvar cópia local."
	status.text = saved_message + (" Cole e publique no GitHub." if result == OK
		else " Navegador indisponível. Tente novamente quando estiver online.")

extends CanvasLayer
const Badge = preload("res://expression_bridge/badge.gd")
const EngineP0 = preload("res://expression_bridge/engine.gd")
const EFFECTS := {"aguas":"Lago e queda superior", "veu":"Véu da queda externa", "petalas":"Pétalas", "vento":"Vento", "luz":"Luz diurna"}
const KINDS := ["Interesse", "Recusa", "Satisfação"]
var engine = EngineP0.new()
var tester: VBoxContainer
var actors := {}
var badges := {}
var end_at := {}
var serial := 0
var actor_control: OptionButton
var kind_control: OptionButton
var tip: Label
var effect_buttons := {}

func _ready() -> void:
	var island := $"../Island"
	actors = {"acacia": island.get_node("MiniLife/Acacia"), "favo": island.get_node("MiniLife/Favo")}
	for id in actors:
		var b = Badge.new()
		add_child(b)
		badges[id] = b
	set_physics_process(false)
	var corner := VBoxContainer.new()
	add_child(corner)
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.offset_right = -22.0
	corner.offset_bottom = -16.0
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var button := Button.new()
	button.text = "Painel de teste"
	button.custom_minimum_size = Vector2(156, 52)
	button.focus_mode = Control.FOCUS_NONE
	corner.add_child(button)
	var pane := PanelContainer.new()
	pane.visible = false
	corner.add_child(pane)
	corner.move_child(pane, 0)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#203b3a")
	surface.set_corner_radius_all(12)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		surface.set_content_margin(side, 10)
	pane.add_theme_stylebox_override("panel", surface)
	tester = VBoxContainer.new()
	tester.add_theme_constant_override("separation", 5)
	pane.add_child(tester)
	var title := Label.new()
	title.text = "FIRST LIFE · TESTE OFFLINE"
	tester.add_child(title)
	var switches := GridContainer.new()
	switches.columns = 2
	tester.add_child(switches)
	var preview := island.get_node("VisualPreviewV1")
	for k in EFFECTS:
		var toggle := CheckButton.new()
		toggle.text = EFFECTS[k]
		toggle.button_pressed = bool(preview.get(k))
		toggle.custom_minimum_size.y = 42
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.toggled.connect(func(on: bool) -> void: preview.set(k, on))
		switches.add_child(toggle)
		effect_buttons[k] = toggle
	var descriptor := Label.new()
	descriptor.text = "Expressões simuladas · sem Qwen"
	tester.add_child(descriptor)
	var picks := HBoxContainer.new()
	tester.add_child(picks)
	actor_control = OptionButton.new()
	for s in ["Acácia", "Favo"]: actor_control.add_item(s)
	picks.add_child(actor_control)
	kind_control = OptionButton.new()
	for s in KINDS: kind_control.add_item(s)
	picks.add_child(kind_control)
	var play := Button.new()
	play.text = "Mostrar"
	play.custom_minimum_size.y = 48
	play.focus_mode = Control.FOCUS_NONE
	picks.add_child(play)
	tip = Label.new()
	tip.text = "Toque nos objetos. Arraste para girar; pinça aproxima."
	tip.add_theme_font_size_override("font_size", 14)
	tester.add_child(tip)
	button.pressed.connect(func() -> void: pane.visible = not pane.visible)
	play.pressed.connect(func() -> void:
		if fire_fixture(["acacia", "favo"][actor_control.selected], kind_control.selected, Time.get_ticks_msec()).shown:
			pane.hide()
		else:
			tip.text = "Aguarde um instante ou escolha outro sinal.")

func fire_fixture(actor: String, kind: int, now: int) -> Dictionary:
	if kind < 0 or kind >= KINDS.size(): return {"shown":false}
	serial += 1
	var data := {"actor":actor, "kind":["interest","invite","completion"][kind], "activity":"bola", "sessionId":EngineP0.SESSION, "eventId":"android-"+str(serial), "confirmed":true, "synthetic":true}
	if kind == 1: data.merge({"outcome":"refused", "reason":"other_activity", "otherActivity":"flores"})
	if kind == 2: data.positive = true
	var result: Dictionary = engine.submit(data, now)
	if result.shown:
		var anchor: Node3D = actors[actor]
		var height: float = anchor.get_node("CollisionShape3D").shape.height + 0.24
		badges[actor].show_reaction(result.expression.kind, anchor, height)
		end_at[actor] = now + 2000
		set_physics_process(true)
	return result

func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	for id in end_at.keys():
		if now >= end_at[id]:
			badges[id].hide()
			end_at.erase(id)
		else:
			badges[id].place_badge()
	if end_at.is_empty(): set_physics_process(false)

class_name SeaEventDialog
extends PanelContainer
## Modal choice shown when something happens at sea. Two options, or pay a
## small fee to steer clear. Resolving it finishes the trip.

var _title: Label
var _text: Label
var _a: Button
var _b: Button
var _skip: Button


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(300, 120)
	position = Vector2(90, 70)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#f5d93a")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	_title = Label.new()
	_title.add_theme_color_override("font_color", Color("#f5d93a"))
	col.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(280, 0)
	col.add_child(_text)
	_a = _button(col, 0)
	_b = _button(col, 1)
	_skip = _button(col, 2)
	GameState.sea_event_started.connect(_open)


func _button(col: VBoxContainer, option: int) -> Button:
	var b := Button.new()
	b.pressed.connect(func() -> void:
		visible = false
		GameState.modal_open = false
		GameState.resolve_sea_event(option))
	col.add_child(b)
	return b


func _open(e: SeaEventData) -> void:
	GameState.modal_open = true
	visible = true
	_title.text = e.display_name
	_text.text = e.description
	_a.text = e.option_a
	_b.text = e.option_b
	_skip.text = "Steer clear (%d coins)" % GameState.SEA_EVENT_SKIP_FEE
	_skip.disabled = GameState.gold < GameState.SEA_EVENT_SKIP_FEE
	size = Vector2(300, 120)
	_a.grab_focus()

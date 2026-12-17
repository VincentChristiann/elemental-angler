class_name PauseMenu
extends PanelContainer
## Esc menu: resume, save, new game (asks twice) and quit.

var _new_btn: Button
var _confirm_t := 0.0


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(160, 126)
	size = Vector2(160, 126)
	position = Vector2(160, 72)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	col.add_child(_button("Resume", close))
	col.add_child(_button("Save game", func() -> void:
		GameState.notice.emit("Game saved." if SaveSystem.save_game() else "Could not save!")))
	_new_btn = _button("New game", _on_new_pressed)
	col.add_child(_new_btn)
	col.add_child(_button("Save and quit", func() -> void:
		SaveSystem.save_game()
		get_tree().quit()))


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	return b


func open() -> void:
	GameState.modal_open = true
	visible = true
	_confirm_t = 0.0
	_new_btn.text = "New game"


func close() -> void:
	visible = false
	GameState.modal_open = false


func _process(delta: float) -> void:
	if _confirm_t > 0.0:
		_confirm_t -= delta
		if _confirm_t <= 0.0:
			_new_btn.text = "New game"


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_new_pressed() -> void:
	if _confirm_t <= 0.0:
		_confirm_t = 3.0
		_new_btn.text = "Really? Click again"
		return
	SaveSystem.delete_save()
	SaveSystem.loaded_player_pos = Vector2.INF
	GameState.reset()
	Inventory.reset()
	WorldState.reset()
	close()
	get_tree().reload_current_scene()

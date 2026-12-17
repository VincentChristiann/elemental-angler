class_name PauseMenu
extends PanelContainer
## Esc menu: resume, save, new game (asks twice) and quit.

var _new_btn: Button
var _confirm_t := 0.0
var _tips_btn: Button
var _music_slider: HSlider
var _sfx_slider: HSlider


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(180, 176)
	size = Vector2(180, 176)
	position = Vector2(150, 47)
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
	_tips_btn = _button("Tips: on", func() -> void:
		GameState.tutorial_step = 0 if GameState.tutorial_step < 0 else -1
		_refresh_tips())
	col.add_child(_tips_btn)
	_music_slider = _slider(col, "Music", Audio.music_volume, Audio.set_music_volume)
	_sfx_slider = _slider(col, "Sound", Audio.sfx_volume, Audio.set_sfx_volume)
	_new_btn = _button("New game", _on_new_pressed)
	col.add_child(_new_btn)
	col.add_child(_button("Save and quit", func() -> void:
		SaveSystem.save_game()
		get_tree().quit()))


func _slider(parent: Control, text: String, value: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(44, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(100, 12)
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(cb)
	row.add_child(s)
	return s


func _refresh_tips() -> void:
	_tips_btn.text = "Tips: off" if GameState.tutorial_step < 0 else "Tips: on"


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
	_refresh_tips()
	_music_slider.set_value_no_signal(Audio.music_volume)
	_sfx_slider.set_value_no_signal(Audio.sfx_volume)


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

class_name OptionsMenu
extends PanelContainer
## Options: difficulty, volumes, accessibility and key remapping (opened from the pause menu).

var _rows: VBoxContainer
var _diff_btn: Button
var _waiting: StringName = &""
var _key_buttons: Dictionary = {}


func _ready() -> void:
	visible = false
	size = Vector2(300, 246)
	position = Vector2(90, 12)
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	add_theme_stylebox_override("panel", sb)
	var root := VBoxContainer.new()
	add_child(root)
	var title := Label.new()
	title.text = "Options"
	title.add_theme_color_override("font_color", Color("#f5d93a"))
	root.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(286, 208)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 3)
	scroll.add_child(_rows)
	var hint := Label.new()
	hint.text = "Esc: back"
	hint.add_theme_font_size_override("font_size", 8)
	root.add_child(hint)
	_build()


func open() -> void:
	GameState.modal_open = true
	visible = true
	_refresh()


func close() -> void:
	_waiting = &""
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _waiting != &"" and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode != KEY_ESCAPE:
			Settings.remap(_waiting, event.physical_keycode)
		_waiting = &""
		_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _header(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", Color("#8fe3f0"))
	_rows.add_child(l)


func _row(text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 8)
	l.custom_minimum_size = Vector2(118, 0)
	row.add_child(l)
	row.add_child(control)
	_rows.add_child(row)


func _slider(value: float, lo: float, hi: float, step: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(110, 12)
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(cb)
	return s


func _toggle(text: String, option: StringName, current: bool) -> void:
	var cb := CheckButton.new()
	cb.button_pressed = current
	cb.add_theme_font_size_override("font_size", 8)
	cb.toggled.connect(func(on: bool) -> void: Settings.set_option(option, on))
	_row(text, cb)


func _build() -> void:
	for c in _rows.get_children():
		c.queue_free()
	_key_buttons.clear()
	_header("Difficulty")
	_diff_btn = Button.new()
	_diff_btn.add_theme_font_size_override("font_size", 8)
	_diff_btn.pressed.connect(_cycle_difficulty)
	_row("Mode", _diff_btn)
	var note := Label.new()
	note.text = "Relaxed: wider safe zones, slower decay. Hard: tight zones, faster freshness loss, +15% prices. Hard cannot be lowered."
	note.add_theme_font_size_override("font_size", 8)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(270, 0)
	note.add_theme_color_override("font_color", Color("#9aa0c0"))
	_rows.add_child(note)
	_header("Sound")
	_row("Music", _slider(Audio.music_volume, 0.0, 1.0, 0.05, Audio.set_music_volume))
	_row("Effects", _slider(Audio.sfx_volume, 0.0, 1.0, 0.05, Audio.set_sfx_volume))
	_row("Ambience", _slider(Audio.ambience_volume, 0.0, 1.0, 0.05, Audio.set_ambience_volume))
	_header("Accessibility")
	_row("Mini-game zone", _slider(Settings.zone_scale, 0.7, 1.4, 0.1, func(v: float) -> void: Settings.set_option(&"zone_scale", v)))
	_toggle("Colorblind shapes", &"colorblind", Settings.colorblind)
	_toggle("Large tension bar", &"large_bar", Settings.large_bar)
	_toggle("No flashing", &"no_flash", Settings.no_flash)
	_row("Text size", _slider(Settings.text_scale_index, 0, 2, 1, func(v: float) -> void: Settings.set_option(&"text_scale_index", int(v))))
	_header("Controls (click, then press a key)")
	for a: StringName in Settings.REMAPPABLE:
		var b := Button.new()
		b.add_theme_font_size_override("font_size", 8)
		b.custom_minimum_size = Vector2(80, 0)
		b.pressed.connect(func() -> void:
			_waiting = a
			_refresh())
		_key_buttons[a] = b
		_row(Settings.REMAPPABLE[a], b)
	var reset := Button.new()
	reset.text = "Reset keys"
	reset.add_theme_font_size_override("font_size", 8)
	reset.pressed.connect(func() -> void:
		Settings.reset_keys()
		_refresh())
	_rows.add_child(reset)
	var pad := Label.new()
	pad.text = "Gamepad: left stick moves, A casts / hooks / reels, X interacts, Y catch list, B pause or back, LB / RB powers and collection, stick clicks bait and journal. Touch: on-screen stick and buttons."
	pad.add_theme_font_size_override("font_size", 8)
	pad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pad.custom_minimum_size = Vector2(270, 0)
	pad.add_theme_color_override("font_color", Color("#9aa0c0"))
	_rows.add_child(pad)


func _cycle_difficulty() -> void:
	var nxt := (GameState.difficulty + 1) % 3
	if GameState.difficulty == 2:
		GameState.notice.emit("Hard cannot be lowered once chosen.")
		return
	GameState.set_difficulty(nxt)
	if nxt == 2:
		GameState.notice.emit("Hard chosen: it can never be lowered.")
	SaveSystem.request_save()
	_refresh()


func _refresh() -> void:
	_diff_btn.text = GameState.DIFFICULTY_NAMES[GameState.difficulty] + (" (locked)" if GameState.difficulty == 2 else "")
	for a: StringName in _key_buttons:
		(_key_buttons[a] as Button).text = "press a key..." if _waiting == a else Settings.key_text(a)

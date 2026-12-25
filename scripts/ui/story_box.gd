class_name StoryBox
extends PanelContainer
## Conversations and story scenes: a face, a line at a time, then choices.
## The last choice is the way out (Esc, or X on a phone).

var _face: TextureRect
var _name: Label
var _line: Label
var _buttons: HFlowContainer
var _pages: Array = []
var _choices: Array = []
var _page := 0


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(448, 108)
	position = Vector2(16, 152)
	add_theme_stylebox_override("panel", PixelSkin.box(PixelSkin.PANEL, PixelSkin.GOLD, PixelSkin.GOLD, 2, Vector2(6, 5)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(64, 64)
	_face.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(_face)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_name = Label.new()
	_name.add_theme_color_override("font_color", PixelSkin.GOLD)
	col.add_child(_name)
	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(356, 40)
	col.add_child(_line)
	_buttons = HFlowContainer.new()
	_buttons.custom_minimum_size = Vector2(356, 0)
	col.add_child(_buttons)


## pages: [[speaker, line]...]; choices: [[label, Callable]...], shown on the last page.
func open(pages: Array, choices: Array = []) -> void:
	_pages = pages
	_choices = choices if not choices.is_empty() else [["Close", Callable()]]
	_page = 0
	visible = true
	GameState.modal_open = true
	_show_page()


func close() -> void:
	visible = false
	GameState.modal_open = false


func text() -> String:
	return _line.text


func labels() -> Array:
	return _buttons.get_children().map(func(b: Button) -> String: return b.text)


func press(label: String) -> bool:
	for b: Button in _buttons.get_children():
		if b.text.begins_with(label):
			b.pressed.emit()
			return true
	return false


func _show_page() -> void:
	var page: Array = _pages[_page]
	_name.text = page[0]
	_line.text = page[1]
	var id := _who(page[0])
	if id != &"":
		var h := Story.hearts(id)
		if h > 0:
			_name.text += "   " + "*".repeat(h)
	_face.texture = Art.texture("npc_%s" % id) if id != &"" else null
	_face.visible = _face.texture != null
	for c in _buttons.get_children():
		_buttons.remove_child(c)
		c.queue_free()
	if _page < _pages.size() - 1:
		_button("Next", func() -> void:
			_page += 1
			_show_page())
	else:
		for choice: Array in _choices:
			var act: Callable = choice[1]
			_button(choice[0], func() -> void:
				close()
				if act.is_valid():
					act.call())
	reset_size()
	(_buttons.get_child(0) as Button).grab_focus()


func _who(speaker: String) -> StringName:
	for id: StringName in Story.PEOPLE:
		if Story.PEOPLE[id]["name"] == speaker:
			return id
	return &""


func _button(label: String, action: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.pressed.connect(action)
	_buttons.add_child(b)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _page < _pages.size() - 1:
		_page = _pages.size() - 1
		_show_page()
	else:
		(_buttons.get_child(_buttons.get_child_count() - 1) as Button).pressed.emit()

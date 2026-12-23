class_name QuestDialog
extends PanelContainer
## Modal for story beats and Captain Marlow's challenges. Prompts queue up.

var _portrait: TextureRect
var _title: Label
var _text: Label
var _accept: Button
var _skip: Button
var _queue: Array[Dictionary] = []
var _current: Dictionary = {}


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(340, 110)
	position = Vector2(70, 50)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#8fe3f0")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	add_child(col)
	_portrait = TextureRect.new()
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	col.add_child(_portrait)
	_title = Label.new()
	_title.add_theme_color_override("font_color", Color("#f5d93a"))
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size = Vector2(320, 0)
	col.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(320, 0)
	col.add_child(_text)
	_accept = Button.new()
	_accept.pressed.connect(func() -> void: _answer(true))
	col.add_child(_accept)
	_skip = Button.new()
	_skip.pressed.connect(func() -> void: _answer(false))
	col.add_child(_skip)
	Quests.prompt_shown.connect(_on_prompt)


func _on_prompt(p: Dictionary) -> void:
	_queue.append(p)
	if not visible:
		_next()


func _next() -> void:
	if _queue.is_empty():
		visible = false
		GameState.modal_open = false
		return
	_current = _queue.pop_front()
	GameState.modal_open = true
	visible = true
	_portrait.texture = Art.texture("npc_marlow") if _current.has("rival") else null
	_portrait.visible = _portrait.texture != null
	_title.text = _current["title"]
	_text.text = _current["text"]
	_accept.text = _current["accept"]
	_skip.text = _current["skip"]
	_skip.visible = _current["skip"] != ""
	size = Vector2(340, 110)
	_accept.grab_focus()


func _answer(accept: bool) -> void:
	if _current.has("rival"):
		Quests.answer_rival(int(_current["rival"]), accept)
	_current = {}
	visible = false
	_next()

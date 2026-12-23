class_name TalkMenu
extends PanelContainer
## A chat with an islander: small talk, tips, a gift of fish, or their pocket.

var who: Islander

var _name: Label
var _line: Label
var _buttons: HBoxContainer


func _ready() -> void:
	visible = false
	size = Vector2(440, 100)
	position = Vector2(20, 150)
	clip_contents = true
	var root := VBoxContainer.new()
	add_child(root)
	_name = Label.new()
	_name.add_theme_color_override("font_color", PixelSkin.GOLD)
	root.add_child(_name)
	_line = Label.new()
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size = Vector2(424, 40)
	root.add_child(_line)
	_buttons = HBoxContainer.new()
	root.add_child(_buttons)


func open(person: Islander) -> void:
	who = person
	GameState.modal_open = true
	visible = true
	say(Chatter.greeting(who))
	_offer()


func close() -> void:
	visible = false
	GameState.modal_open = false
	who = null


func say(text: String) -> void:
	var hearts := Chatter.hearts(who.id)
	_name.text = who.who + ("   " + "*".repeat(hearts) + " friend" if hearts > 0 else "")
	_line.text = text


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _offer() -> void:
	for c in _buttons.get_children():
		_buttons.remove_child(c)
		c.queue_free()
	if who.asleep():
		_button("Wake them", func() -> void: say(Chatter.woken()))
	else:
		_button("Chat", func() -> void: say(Chatter.small_talk(who)))
		_button("Any tips?", func() -> void: say(Chatter.tip(who)))
		_button("Give a fish", func() -> void: say(Chatter.give_fish(who)))
	if not who.robbed():
		_button("Pick pocket", func() -> void:
			var person := who
			close()
			person.rob())
	_button("Bye", close)
	(_buttons.get_child(0) as Button).grab_focus()


func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	_buttons.add_child(b)

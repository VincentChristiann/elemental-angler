class_name CampMenu
extends PanelContainer
## At a campfire: sleep, rest, and cook or eat the fish you carry.

signal slept(night: bool)

var _rows: VBoxContainer
var _head: Label
var _bar: Array[Button] = []
var _kitchen := false
var _sure: CatchRecord  ## a rare fish asks twice before you eat it


func _ready() -> void:
	visible = false
	size = Vector2(440, 236)
	position = Vector2(20, 16)
	clip_contents = true
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 3)
	add_child(root)
	_head = Label.new()
	_head.add_theme_color_override("font_color", PixelSkin.GOLD)
	root.add_child(_head)
	var bar := HBoxContainer.new()
	root.add_child(bar)
	_bar.append(_button(bar, "Sleep till morning", func() -> void: _rest(true)))
	_bar.append(_button(bar, "Rest 2 hours", func() -> void: _rest(false)))
	_button(bar, Touch.text("Leave [Esc]"), close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(424, 160)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	scroll.add_child(_rows)


func open(kitchen := false) -> void:
	_kitchen = kitchen
	for b in _bar:
		b.visible = not kitchen
	GameState.modal_open = true
	visible = true
	_sure = null
	refresh()


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _rest(night: bool) -> void:
	if night:
		Needs.sleep(Needs.CAMP_ENERGY)
	else:
		Needs.nap()
	close()
	slept.emit(night)
	GameState.notice.emit("You sleep on the bedroll and wake at dawn. A real bed would rest you better." if night else "You doze by the fire for a while.")
	SaveSystem.request_save()


func _eat(rec: CatchRecord, how: StringName) -> void:
	if (rec.fish.rarity >= Rarity.Type.RARE or rec.variant != &"standard") and _sure != rec:
		_sure = rec
		GameState.notice.emit("The %s is worth %d coins. Press again to eat it." % [rec.title(), rec.base_value()])
		return
	_sure = null
	GameState.notice.emit(Needs.eat(rec, how))
	Audio.play(&"coin")
	SaveSystem.request_save()
	refresh()


## Fish in your hands (not the ones in tanks or on their way somewhere).
func edible() -> Array[CatchRecord]:
	var out: Array[CatchRecord] = []
	for r in Inventory.catches:
		if r.shop_key == "":
			out.append(r)
	return out


func refresh() -> void:
	_head.text = "%s   Energy %d/%d" % ["Kitchen" if _kitchen else "Campfire", roundi(GameState.energy), int(Needs.MAX)]
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var fish := edible()
	var note := Label.new()
	note.add_theme_font_size_override("font_size", 8)
	note.text = "Fried: wider reel zone. Roasted: faster walking and rowing." if not fish.is_empty() \
			else "You are carrying no fish. Catch one, then come back to cook it."
	_rows.add_child(note)
	for rec in fish:
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var name := Label.new()
		name.text = "%s  %dg" % [rec.title(), rec.base_value()]
		name.custom_minimum_size = Vector2(230, 0)
		name.clip_text = true
		row.add_child(name)
		for how: Array in [[&"raw", "Eat raw"], [&"fry", "Fry"], [&"roast", "Roast"]]:
			_button(row, how[1], _eat.bind(rec, how[0]))


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b

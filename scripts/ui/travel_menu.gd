class_name TravelMenu
extends PanelContainer
## Boat travel: pick a destination. Costs fuel gold and in-game days.

var _rows: VBoxContainer
var _gold: Label


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(320, 170)
	size = Vector2(320, 170)
	position = Vector2(80, 50)
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var title := Label.new()
	title.text = "Where to?   ([Esc] cancel)"
	col.add_child(title)
	_gold = Label.new()
	_gold.add_theme_color_override("font_color", Color("#f5d93a"))
	col.add_child(_gold)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	col.add_child(_rows)


func open(_boat: Node) -> void:
	GameState.modal_open = true
	visible = true
	_refresh()


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	_gold.text = "Gold: %d   (you are at %s)" % [GameState.gold, GameState.current_region.display_name]
	for c in _rows.get_children():
		c.queue_free()
	var dests := GameState.destinations()
	if dests.is_empty():
		var l := Label.new()
		l.text = "Nowhere reachable yet. A better boat opens more of the map."
		_rows.add_child(l)
	for r in dests:
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(210, 0)
		row.add_child(info)
		var name_l := Label.new()
		name_l.text = r.display_name
		name_l.add_theme_color_override("font_color", Element.color_of(r.main_element))
		info.add_child(name_l)
		var d := Label.new()
		var days := GameState.travel_time(r)
		d.text = "%s\nFuel %dg, %s day%s%s" % [r.description, GameState.travel_fuel(r), _days(days),
				"" if days == 1.0 else "s", "   (shop built)" if r.id in GameState.owned_shops else ""]
		d.add_theme_color_override("font_color", Color("#9aa0c0"))
		info.add_child(d)
		var b := Button.new()
		b.text = "Sail"
		b.disabled = GameState.gold < GameState.travel_fuel(r)
		b.pressed.connect(func() -> void:
			close()  # release the modal first: the region swap re-locks it for the fade
			GameState.travel_to(r.id))
		row.add_child(b)


func _days(d: float) -> String:
	return str(int(d)) if is_equal_approx(d, floorf(d)) else "%.2f" % d if d < 0.5 else "%.1f" % d

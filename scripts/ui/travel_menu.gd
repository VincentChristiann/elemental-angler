class_name TravelMenu
extends PanelContainer
## Boat travel: pick a destination. Costs fuel gold and in-game days.

var _rows: VBoxContainer
var _gold: Label
var _sleep: Button


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(400, 230)
	size = Vector2(400, 230)
	position = Vector2(40, 20)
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
	_sleep = Button.new()
	_sleep.pressed.connect(func() -> void:
		TimeManager.sleep_to_next_period()
		_refresh())
	col.add_child(_sleep)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380, 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)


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
	_sleep.text = "Sleep on the boat until %s" % TimeManager.next_period_name().to_lower()
	_gold.text = "Coins: %d   Fuel: %d/%d   (you are at %s)" % [GameState.gold, GameState.fuel,
			GameState.fuel_capacity(), GameState.current_region.display_name]
	for c in _rows.get_children():
		c.queue_free()
	var refuel := Button.new()
	var need_fuel := GameState.fuel_capacity() - GameState.fuel
	refuel.text = "Refuel at the dock (%d coins)" % mini(need_fuel, GameState.gold) if need_fuel > 0 else "Tank is full"
	refuel.disabled = need_fuel <= 0 or GameState.gold <= 0
	refuel.pressed.connect(func() -> void:
		GameState.buy_fuel()
		_refresh())
	_rows.add_child(refuel)
	var dests := GameState.destinations()
	if dests.is_empty():
		var l := Label.new()
		l.text = "No other waters charted yet. Fish, sell and listen for rumors."
		_rows.add_child(l)
	for r in dests:
		var lock := GameState.region_lock_reason(r)
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(290, 0)
		info.add_theme_constant_override("separation", 0)
		row.add_child(info)
		var name_l := Label.new()
		name_l.text = r.display_name
		name_l.add_theme_color_override("font_color", Element.color_of(r.main_element))
		info.add_child(name_l)
		var d := Label.new()
		var days := GameState.travel_time(r)
		d.text = "Fuel %d, %s day%s%s" % [GameState.travel_fuel(r), _days(days),
				"" if days == 1.0 else "s", "   (shop built)" if r.id in GameState.owned_shops else ""]
		d.add_theme_font_size_override("font_size", 8)
		d.add_theme_color_override("font_color", Color("#9aa0c0"))
		info.add_child(d)
		var ev := WorldState.active_event(r.id)
		if ev != null:
			var e := Label.new()
			e.text = "Event: %s (%s), %.1f days left" % [ev.display_name, ev.summary(), WorldState.event_days_left(r.id)]
			e.add_theme_font_size_override("font_size", 8)
			e.add_theme_color_override("font_color", Color("#f5d93a"))
			info.add_child(e)
		if lock != "":
			var k := Label.new()
			k.text = lock
			k.add_theme_font_size_override("font_size", 8)
			k.add_theme_color_override("font_color", Color("#e8573a"))
			info.add_child(k)
		var b := Button.new()
		b.text = "Rift Step" if GameState.rift_step_ready(r) else ("Sail" if GameState.fuel >= GameState.travel_fuel(r) else "Sail (tow)")
		b.disabled = lock != ""
		b.pressed.connect(func() -> void:
			close()  # release the modal first: the region swap re-locks it for the fade
			GameState.travel_to(r.id))
		row.add_child(b)
	var unknown := GameState.undiscovered_regions().size()
	if unknown > 0:
		var u := Label.new()
		u.text = "%d more region%s lie in the fog. Rumors and bottles will point the way." % [unknown, "" if unknown == 1 else "s"]
		u.add_theme_font_size_override("font_size", 8)
		u.add_theme_color_override("font_color", Color("#6a6f94"))
		_rows.add_child(u)


func _days(d: float) -> String:
	return str(int(d)) if is_equal_approx(d, floorf(d)) else "%.2f" % d if d < 0.5 else "%.1f" % d

class_name HomeMenu
extends PanelContainer
## At a door or a plot: rent a bed at the inn, build, or run your own place.

signal slept(night: bool)

var home: Home

var _head: Label
var _rows: VBoxContainer


func _ready() -> void:
	visible = false
	size = Vector2(440, 200)
	position = Vector2(20, 30)
	clip_contents = true
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 3)
	add_child(root)
	_head = Label.new()
	_head.add_theme_color_override("font_color", PixelSkin.GOLD)
	root.add_child(_head)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 3)
	root.add_child(_rows)


func open(place: Home) -> void:
	home = place
	GameState.modal_open = true
	visible = true
	if home.owner_kind == Home.Owner.YOU:
		Housing.settle(home.region_id, home.plot)
	refresh()


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var done := home.stage()
	match home.owner_kind:
		Home.Owner.INN:
			_head.text = "Island lodge"
			_text("A warm bed till morning: full energy and a steady hand till mid-morning. %d coins a night." % Housing.INN_PRICE)
			_button("Take a room (%d coins)" % Housing.INN_PRICE, _rent).disabled = GameState.gold < Housing.INN_PRICE
		Home.Owner.NEIGHBOUR:
			_head.text = "Neighbours"
			_text("\"Come by any time.\"" if done >= 1.0 else "\"Nearly %d%% there. Mind the timber!\"" % int(done * 100.0) if done >= 0.0
					else "Nobody has started building here yet.")
		Home.Owner.YOU:
			_yours(done)
	var leave := _button(Touch.text("Leave [Esc]"), close)
	leave.grab_focus()


func _yours(done: float) -> void:
	var here := Housing.at(home.region_id, home.plot)
	if done < 0.0:
		_head.text = "Your plot"
		for kind: StringName in Housing.BUILD:
			var spec: Dictionary = Housing.BUILD[kind]
			var why := Housing.blocker(kind)
			var b := _button("Build a %s: %d coins, %d driftwood, %d days" % [spec["name"].to_lower(), spec["cost"], spec["wood"], spec["days"]],
					_build.bind(kind))
			b.disabled = why != ""
		_text("A house is your own free bed. A lodge takes paying guests every night.  You have %d driftwood." % int(GameState.materials.get(&"driftwood", 0)))
		return
	if done < 1.0:
		_head.text = "Building work  %d%%" % int(done * 100.0)
		_text("Your %s will be ready in %d day(s)." % [String(here["kind"]), Housing.days_left(here)])
		return
	if home.kind() == Housing.HOUSE:
		_head.text = "Your house"
		_button("Sleep in your own bed", _sleep)
		return
	_head.text = "Your lodge   Till: %d coins   Suppers: %d" % [int(here["till"]), int(here["meals"])]
	_text("Last night: %d of %d beds taken. Fish in the pantry bring more guests, and each supper earns %d extra." % [int(here["guests"]), Housing.BEDS, Housing.SUPPER_BONUS])
	_button("Collect %d coins" % int(here["till"]), func() -> void:
		GameState.notice.emit("You collect %d coins from the till." % Housing.collect(here))
		SaveSystem.request_save()
		refresh()).disabled = int(here["till"]) == 0
	var price := int(here["price"])
	_button("Price: %s, %d a night (change)" % [Housing.PRICE_NAMES[price], Housing.PRICES[price][0]], func() -> void:
		here["price"] = (price + 1) % Housing.PRICES.size()
		refresh())
	var cheapest := _cheapest()
	_button("Stock the pantry with a %s" % cheapest.title() if cheapest != null else "Carry a fish here to stock the pantry", func() -> void:
		GameState.notice.emit("%d suppers added to the pantry." % Housing.stock(here, cheapest))
		SaveSystem.request_save()
		refresh()).disabled = cheapest == null
	_button("Sleep here (free)", _sleep)


func _cheapest() -> CatchRecord:
	var best: CatchRecord
	for r in Inventory.catches:
		if r.shop_key == "" and (best == null or r.base_value() < best.base_value()):
			best = r
	return best


func _rent() -> void:
	if GameState.gold < Housing.INN_PRICE:
		return
	GameState.gold -= Housing.INN_PRICE
	_sleep()


func _sleep() -> void:
	Housing.sleep_well()
	close()
	slept.emit(true)
	GameState.notice.emit("You wake at dawn in a soft bed, fully rested.")
	SaveSystem.request_save()


func _build(kind: StringName) -> void:
	if Housing.start(home.region_id, home.plot, kind):
		GameState.notice.emit("Work begins on your %s. Come back in %d days." % [String(kind), Housing.BUILD[kind]["days"]])
		SaveSystem.request_save()
	refresh()


func _text(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(424, 0)
	l.add_theme_font_size_override("font_size", 8)
	_rows.add_child(l)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	_rows.add_child(b)
	return b

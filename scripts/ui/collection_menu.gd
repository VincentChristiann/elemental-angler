class_name CollectionMenu
extends PanelContainer
## Collection pages (C): every species, which of its eight variants you have sold, and
## the reward for a full page (+1% sale price for that species and Gems).

var _rows: VBoxContainer
var _header: Label


func _ready() -> void:
	visible = false
	size = Vector2(456, 246)
	position = Vector2(12, 12)
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	add_theme_stylebox_override("panel", sb)
	var root := VBoxContainer.new()
	add_child(root)
	_header = Label.new()
	root.add_child(_header)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 205)
	root.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 1)
	scroll.add_child(_rows)
	var hint := Label.new()
	hint.text = "Keep a species for a day to unlock its entry; sell every variant to complete its page.   C / Esc: close"
	hint.add_theme_font_size_override("font_size", 8)
	root.add_child(hint)


func open() -> void:
	GameState.modal_open = true
	visible = true
	_refresh()


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("collection")):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	for c in _rows.get_children():
		c.queue_free()
	var done := 0
	var all := FishDatabase.all()
	for f in all:
		if GameState.collection_complete(f.id):
			done += 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var icon := FishIcon.new()
		icon.custom_minimum_size = Vector2(20, 12)
		icon.set_fish(f)
		row.add_child(icon)
		var l := Label.new()
		l.custom_minimum_size = Vector2(400, 0)
		l.add_theme_font_size_override("font_size", 8)
		var sold: Array = GameState.collection.get(f.id, [])
		var parts: PackedStringArray = []
		for v in FishDatabase.variants:
			parts.append(v.display_name.left(3) if v.id in sold else "---")
		var seen := GameState.aquarium_unlocked.has(f.id)
		l.text = "%-16s %d/%d  %s%s" % [f.display_name if seen else "???", sold.size(), FishDatabase.variants.size(), " ".join(parts),
				"  +1%" if GameState.collection_complete(f.id) else ""]
		l.add_theme_color_override("font_color", Rarity.color_of(f.rarity) if seen else Color("#6a6f8c"))
		row.add_child(l)
		_rows.add_child(row)
	_header.text = "Collection pages: %d/%d complete   Species found %d/%d" % [done, all.size(), GameState.species_caught.size(), all.size()]

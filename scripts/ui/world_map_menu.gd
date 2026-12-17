class_name WorldMapMenu
extends PanelContainer
## The world map ([M]): discovered regions are drawn in their element colour,
## the rest stay in fog. Shows your location, shops, running events and what
## each region still needs. Sailing itself is done from the boat.

const AREA := Vector2(436, 176)

var _canvas: Control
var _info: Label
var _selected: StringName = &""


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(456, 246)
	size = Vector2(456, 246)
	position = Vector2(12, 12)
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#10142a")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	var title := Label.new()
	title.text = "World map  ([M] close)   Click a region for details"
	col.add_child(title)
	_canvas = Control.new()
	_canvas.custom_minimum_size = AREA
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_canvas_input)
	col.add_child(_canvas)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(436, 0)
	_info.add_theme_font_size_override("font_size", 8)
	col.add_child(_info)


func open() -> void:
	GameState.modal_open = true
	visible = true
	_selected = GameState.current_region.id
	_refresh()


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("world_map")):
		close()
		get_viewport().set_input_as_handled()


func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for id: StringName in GameState.regions:
			var r: RegionData = GameState.regions[id]
			if (event as InputEventMouseButton).position.distance_to(r.map_pos) <= 16.0:
				_selected = id
				_refresh()
				return


func select(id: StringName) -> void:
	_selected = id
	_refresh()


func _refresh() -> void:
	_canvas.queue_redraw()
	var r: RegionData = GameState.regions.get(_selected)
	if r == null:
		_info.text = ""
		return
	if _selected not in GameState.discovered_regions:
		_info.text = "Unknown waters. Fish up bottles and listen to bidders to find where it lies."
		return
	var lines: PackedStringArray = []
	lines.append("%s: %s" % [r.display_name, r.description])
	var lock := GameState.region_lock_reason(r)
	lines.append(("Locked: " + lock) if lock != "" else "You can sail here from any boat.")
	var ev := WorldState.active_event(r.id)
	if ev != null:
		lines.append("Event: %s (%s), %.1f days left" % [ev.display_name, ev.summary(), WorldState.event_days_left(r.id)])
	lines.append("Shop: %s" % ("built" if r.id in GameState.owned_shops else "none yet"))
	_info.text = "\n".join(lines)


func _draw_map() -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_rect(Rect2(Vector2.ZERO, AREA), Color("#16224a"))
	# Routes between discovered regions.
	var known: Array[RegionData] = []
	for id in GameState.discovered_regions:
		known.append(GameState.regions[id])
	for i in known.size():
		for j in range(i + 1, known.size()):
			_canvas.draw_line(known[i].map_pos, known[j].map_pos, Color(1, 1, 1, 0.08), 1.0)
	for id: StringName in GameState.regions:
		var r: RegionData = GameState.regions[id]
		var found := id in GameState.discovered_regions
		var c := Element.color_of(r.main_element) if found else Color("#3a4260")
		_canvas.draw_circle(r.map_pos, 12.0, c.darkened(0.45))
		_canvas.draw_circle(r.map_pos, 9.0, c)
		if id == _selected:
			_canvas.draw_arc(r.map_pos, 14.0, 0.0, TAU, 20, Color.WHITE, 1.0)
		if not found:
			# Fog: soft clouds over the undiscovered.
			for k in 5:
				var o := Vector2(cos(k * 1.7 + r.map_pos.x), sin(k * 2.3 + r.map_pos.y)) * 7.0
				_canvas.draw_circle(r.map_pos + o, 8.0, Color(0.55, 0.6, 0.72, 0.55))
			_canvas.draw_string(font, r.map_pos + Vector2(-3, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			continue
		var label := r.display_name
		_canvas.draw_string(font, r.map_pos + Vector2(-label.length() * 2.6, 24), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		if id in GameState.owned_shops:
			_canvas.draw_rect(Rect2(r.map_pos + Vector2(-3, -3), Vector2(6, 6)), Color("#f5d93a"))
		if WorldState.active_event(id) != null:
			_canvas.draw_string(font, r.map_pos + Vector2(10, -8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffd27a"))
		if id == GameState.current_region.id:
			_canvas.draw_string(font, r.map_pos + Vector2(-8, -14), "you", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#8fe3f0"))

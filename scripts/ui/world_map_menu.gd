class_name WorldMapMenu
extends PanelContainer
## The world map ([M]): discovered regions are drawn in their element colour,
## the rest stay in fog. Shows your location, shops, running events and what
## each region still needs. Sailing itself is done from the boat.

const AREA := Vector2(436, 176)

var _t := 0.0

var _canvas: Control
var _info: Label
var _selected: StringName = &""


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(456, 246)
	size = Vector2(456, 246)
	position = Vector2(12, 12)
	clip_contents = true
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	var title := Label.new()
	title.text = Touch.text("World map  ([M] close)   Click a region for details")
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


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_canvas.queue_redraw()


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
			if (event as InputEventMouseButton).position.distance_to(chart_pos(r)) <= 22.0:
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
	lines.append("Shop: %s   Demand x%.2f" % ["built" if r.id in GameState.owned_shops else "none yet", GameState.demand_for(r.id)])
	lines.append("%s forecast: %s" % [Seasons.season_name(), Seasons.forecast_text(r.id)])
	_info.text = "\n".join(lines)


const PX := 2.0  # one chart pixel
const INK := Color("#1b1b2f")
const PARCH := Color("#e8d8a8")
## The sprite that stands on each island.
const LANDMARK := {
	&"coral_isles": ["prop_hut", "prop_palm"], &"ember_coast": ["prop_volcano", "prop_deadtree"],
	&"mangrove_delta": ["prop_stilt_hut", "prop_mangrove_tree"], &"storm_archipelago": ["prop_lighthouse", "prop_storm_palm"],
	&"glacier_shelf": ["prop_igloo", "prop_snow_pine"], &"midnight_trench": ["prop_obelisk", "prop_void_tree"],
}

var _sea: ImageTexture
var _isles: Dictionary = {}  # region id -> ImageTexture


func _draw_map() -> void:
	if _sea == null:
		_sea = _paint_sea()
	_canvas.draw_texture_rect(_sea, Rect2(Vector2.ZERO, AREA), false)
	_waves()
	var known: Array[RegionData] = []
	for id in GameState.discovered_regions:
		known.append(GameState.regions[id])
	for i in known.size():
		for j in range(i + 1, known.size()):
			_route(chart_pos(known[i]), chart_pos(known[j]))
	_compass(Vector2(22, AREA.y - 24))
	var beast := Art.texture("world_sea_whale")
	if beast != null:
		var frame := Rect2(Vector2.ZERO, Vector2(mini(beast.get_width(), beast.get_height()), beast.get_height()))
		_canvas.draw_texture_rect_region(beast, Rect2(232, 82 + roundf(sin(_t * 2.0)) * PX, 34, 34), frame, Color(1, 1, 1, 0.75))
	for id: StringName in GameState.regions:
		_island(GameState.regions[id], id in GameState.discovered_regions)
	# A gold-and-ink frame.
	_canvas.draw_rect(Rect2(Vector2.ONE, AREA - Vector2(2, 2)), INK, false, PX)
	_canvas.draw_rect(Rect2(Vector2(3, 3), AREA - Vector2(6, 6)), PixelSkin.GOLD, false, 1.0)


## Where a region sits on the chart, squeezed to leave room for names below.
static func chart_pos(r: RegionData) -> Vector2:
	return Vector2(r.map_pos.x, r.map_pos.y * 0.85).snapped(Vector2(PX, PX))


func _island(r: RegionData, found: bool) -> void:
	var at := chart_pos(r)
	if r.id == _selected:  # marching corner brackets
		var reach := 22.0 + floorf(fposmod(_t * 4.0, 2.0)) * PX
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var tip := at + corner * reach
			_canvas.draw_rect(Rect2(tip - Vector2(1, 1), Vector2(-corner.x * 8, 2)).abs(), Color.WHITE)
			_canvas.draw_rect(Rect2(tip - Vector2(1, 1), Vector2(2, -corner.y * 8)).abs(), Color.WHITE)
	if not found:
		for k in 7:
			var o := Vector2(cos(k * 1.9 + r.map_pos.x), sin(k * 2.7 + r.map_pos.y) * 0.6) * 14.0
			o.x += roundf(sin(_t + k)) * PX
			_cloud((at + o).snapped(Vector2(PX, PX)))
		_text(at + Vector2(-3, 4), "?", Color.WHITE, 16)
		return
	if not _isles.has(r.id):
		_isles[r.id] = _paint_isle(r)
	var isle: ImageTexture = _isles[r.id]
	_canvas.draw_texture_rect(isle, Rect2(at - isle.get_size() * PX / 2.0, isle.get_size() * PX), false)
	var art: Array = LANDMARK.get(r.id, LANDMARK[&"coral_isles"])
	_stand(art[1], at + Vector2(-11, 6), 18.0)
	_stand(art[0], at + Vector2(6, 4), 24.0)
	_text(at + Vector2(-r.display_name.length() * 2.6, 28), r.display_name, Color.WHITE, 8)
	if r.id in GameState.owned_shops:  # your flag
		_canvas.draw_rect(Rect2(at + Vector2(14, -16), Vector2(2, 14)), INK)
		_canvas.draw_rect(Rect2(at + Vector2(16, -16), Vector2(8, 6)), PixelSkin.GOLD)
	if WorldState.active_event(r.id) != null:
		var bob := roundf(absf(sin(_t * 4.0)) * 2.0) * PX
		_canvas.draw_rect(Rect2(at + Vector2(-22, -20 - bob), Vector2(10, 14)), INK)
		_text(at + Vector2(-19, -9 - bob), "!", Color("#ffd27a"), 12)
	if r.id == GameState.current_region.id:
		var hull := Art.frame("boat_rowboat_right", 0)
		if hull != null:
			_canvas.draw_texture_rect(hull, Rect2(at + Vector2(-34, 0 + roundf(sin(_t * 3.0))), Vector2(20, 20)), false)
		_text(at + Vector2(-8, -26), "YOU", Color("#8fe3f0"), 8)


func _stand(sprite: String, feet: Vector2, tall: float) -> void:
	var tex := Art.texture(sprite)
	if tex != null:
		var size := Vector2(tall * tex.get_width() / tex.get_height(), tall)
		_canvas.draw_texture_rect(tex, Rect2(feet - Vector2(size.x / 2.0, size.y), size), false)


func _text(at: Vector2, text: String, colour: Color, size_px: int) -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, INK)
	_canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, colour)


func _cloud(at: Vector2) -> void:
	for part: Array in [[-8, -2, 16, 6, "#8a94b8"], [-6, -6, 12, 4, "#c4ccE4"], [-10, 0, 20, 4, "#8a94b8"], [-4, -6, 6, 2, "#eef0fa"]]:
		_canvas.draw_rect(Rect2(at + Vector2(part[0], part[1]), Vector2(part[2], part[3])), Color(part[4]))


## A dotted sailing route.
func _route(a: Vector2, b: Vector2) -> void:
	var steps := int(a.distance_to(b) / 8.0)
	for k in range(3, steps - 2):
		var p := a.lerp(b, float(k) / steps).snapped(Vector2(PX, PX))
		_canvas.draw_rect(Rect2(p, Vector2(PX, PX)), Color(PARCH, 0.55))


func _waves() -> void:
	for k in 46:
		var p := Vector2((k * 97 + 31) % int(AREA.x - 20) + 8, (k * 53 + 17) % int(AREA.y - 16) + 8).snapped(Vector2(PX, PX))
		p.x += roundf(sin(_t * 1.5 + k)) * PX
		for seg: Vector2 in [Vector2(0, 2), Vector2(2, 0), Vector2(4, 2), Vector2(6, 4), Vector2(8, 2)]:
			_canvas.draw_rect(Rect2(p + seg, Vector2(PX, PX)), Color(0.75, 0.88, 1.0, 0.35))


func _compass(c: Vector2) -> void:
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var side := d.orthogonal() * 4.0
		_canvas.draw_colored_polygon(PackedVector2Array([c + d * 15.0, c + side, c - side]), PARCH if d != Vector2.UP else Color("#e8573a"))
	_canvas.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), INK)
	_text(c + Vector2(-3, -17), "N", PARCH, 8)


## Deep water in dithered bands, darker toward the edges of the chart.
func _paint_sea() -> ImageTexture:
	var size := Vector2i(AREA / PX)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var bands: Array[Color] = [Color("#2d5fae"), Color("#27529a"), Color("#1f4282"), Color("#19336a")]
	var noise := FastNoiseLite.new()
	noise.seed = 21
	noise.frequency = 0.035
	for y in size.y:
		for x in size.x:
			var edge := maxf(absf(x - size.x / 2.0) / (size.x / 2.0), absf(y - size.y / 2.0) / (size.y / 2.0))
			var v := clampf(edge * edge * 2.4 + noise.get_noise_2d(x, y) * 1.6, 0.0, 2.99)
			var band := int(v)
			if (x + y) % 2 == 0 and v - band > 0.7:
				band += 1
			img.set_pixel(x, y, bands[band])
	return ImageTexture.create_from_image(img)


## A ragged island in the region's own ground colours, ringed with shallows.
func _paint_isle(r: RegionData) -> ImageTexture:
	var size := Vector2i(26, 20)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = r.island_seed
	noise.frequency = 0.16
	for y in size.y:
		for x in size.x:
			var d := Vector2((x - 12.5) / 12.0, (y - 10.5) / 8.5).length() + noise.get_noise_2d(x, y) * 0.45
			if d < 0.62:
				img.set_pixel(x, y, r.ground.lightened(0.1) if noise.get_noise_2d(x * 3, y * 3) > 0.25 else r.ground)
			elif d < 0.8:
				img.set_pixel(x, y, r.sand)
			elif d < 0.86:
				img.set_pixel(x, y, Color("#eef6ff"))  # surf
			elif d < 1.02:
				img.set_pixel(x, y, r.shallow)
	return ImageTexture.create_from_image(img)

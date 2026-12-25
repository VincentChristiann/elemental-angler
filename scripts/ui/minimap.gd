class_name Minimap
extends Control
## The radar: a small see-through circle centred on you, with every swimming fish
## as a dot in its rarity colour and the places worth finding. Rare fish out of
## range sit on the rim. [N] cycles small, large (with a key) and off.

enum Mode { SMALL, LARGE, OFF }

const MARGIN := 6.0
const TOP := 30.0
const SEE_THROUGH := 0.72
const RADIUS := {Mode.SMALL: 30.0, Mode.LARGE: 50.0}
const INK := Color("#1b1b2f")

var player: Player
var mode := Mode.SMALL
var blocked := false  ## something else needs the right of the screen

var _map: IslandMap
var _ground: ImageTexture
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("minimap")


var _drawn := -1


func cycle() -> void:
	mode = wrapi(mode + 1, 0, Mode.size()) as Mode


func _process(delta: float) -> void:
	_t += delta
	visible = mode != Mode.OFF and not blocked and player != null and player.indoors == null and not GameState.modal_open
	if visible and int(_t * 12.0) != _drawn:
		_drawn = int(_t * 12.0)
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("minimap") and not GameState.modal_open:
		cycle()


## Screen pixels per map tile.
func zoom() -> float:
	return 1.5 if mode == Mode.LARGE else 1.0


func radius() -> float:
	return RADIUS.get(mode, 30.0)


## Every swimming fish: {"at": offset from the radar's centre, "rarity", "catchable"}.
func fish_dots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in get_tree().get_nodes_in_group("sea_fish"):
		var fish := n as Wildlife.Swimmer
		if fish == null or fish.species == null or not fish.visible or fish.is_queued_for_deletion():
			continue
		var void_locked := fish.species.has_element(Element.Type.VOID) and Element.Type.VOID not in GameState.effective_rod_elements()
		out.append({"at": _offset(fish.position), "rarity": int(fish.species.rarity),
				"catchable": fish.species.rarity <= GameState.rod.max_rarity and not void_locked})
	return out


func _offset(world: Vector2) -> Vector2:
	return ((world - player.global_position) / IslandMap.TILE * zoom()).round()


func _refresh_ground() -> void:
	var found: IslandMap = null
	for n in get_tree().get_nodes_in_group("island_map"):
		if not n.is_queued_for_deletion():
			found = n
	if found == null or found == _map:
		return
	_map = found
	var r := _map.region
	var img := Image.create(IslandMap.MAP_SIZE.x, IslandMap.MAP_SIZE.y, false, Image.FORMAT_RGBA8)
	var colours := {IslandMap.Tile.DEEP: r.deep.darkened(0.25), IslandMap.Tile.SHALLOW: r.shallow,
			IslandMap.Tile.SAND: r.sand, IslandMap.Tile.GRASS: r.ground, IslandMap.Tile.DOCK: Color("#c08a4a")}
	for y in IslandMap.MAP_SIZE.y:
		for x in IslandMap.MAP_SIZE.x:
			img.set_pixel(x, y, colours[_map.tile_at(Vector2i(x, y))])
	_ground = ImageTexture.create_from_image(img)


func _draw() -> void:
	_refresh_ground()
	if _ground == null:
		return
	var r := radius()
	size = Vector2(r, r) * 2.0
	position = Vector2(480.0 - size.x - MARGIN, TOP)
	var centre := Vector2(r, r)
	# The island under the glass, cut to a circle.
	var rim := PackedVector2Array()
	var uvs := PackedVector2Array()
	var me_tile := player.global_position / IslandMap.TILE
	for i in 48:
		var p := Vector2.from_angle(TAU * i / 48.0) * r
		rim.append(centre + p)
		uvs.append((me_tile + p / zoom()) / Vector2(IslandMap.MAP_SIZE))
	draw_colored_polygon(rim, Color(1, 1, 1, SEE_THROUGH), uvs, _ground)
	rim.append(rim[0])
	draw_polyline(rim, INK, 3.0)
	draw_arc(centre, r - 2.0, 0.0, TAU, 48, Color(PixelSkin.GOLD, 0.9), 1.0)
	var sweep := fposmod(_t * 0.5, 1.0)
	draw_arc(centre, maxf(1.0, sweep * (r - 3.0)), 0.0, TAU, 32, Color(1, 1, 1, 0.45 * (1.0 - sweep)), 1.0)
	_places(centre)
	for dot in fish_dots():
		var at: Vector2 = dot["at"]
		if at.length() > r - 4.0:
			if dot["rarity"] < Rarity.Type.RARE:
				continue
			at = at.limit_length(r - 2.0)
		_dot(centre + at, dot["rarity"], dot["catchable"])
	for n in get_tree().get_nodes_in_group("thief"):
		if int(_t * 6.0) % 2 == 0:
			_square(centre + _offset((n as Node2D).position).limit_length(r - 3.0), 4, Color("#ff3a3a"))
	if player.aboard != null:  # where the other islands lie
		var me := SeaChart.to_world(player.global_position)
		for id: StringName in GameState.regions:
			var other: RegionData = GameState.regions[id]
			if other != GameState.current_region:
				_square(centre + (SeaChart.pos(other) - me).normalized() * (r - 4.0), 5,
						Color("#8fe3f0") if id in GameState.discovered_regions else Color("#6a6a80"))
	_square(centre, 3, Color.WHITE)
	if mode == Mode.LARGE:
		_key()


func _places(centre: Vector2) -> void:
	var marks := [[_map.market_position, Color("#e8573a")], [_map.storehouse_position, Color("#c08a4a")]]
	for slot in GameState.SHOP_SLOTS:
		if GameState.has_shop(_map.region.id, slot):
			marks.append([_map.shop_positions[slot], PixelSkin.GOLD])
	for n in get_tree().get_nodes_in_group("auction_house"):
		marks.append([(n as Node2D).position, Color("#c06aff")])
	for n in get_tree().get_nodes_in_group("sea_find"):
		marks.append([(n as Node2D).position, Color("#e0b060")])
	for n in get_tree().get_nodes_in_group("camp"):
		marks.append([(n as Node2D).position, Color("#ff9a3a")])
	for n in get_tree().get_nodes_in_group("home"):
		if (n as Home).owner_kind != Home.Owner.NEIGHBOUR:
			marks.append([(n as Node2D).position, Color("#ff8ac0")])
	for n in get_tree().get_nodes_in_group("ruin"):
		if not (n as Ruin).found():
			marks.append([(n as Node2D).position, Color("#5affc8")])
	for n in get_tree().get_nodes_in_group("tide_bell"):
		marks.append([(n as Node2D).position, Color("#f5f0a0")])
	for n in get_tree().get_nodes_in_group("villager"):
		var v := n as Villager
		if v.visible and not v.at_home and not v.is_queued_for_deletion():
			marks.append([v.position, Color("#ffffff") if not v.waiting() else Color("#ffe000")])
	for n in get_tree().get_nodes_in_group("boat"):
		marks.append([(n as Node2D).global_position, Color("#8fe3f0")])
	for mark: Array in marks:
		var at := _offset(mark[0])
		if at.length() <= radius() - 4.0:
			_square(centre + at, 3, mark[1])


func _square(at: Vector2, side: int, colour: Color) -> void:
	var half := floorf(side / 2.0)
	draw_rect(Rect2(at - Vector2(half + 1, half + 1), Vector2(side + 2, side + 2)), INK)
	draw_rect(Rect2(at - Vector2(half, half), Vector2(side, side)), colour)


## Common fish are small dots; Rare and up are bigger, and Epic and up blink.
## A hollow dot is a fish your rod cannot land yet.
func _dot(at: Vector2, rarity: int, catchable: bool) -> void:
	var colour := Rarity.color_of(rarity)
	if rarity >= Rarity.Type.EPIC and fposmod(_t * 2.0, 1.0) < 0.35:
		colour = colour.lightened(0.6)
	var side := 2 if rarity < Rarity.Type.RARE else 4
	var box := Rect2(at - Vector2(side, side) / 2.0, Vector2(side, side))
	draw_rect(box.grow(1.0), INK)
	draw_rect(box, colour)
	if not catchable and side > 2:
		draw_rect(box.grow(-1.0), INK)


## The rarity key, under the large radar.
func _key() -> void:
	var font := ThemeDB.fallback_font
	var y := size.y + 4.0
	draw_rect(Rect2(size.x - 62, y, 62, 54), Color(INK, 0.8))
	for i in Rarity.Type.LEGENDARY + 1:
		var at := Vector2(size.x - 58, y + 3 + i * 10)
		draw_rect(Rect2(at, Vector2(5, 5)), Rarity.color_of(i))
		draw_string(font, at + Vector2(8, 6), Rarity.name_of(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

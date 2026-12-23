class_name Minimap
extends Control
## The radar: this island from above with every swimming fish as a dot in its
## rarity colour, plus you and the places worth finding. [N] cycles small,
## large (with a key) and off.

enum Mode { SMALL, LARGE, OFF }

const MARGIN := 6.0
const TOP := 44.0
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


func cycle() -> void:
	mode = wrapi(mode + 1, 0, Mode.size()) as Mode


func _process(delta: float) -> void:
	_t += delta
	visible = mode != Mode.OFF and not blocked and player != null and player.indoors == null and not GameState.modal_open
	if visible:
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("minimap") and not GameState.modal_open:
		cycle()


## Screen pixels per map tile.
func zoom() -> float:
	return 2.0 if mode == Mode.LARGE else 1.0


## Every swimming fish: {"at": position on the radar, "rarity", "catchable"}.
func fish_dots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in get_tree().get_nodes_in_group("sea_fish"):
		var fish := n as Wildlife.Swimmer
		if fish == null or fish.species == null or not fish.visible or fish.is_queued_for_deletion():
			continue
		var void_locked := fish.species.has_element(Element.Type.VOID) and Element.Type.VOID not in GameState.effective_rod_elements()
		out.append({"at": _spot(fish.position), "rarity": int(fish.species.rarity),
				"catchable": fish.species.rarity <= GameState.rod.max_rarity and not void_locked})
	return out


func _spot(world: Vector2) -> Vector2:
	return (world / IslandMap.TILE * zoom()).floor()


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
	var area := Vector2(IslandMap.MAP_SIZE) * zoom()
	size = area
	position = Vector2(480.0 - area.x - MARGIN, TOP)
	draw_rect(Rect2(Vector2(-3, -3), area + Vector2(6, 6)), INK)
	draw_rect(Rect2(Vector2(-2, -2), area + Vector2(4, 4)), PixelSkin.GOLD, false, 1.0)
	draw_texture_rect(_ground, Rect2(Vector2.ZERO, area), false)
	# A radar ring sweeping out from you.
	var me := _spot(player.global_position)
	var sweep := fposmod(_t * 0.5, 1.0)
	var reach := sweep * 26.0 * zoom()
	if Rect2(Vector2.ZERO, area).encloses(Rect2(me - Vector2(reach, reach), Vector2(reach, reach) * 2.0)):
		draw_arc(me, reach, 0.0, TAU, 24, Color(1, 1, 1, 0.5 * (1.0 - sweep)), 1.0)
	_places()
	for dot in fish_dots():
		_dot(dot["at"], dot["rarity"], dot["catchable"])
	for n in get_tree().get_nodes_in_group("thief"):
		if int(_t * 6.0) % 2 == 0:
			_square(_spot((n as Node2D).position), 4, Color("#ff3a3a"))
	_square(me, 3, Color.WHITE)
	draw_rect(Rect2(me + Vector2(0, -4), Vector2(1, 2)), Color.WHITE)
	if mode == Mode.LARGE:
		_key(area)
	else:
		draw_string_outline(ThemeDB.fallback_font, Vector2(0, area.y + 10), "[N] radar", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, INK)
		draw_string(ThemeDB.fallback_font, Vector2(0, area.y + 10), "[N] radar", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)


func _places() -> void:
	var marks := [[_map.market_position, Color("#e8573a")], [_map.storehouse_position, Color("#c08a4a")]]
	for slot in GameState.SHOP_SLOTS:
		if GameState.has_shop(_map.region.id, slot):
			marks.append([_map.shop_positions[slot], PixelSkin.GOLD])
	for n in get_tree().get_nodes_in_group("auction_house"):
		marks.append([(n as Node2D).position, Color("#c06aff")])
	for n in get_tree().get_nodes_in_group("boat"):
		marks.append([(n as Node2D).global_position, Color("#8fe3f0")])
	for mark: Array in marks:
		_square(_spot(mark[0]), 3, mark[1])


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


func _key(area: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var y := area.y + 6.0
	draw_rect(Rect2(-3, y - 2, area.x + 6, 24), INK)
	for i in Rarity.Type.LEGENDARY + 1:
		var at := Vector2(2 + (i % 3) * 54, y + 2 + (i / 3) * 10)
		draw_rect(Rect2(at, Vector2(5, 5)), Rarity.color_of(i))
		draw_string(font, at + Vector2(8, 6), Rarity.name_of(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)
	draw_string(font, Vector2(110, y + 18), "[N] size", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#9aa0c0"))

class_name IslandMap
extends Node2D
## Milestone-1 Coral Isles: a small island with a dock, built entirely in code.
## The tileset is generated at runtime as placeholder art; swap in real 16x16
## SpriteCook tilesets later without changing the layout/query API.

enum Tile { DEEP, SHALLOW, SAND, GRASS, DOCK }

const TILE := 16
const MAP_SIZE := Vector2i(48, 34)
const DOCK_X := 24
const DOCK_LENGTH := 7

var layer: TileMapLayer
var spawn_position := Vector2.ZERO
## Bottom-centre of the plot where the player can build a shop.
var shop_position := Vector2.ZERO
var pixel_rect := Rect2(Vector2.ZERO, Vector2(MAP_SIZE * TILE))

var _grid: Dictionary = {}  # Vector2i -> Tile


func _ready() -> void:
	add_to_group("island_map")
	_generate_layout()
	layer = TileMapLayer.new()
	layer.tile_set = _build_tileset()
	add_child(layer)
	for cell: Vector2i in _grid:
		layer.set_cell(cell, 0, Vector2i(int(_grid[cell]), 0))


## -1 = not water, 0 = shallows, 1 = deep water (out-of-map counts as deep).
func depth_at(world_pos: Vector2) -> int:
	var cell := layer.local_to_map(layer.to_local(world_pos))
	if not _grid.has(cell):
		return 1
	match int(_grid[cell]):
		Tile.DEEP:
			return 1
		Tile.SHALLOW:
			return 0
	return -1


func _generate_layout() -> void:
	var center := Vector2(MAP_SIZE) / 2.0
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var off := Vector2(x, y) + Vector2(0.5, 0.5) - center
			var d := Vector2(off.x / 1.35, off.y).length()
			var a := off.angle()
			var radius := 8.0 + 1.4 * sin(3.0 * a) + 0.9 * sin(5.0 * a + 1.0)
			var t := Tile.DEEP
			if d < radius - 2.5:
				t = Tile.GRASS
			elif d < radius:
				t = Tile.SAND
			elif d < radius + 3.5:
				t = Tile.SHALLOW
			_grid[Vector2i(x, y)] = t

	# Dock: starts at the first non-land tile south of the island centre.
	var shore_y := MAP_SIZE.y / 2
	while int(_grid[Vector2i(DOCK_X, shore_y)]) in [Tile.GRASS, Tile.SAND]:
		shore_y += 1
	for i in DOCK_LENGTH:
		_grid[Vector2i(DOCK_X - 1, shore_y + i)] = Tile.DOCK
		_grid[Vector2i(DOCK_X, shore_y + i)] = Tile.DOCK
	spawn_position = Vector2(DOCK_X * TILE + TILE / 2.0, (shore_y - 1) * TILE + TILE / 2.0)
	shop_position = Vector2((DOCK_X - 5) * TILE + TILE / 2.0, (shore_y - 3) * TILE + TILE)


# --- Placeholder tileset -----------------------------------------------------

func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()

	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(_make_atlas())
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)

	var half := TILE / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	for i in 5:
		src.create_tile(Vector2i(i, 0))
	# Water blocks walking; sand, grass and the dock do not.
	for t: int in [Tile.DEEP, Tile.SHALLOW]:
		var td := src.get_tile_data(Vector2i(t, 0), 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, square)
	return ts


func _make_atlas() -> Image:
	var img := Image.create(TILE * 5, TILE, false, Image.FORMAT_RGBA8)
	_paint(img, Tile.DEEP, Color("#1f4fa3"), [Color("#2a63c4"), Color("#1a438c")], 0.08)
	_paint(img, Tile.SHALLOW, Color("#3a78e8"), [Color("#5b97f2"), Color("#3068d0")], 0.08)
	_paint(img, Tile.SAND, Color("#e8d08a"), [Color("#d4ba70"), Color("#f2e0a8")], 0.1)
	_paint(img, Tile.GRASS, Color("#4fa34a"), [Color("#6cc060"), Color("#3b8238")], 0.14)
	_paint(img, Tile.DOCK, Color("#8b5a2b"), [Color("#a8743c")], 0.05)
	# Wave highlights on water.
	for t in [Tile.DEEP, Tile.SHALLOW]:
		var hi := Color("#6aa3f5") if t == Tile.SHALLOW else Color("#3a78e8")
		for x in TILE:
			if x % 8 < 3:
				img.set_pixel(t * TILE + x, 4, hi)
			if (x + 4) % 8 < 3:
				img.set_pixel(t * TILE + x, 11, hi)
	# Plank gaps, rails and nails on the dock.
	var dark := Color("#5e3b1b")
	for x in TILE:
		for y in [4, 9, 14]:
			img.set_pixel(Tile.DOCK * TILE + x, y, dark)
	for y in TILE:
		img.set_pixel(Tile.DOCK * TILE, y, dark)
		img.set_pixel(Tile.DOCK * TILE + TILE - 1, y, dark)
	return img


func _paint(img: Image, idx: int, base: Color, accents: Array, density: float) -> void:
	for y in TILE:
		for x in TILE:
			var c := base
			var n := _noise(x, y, idx)
			if n < density:
				c = accents[(x + y * 3) % accents.size()]
			img.set_pixel(idx * TILE + x, y, c)


func _noise(x: int, y: int, salt: int) -> float:
	var h := x * 374761393 + y * 668265263 + (salt + 1) * 1442695041
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0

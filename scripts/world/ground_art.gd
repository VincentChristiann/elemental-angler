class_name GroundArt
extends Node2D
## The sprite ground for a region that has tilesets: animated water, then the
## sand shoreline and the grass as dual-grid autotiles (each drawn tile sits
## half a tile off the map grid and picks its piece from the four cells around
## it), then the dock and the flat decorations. Collision and depth still come
## from IslandMap's own tiles underneath. Regions without tilesets draw nothing.

const TILE := IslandMap.TILE
## Atlas frame for each 4-bit mask (1 top-left, 2 top-right, 4 bottom-left, 8 bottom-right).
const FRAME_BY_MASK: Array[int] = [-1, 15, 8, 9, 0, 11, 14, 7, 13, 4, 1, 10, 3, 2, 5, 6]

var map: IslandMap
var _wave := -1
var _view := Rect2i()  # the map cells on screen, with a margin
var _edge: Texture2D  # rounded shallow/deep pieces: x = mask, y = wave frame


## True for the copy that paints the whole island's ground, once, into a texture.
var land := false
var _canvas: SubViewport


func _ready() -> void:
	if land:
		_view = Rect2i(Vector2i.ZERO, IslandMap.MAP_SIZE)
		set_process(false)
		return
	_bake()
	Settings.changed.connect(_repaint)


## Thousands of tiles, tufts and pebbles become one picture: far less to draw
## each frame, which is what a phone needs.
func _bake() -> void:
	_canvas = SubViewport.new()
	_canvas.size = IslandMap.MAP_SIZE * TILE
	_canvas.transparent_bg = true
	_canvas.disable_3d = true
	_canvas.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := GroundArt.new()
	painter.map = map
	painter.land = true
	_canvas.add_child(painter)
	add_child(_canvas)
	var picture := Sprite2D.new()
	picture.centered = false
	picture.texture = _canvas.get_texture()
	add_child(picture)


func _repaint() -> void:
	queue_redraw()
	if _canvas != null:
		(_canvas.get_child(0) as CanvasItem).queue_redraw()
		_canvas.render_target_update_mode = SubViewport.UPDATE_ONCE


static func has_art(region_id: StringName) -> bool:
	return Art.texture("tileset_%s_sand" % region_id) != null


func _process(_delta: float) -> void:
	var f := int(Time.get_ticks_msec() / 250) % IslandMap.WATER_FRAMES
	var view := _visible_cells()
	if f != _wave or view != _view:
		_wave = f
		_view = view
		queue_redraw()


## The map cells the camera can see, rounded out to blocks of four so that
## walking only redraws now and then.
func _visible_cells() -> Rect2i:
	var screen := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var from := Vector2i((screen.position / TILE / 4.0).floor()) * 4 - Vector2i(4, 4)
	var to := Vector2i((screen.end / TILE / 4.0).ceil()) * 4 + Vector2i(4, 4)
	return Rect2i(from, to - from)  # past the map's edge it is all open sea


func _draw() -> void:
	var id := map.region.id
	if not has_art(id):
		return
	if land:
		_draw_land(id)
		return
	var water := Rect2(int(IslandMap.Tile.SHALLOW) * TILE, maxi(_wave, 0) * TILE, TILE, TILE)
	for y in range(_view.position.y, _view.end.y):
		for x in range(_view.position.x, _view.end.x):
			if x < 0 or y < 0 or x >= IslandMap.MAP_SIZE.x or y >= IslandMap.MAP_SIZE.y:
				draw_texture_rect_region(map.atlas, Rect2(x * TILE, y * TILE, TILE, TILE),
						Rect2(int(IslandMap.Tile.DEEP) * TILE, water.position.y, TILE, TILE))
			elif map.tile_at(Vector2i(x, y)) != IslandMap.Tile.DEEP:
				draw_texture_rect_region(map.atlas, Rect2(x * TILE, y * TILE, TILE, TILE), water)
	_water_edge()
	_ocean(water.position.y)


func _draw_land(id: StringName) -> void:
	_dual_grid(Art.texture("tileset_%s_sand" % id), [IslandMap.Tile.SAND, IslandMap.Tile.GRASS])
	_dual_grid(Art.texture("tileset_%s_grass" % id), [IslandMap.Tile.GRASS])
	_paths()
	_details()
	var dock := Art.texture("tileset_%s_dock" % id)
	for y in range(_view.position.y, _view.end.y):
		for x in range(_view.position.x, _view.end.x):
			if dock != null and map.tile_at(Vector2i(x, y)) == IslandMap.Tile.DOCK:
				var from := Rect2((x - IslandMap.DOCK_X + 1) * TILE, (y % 2) * TILE, TILE, TILE)
				draw_texture_rect_region(dock, Rect2(x * TILE, y * TILE, TILE, TILE), from)
	for d: Dictionary in map.decorations():
		if d["flat"]:
			var tex := Art.texture(d["sprite"])
			if tex != null:
				draw_texture(tex, (d["position"] as Vector2) - Vector2(tex.get_width() / 2.0, tex.get_height()))


## Rounds off the square steps between shallow and deep water (looks only:
## depth still follows the map's cells).
func _water_edge() -> void:
	if _edge == null:
		_edge = _build_edge()
	for y in range(_view.position.y, _view.end.y + 1):
		for x in range(_view.position.x, _view.end.x + 1):
			var mask := 0
			for bit: Array in [[1, -1, -1], [2, 0, -1], [4, -1, 0], [8, 0, 0]]:
				if _is_shallow(Vector2i(x + bit[1], y + bit[2])):
					mask |= bit[0]
			if mask != 0 and mask != 15:
				draw_texture_rect_region(_edge, Rect2(x * TILE - TILE / 2.0, y * TILE - TILE / 2.0, TILE, TILE),
						Rect2(mask * TILE, maxi(_wave, 0) * TILE, TILE, TILE))


func _is_shallow(cell: Vector2i) -> bool:
	var t := map.tile_at(cell)
	if t == IslandMap.Tile.DOCK:  # go by the water beside the dock
		t = map.tile_at(Vector2i(IslandMap.DOCK_X - 2, cell.y))
	return t != IslandMap.Tile.DEEP and t != IslandMap.Tile.DOCK


## Composes the 16 corner masks from the map's own water tiles. A pixel is
## shallow where the blend of its four corners passes one half.
func _build_edge() -> Texture2D:
	var src := map.atlas.get_image()
	var out := Image.create(16 * TILE, IslandMap.WATER_FRAMES * TILE, false, Image.FORMAT_RGBA8)
	for f in IslandMap.WATER_FRAMES:
		for mask in 16:
			for py in TILE:
				for px in TILE:
					var u := (px + 0.5) / TILE
					var v := (py + 0.5) / TILE
					var w := lerpf(lerpf(mask & 1, (mask >> 1) & 1, u), lerpf((mask >> 2) & 1, (mask >> 3) & 1, u), v)
					# the piece sits half a tile off the grid, so sample the tiles to match
					var at := Vector2i((px + TILE / 2) % TILE, f * TILE + (py + TILE / 2) % TILE)
					var deep := src.get_pixelv(at + Vector2i(int(IslandMap.Tile.DEEP) * TILE, 0))
					var shallow := src.get_pixelv(at + Vector2i(int(IslandMap.Tile.SHALLOW) * TILE, 0))
					var c := deep if w < 0.4 else deep.lerp(shallow, 0.5) if w < 0.55 else shallow
					out.set_pixel(mask * TILE + px, f * TILE + py, c)
	return ImageTexture.create_from_image(out)


func _dual_grid(atlas: Texture2D, filled: Array) -> void:
	if atlas == null:
		return
	for y in range(_view.position.y, _view.end.y + 1):
		for x in range(_view.position.x, _view.end.x + 1):
			var mask := 0
			for bit: Array in [[1, -1, -1], [2, 0, -1], [4, -1, 0], [8, 0, 0]]:
				if map.tile_at(Vector2i(x + bit[1], y + bit[2])) in filled:
					mask |= bit[0]
			if mask == 0:
				continue
			var frame := FRAME_BY_MASK[mask]
			draw_texture_rect_region(atlas, Rect2(x * TILE - TILE / 2.0, y * TILE - TILE / 2.0, TILE, TILE),
					Rect2((frame % 4) * TILE, (frame / 4) * TILE, TILE, TILE))


## Per region: blade colour, two flower colours and a stone colour.
const DETAIL := {
	&"coral_isles": ["#2f7a34", "#f4f4f8", "#ff8ac0", "#a89a84"],
	&"ember_coast": ["#7a3a24", "#ffb04a", "#e8573a", "#54485a"],
	&"mangrove_delta": ["#2c5a24", "#d8e86a", "#b890e8", "#6a6650"],
	&"storm_archipelago": ["#2a4a54", "#8fe3f0", "#f5d93a", "#8a90a4"],
	&"glacier_shelf": ["#8ab8d8", "#ffffff", "#8fe3f0", "#a8c0d4"],
	&"midnight_trench": ["#5a3a8a", "#c06aff", "#5affc8", "#4a3a70"],
}


## Away from the island every region's water fades into the same ocean, so
## nothing changes colour when the next island's map takes over mid-sea.
const OCEAN_FROM := 680.0
const OCEAN_FULL := 1040.0

static var _ocean_tiles: Texture2D


func _ocean(frame_y: float) -> void:
	if _ocean_tiles == null:
		var model := IslandMap.new()
		model.region = GameState.regions[GameState.START_REGION]
		_ocean_tiles = ImageTexture.create_from_image(model._make_atlas())
		model.free()
	var centre := SeaChart.centre()
	var deep := Rect2(int(IslandMap.Tile.DEEP) * TILE, frame_y, TILE, TILE)
	for y in range(_view.position.y, _view.end.y):
		for x in range(_view.position.x, _view.end.x):
			var far := (Vector2(x, y) * TILE + Vector2(8, 8)).distance_to(centre)
			if far > OCEAN_FROM and map.tile_at(Vector2i(x, y)) == IslandMap.Tile.DEEP:
				draw_texture_rect_region(_ocean_tiles, Rect2(x * TILE, y * TILE, TILE, TILE), deep,
						Color(1, 1, 1, minf(1.0, (far - OCEAN_FROM) / (OCEAN_FULL - OCEAN_FROM))))


## Trodden earth along the footpaths.
func _paths() -> void:
	var colours: Array = DETAIL.get(map.region.id, DETAIL[&"coral_isles"])
	var earth := Color(colours[3]).lerp(map.region.sand, 0.45).darkened(0.08)
	for at in map.path_points:
		var cell := Vector2i(at / TILE)
		if _view.has_point(cell) and map.tile_at(cell) == IslandMap.Tile.GRASS:
			draw_circle(at, 5.0, earth)
	for i in range(0, map.path_points.size(), 3):  # grit
		var at := map.path_points[i]
		if _view.has_point(Vector2i(at / TILE)) and map.tile_at(Vector2i(at / TILE)) == IslandMap.Tile.GRASS:
			var h := absi(hash(at))
			draw_rect(Rect2(at + Vector2(h % 7 - 3, (h >> 4) % 7 - 3), Vector2(2, 1)), earth.darkened(0.2))


## Tufts, flowers, pebbles and shells strewn over open ground, the same every
## visit. Only on cells with the same ground all round, so no edge is crossed.
func _details() -> void:
	var colours: Array = DETAIL.get(map.region.id, DETAIL[&"coral_isles"])
	var blade := Color(colours[0])
	var stone := Color(colours[3])
	for y in range(maxi(1, _view.position.y), mini(IslandMap.MAP_SIZE.y - 1, _view.end.y)):
		for x in range(maxi(1, _view.position.x), mini(IslandMap.MAP_SIZE.x - 1, _view.end.x)):
			var cell := Vector2i(x, y)
			var ground := map.tile_at(cell)
			if ground != IslandMap.Tile.GRASS and ground != IslandMap.Tile.SAND:
				continue
			if [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(
					func(d: Vector2i) -> bool: return map.tile_at(cell + d) != ground):
				continue
			var h := absi(hash(Vector3i(x, y, map.region.island_seed)))
			var at := Vector2(x * TILE + 2 + (h >> 4) % 10, y * TILE + 3 + (h >> 9) % 9)
			var pick := h % 100
			if ground == IslandMap.Tile.GRASS:
				if pick < 9:  # a tuft of blades
					for blade_x: int in [0, 2, 4]:
						var tall := 4 if blade_x == 2 else 3
						draw_rect(Rect2(at + Vector2(blade_x, 4 - tall), Vector2(1, tall)), blade)
						draw_rect(Rect2(at + Vector2(blade_x, 4 - tall), Vector2(1, 1)), blade.lightened(0.45))
				elif pick < 12:  # a little clump of flowers
					var petal := Color(colours[1 + (h >> 14) % 2])
					for off: Vector2 in [Vector2.ZERO, Vector2(5, 3)]:
						draw_rect(Rect2(at + off + Vector2(0, 2), Vector2(1, 3)), blade)
						draw_rect(Rect2(at + off + Vector2(-1, 0), Vector2(3, 1)), petal)
						draw_rect(Rect2(at + off + Vector2(0, -1), Vector2(1, 3)), petal)
						draw_rect(Rect2(at + off, Vector2(1, 1)), Color("#f5d93a"))
			elif pick < 4:  # pebbles
				draw_rect(Rect2(at, Vector2(3, 2)), stone)
				draw_rect(Rect2(at, Vector2(2, 1)), stone.lightened(0.35))
				draw_rect(Rect2(at + Vector2(5, 2), Vector2(2, 1)), stone.darkened(0.25))
			elif pick < 6:  # a shell
				var shell := Color(colours[2]).lightened(0.35)
				draw_rect(Rect2(at + Vector2(1, 0), Vector2(2, 1)), shell)
				draw_rect(Rect2(at + Vector2(0, 1), Vector2(4, 1)), shell)
				draw_rect(Rect2(at + Vector2(1, 2), Vector2(2, 1)), shell.darkened(0.3))

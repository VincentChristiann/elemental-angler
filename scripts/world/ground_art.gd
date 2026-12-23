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
var _edge: Texture2D  # rounded shallow/deep pieces: x = mask, y = wave frame


func _ready() -> void:
	Settings.changed.connect(queue_redraw)


static func has_art(region_id: StringName) -> bool:
	return Art.texture("tileset_%s_sand" % region_id) != null


func _process(_delta: float) -> void:
	var f := int(Time.get_ticks_msec() / 250) % IslandMap.WATER_FRAMES
	if f != _wave:
		_wave = f
		queue_redraw()


func _draw() -> void:
	var id := map.region.id
	if not has_art(id):
		return
	var water := Rect2(int(IslandMap.Tile.SHALLOW) * TILE, maxi(_wave, 0) * TILE, TILE, TILE)
	for y in IslandMap.MAP_SIZE.y:
		for x in IslandMap.MAP_SIZE.x:
			if map.tile_at(Vector2i(x, y)) != IslandMap.Tile.DEEP:
				draw_texture_rect_region(map.atlas, Rect2(x * TILE, y * TILE, TILE, TILE), water)
	_water_edge()
	_dual_grid(Art.texture("tileset_%s_sand" % id), [IslandMap.Tile.SAND, IslandMap.Tile.GRASS])
	_dual_grid(Art.texture("tileset_%s_grass" % id), [IslandMap.Tile.GRASS])
	var dock := Art.texture("tileset_%s_dock" % id)
	for y in IslandMap.MAP_SIZE.y:
		for x in IslandMap.MAP_SIZE.x:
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
	for y in IslandMap.MAP_SIZE.y + 1:
		for x in IslandMap.MAP_SIZE.x + 1:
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
	for y in IslandMap.MAP_SIZE.y + 1:
		for x in IslandMap.MAP_SIZE.x + 1:
			var mask := 0
			for bit: Array in [[1, -1, -1], [2, 0, -1], [4, -1, 0], [8, 0, 0]]:
				if map.tile_at(Vector2i(x + bit[1], y + bit[2])) in filled:
					mask |= bit[0]
			if mask == 0:
				continue
			var frame := FRAME_BY_MASK[mask]
			draw_texture_rect_region(atlas, Rect2(x * TILE - TILE / 2.0, y * TILE - TILE / 2.0, TILE, TILE),
					Rect2((frame % 4) * TILE, (frame / 4) * TILE, TILE, TILE))

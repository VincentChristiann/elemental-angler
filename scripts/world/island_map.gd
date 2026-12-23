class_name IslandMap
extends Node2D
## A small island with a dock, built entirely in code from a RegionData (outline
## from island_seed, colors from the region's palette). The tileset is generated
## at runtime as placeholder art; swap in real 16x16 SpriteCook tilesets later
## without changing the layout/query API.

enum Tile { DEEP, SHALLOW, SAND, GRASS, DOCK }

const TILE := 16
const MAP_SIZE := Vector2i(160, 120)  # a big island with plenty of open sea round it
const ISLAND_RADIUS := 24.0           # tiles, before the coastline's wobble
const DOCK_X := 80
const DOCK_LENGTH := 7
const WATER_FRAMES := 4
## Coral Isles decorations: sprite, offset in tiles from the dock's first tile,
## depth it needs (-1 land, 0 shallows), size of the solid base, drawn flat.
const CORAL_DECOR: Array = [
	["prop_palm", Vector2(-9, -4), -1, Vector2(8, 5), false],
	["prop_palm", Vector2(8.5, -5), -1, Vector2(8, 5), false],
	["prop_palm", Vector2(-2, -12), -1, Vector2(8, 5), false],
	["prop_palm", Vector2(3, -13), -1, Vector2(8, 5), false],
	["prop_palm", Vector2(-7.5, -9.5), -1, Vector2(8, 5), false],
	["prop_hut", Vector2(0, -8), -1, Vector2(44, 18), false],
	["prop_boulders", Vector2(9.5, -2), -1, Vector2(16, 8), false],
	["prop_rock", Vector2(-8, -2), -1, Vector2(12, 6), false],
	["prop_bush", Vector2(-2.5, -6), -1, Vector2.ZERO, false],
	["prop_bush", Vector2(2.5, -5), -1, Vector2.ZERO, false],
	["prop_bush", Vector2(6.5, -9.5), -1, Vector2.ZERO, false],
	["prop_lantern", Vector2(-2.5, -1), -1, Vector2(4, 4), false],
	["prop_driftwood", Vector2(6, -1), -1, Vector2.ZERO, true],
	["prop_shells", Vector2(-5, -1), -1, Vector2.ZERO, true],
	["prop_shells", Vector2(3.5, -1.5), -1, Vector2.ZERO, true],
	["prop_starfish", Vector2(-10, -1), -1, Vector2.ZERO, true],
	["prop_coral_red", Vector2(-9, 2), 0, Vector2.ZERO, true],
	["prop_coral_purple", Vector2(10, 2), 0, Vector2.ZERO, true],
	["prop_coral_red", Vector2(5, 3), 0, Vector2.ZERO, true],
	["prop_coral_purple", Vector2(-4.5, 3), 0, Vector2.ZERO, true],
]

const EMBER_DECOR: Array = [
	["prop_deadtree", Vector2(-9, -4), -1, Vector2(10, 5), false],
	["prop_deadtree", Vector2(8.5, -5), -1, Vector2(10, 5), false],
	["prop_deadtree", Vector2(-3, -12), -1, Vector2(10, 5), false],
	["prop_vent", Vector2(3.5, -12.5), -1, Vector2(12, 6), false],
	["prop_obsidian", Vector2(-7.5, -9.5), -1, Vector2(12, 6), false],
	["prop_volcano", Vector2(0, -8), -1, Vector2(48, 20), false],
	["prop_lava_rock", Vector2(7.5, -2), -1, Vector2(14, 8), false],
	["prop_obsidian", Vector2(-8, -2), -1, Vector2(12, 6), false],
	["prop_deadbush", Vector2(-2.5, -6), -1, Vector2.ZERO, false],
	["prop_embers", Vector2(2.5, -5), -1, Vector2(10, 5), false],
	["prop_deadbush", Vector2(6.5, -9.5), -1, Vector2.ZERO, false],
	["prop_brazier", Vector2(-2.5, -2), -1, Vector2(4, 4), false],
	["prop_lava_pool", Vector2(-5.5, -6), -1, Vector2(16, 8), false],
	["prop_log", Vector2(6, -1), -1, Vector2.ZERO, true],
	["prop_bones", Vector2(-5, -2), -1, Vector2.ZERO, true],
	["prop_bones", Vector2(3.5, -1.5), -1, Vector2.ZERO, true],
	["prop_embers", Vector2(-10, -2), -1, Vector2.ZERO, true],
	["prop_lava_rock", Vector2(-9, 1), 0, Vector2.ZERO, true],
	["prop_obsidian", Vector2(9.5, 2), 0, Vector2.ZERO, true],
	["prop_lava_rock", Vector2(5, 3), 0, Vector2.ZERO, true],
]
## The regions with hand-placed decorations.
const DECOR := {&"coral_isles": CORAL_DECOR, &"ember_coast": EMBER_DECOR}

## The other islands share one layout; each entry here names what fills a role.
const SHARED_DECOR: Array = [
	["landmark", Vector2(0, -8), -1, Vector2(44, 18), false],
	["tree", Vector2(-9, -4), -1, Vector2(10, 5), false],
	["tree", Vector2(8.5, -5), -1, Vector2(10, 5), false],
	["tree", Vector2(-3, -12), -1, Vector2(10, 5), false],
	["tree", Vector2(3, -13), -1, Vector2(10, 5), false],
	["tree", Vector2(-7.5, -9.5), -1, Vector2(10, 5), false],
	["rock", Vector2(9, -2), -1, Vector2(14, 8), false],
	["spikes", Vector2(-8, -2), -1, Vector2(12, 6), false],
	["small", Vector2(-2.5, -6), -1, Vector2.ZERO, false],
	["pool", Vector2(-5.5, -6), -1, Vector2.ZERO, true],
	["extra", Vector2(2.5, -5), -1, Vector2(10, 5), false],
	["bush", Vector2(6.5, -9.5), -1, Vector2.ZERO, false],
	["lantern", Vector2(-2.5, -2), -1, Vector2(4, 4), false],
	["log", Vector2(6, -1.5), -1, Vector2.ZERO, false],
	["find", Vector2(-5, -2), -1, Vector2.ZERO, false],
	["find", Vector2(5, -10), -1, Vector2.ZERO, false],
	["rock", Vector2(-9, 2), 0, Vector2.ZERO, true],
	["float", Vector2(9.5, 2), 0, Vector2.ZERO, true],
	["float", Vector2(5, 3), 0, Vector2.ZERO, true],
	["rock", Vector2(-4.5, 3), 0, Vector2.ZERO, true],
]
const LANDMARKS: Array[String] = ["prop_hut", "prop_volcano", "prop_stilt_hut", "prop_lighthouse",
		"prop_igloo", "prop_obelisk"]
const ROLES := {
	&"mangrove_delta": {"landmark": "stilt_hut", "tree": "mangrove_tree", "rock": "mossy_rock", "spikes": "roots",
			"small": "mushrooms", "pool": "bog_pool", "extra": "reeds", "bush": "fern", "lantern": "swamp_lantern",
			"log": "hollow_log", "find": "reeds", "float": "lilypad"},
	&"storm_archipelago": {"landmark": "lighthouse", "tree": "storm_palm", "rock": "wet_boulder", "spikes": "slate_spikes",
			"small": "lightning_rod", "pool": "spark_puddle", "extra": "storm_crystals", "bush": "windshrub",
			"lantern": "storm_lantern", "log": "wreckage", "find": "barrel", "float": "wreckage"},
	&"glacier_shelf": {"landmark": "igloo", "tree": "snow_pine", "rock": "snow_rock", "spikes": "ice_crystals",
			"small": "snowman", "pool": "ice_puddle", "extra": "ice_gem", "bush": "frost_shrub", "lantern": "ice_lantern",
			"log": "snow_logs", "find": "sled", "float": "ice_puddle"},
	&"midnight_trench": {"landmark": "obelisk", "tree": "void_tree", "rock": "rune_rock", "spikes": "void_crystals",
			"small": "glow_mushrooms", "pool": "void_pool", "extra": "void_orb", "bush": "void_coral",
			"lantern": "void_lantern", "log": "anchor", "find": "fishbone", "float": "void_crystals"},
}

## Set before adding to the tree.
var region: RegionData
var layer: TileMapLayer
var spawn_position := Vector2.ZERO
## Bottom-centre of the plot where the player can build a shop.
var shop_position := Vector2.ZERO
## The four shop plots (slots 0-3); slot 0 is shop_position.
var shop_positions: Array[Vector2] = []
## Where the boat is moored: just past the end of the dock (room for a Galleon).
var boat_position := Vector2.ZERO
## The floating market, moored beside the dock.
var market_position := Vector2.ZERO
## Base of the central landmark, where the storehouse is.
var storehouse_position: Vector2:
	get:
		for d in decorations():
			if d["sprite"] in LANDMARKS:
				return d["position"]
		return _decor_position(Vector2(0, -8)).round()
## Camps to sleep, cook and eat at: one by the village, one across the island.
var camp_positions: Array[Vector2] = []
var inn_position := Vector2.ZERO
var neighbour_plots: Array[Vector2] = []
var your_plots: Array[Vector2] = []
var ruin_positions: Array[Vector2] = []
var pond_positions: Array[Vector2] = []
var path_cells: Dictionary = {}  # Vector2i -> true, trodden earth between places
var path_points := PackedVector2Array()  # the same trails, a few pixels apart
var routes: Dictionary = {}  # site -> the footpath from the dock to it
var extra_blocked: Array[Rect2] = []  ## ground others have taken (lava)
var pixel_rect := Rect2(Vector2.ZERO, Vector2(MAP_SIZE * TILE))

var _decor: Array[Dictionary] = []
var atlas: Texture2D  # the generated tiles; water has WATER_FRAMES rows
var _grid: Dictionary = {}  # Vector2i -> Tile
var _dock_start := Vector2i.ZERO


func _ready() -> void:
	if region == null:
		region = GameState.current_region
	add_to_group("island_map")
	_generate_layout()
	_dig_ponds()
	_place_sites()
	layer = TileMapLayer.new()
	layer.tile_set = _build_tileset()
	add_child(layer)
	for cell: Vector2i in _grid:
		layer.set_cell(cell, 0, Vector2i(int(_grid[cell]), 0))
	var ground := GroundArt.new()
	ground.map = self
	add_child(ground)


## The tile at a map cell (outside the map is open sea).
func tile_at(cell: Vector2i) -> Tile:
	return _grid.get(cell, Tile.DEEP)


## This region's decorations on the right kind of ground. Coral Isles and Ember
## Coast have hand-placed lists; the shared layout moves a piece to the nearest
## free spot when this island's shape differs (and drops it if there is none).
func decorations() -> Array[Dictionary]:
	if not _decor.is_empty():
		return _decor
	var roles: Dictionary = ROLES.get(region.id, {})
	for d: Array in (SHARED_DECOR if not roles.is_empty() else DECOR.get(region.id, [])):
		var off: Vector2 = d[1]
		var half_w: float = (d[3] as Vector2).x / 2.0
		if not roles.is_empty():
			off = _free_spot(off, half_w, d[2])
		if off == Vector2.INF or not _fits(off, half_w, d[2]):
			continue
		var sprite: String = d[0] if roles.is_empty() else "prop_%s" % roles[d[0]]
		_decor.append({"sprite": sprite, "position": _decor_position(off).round(), "solid": d[3], "flat": d[4]})
	_scatter()
	return _decor


## Two freshwater pools inland, shallow enough to fish from the bank.
func _dig_ponds() -> void:
	var middle := Vector2(MAP_SIZE) / 2.0
	pond_positions = []
	for off: Vector2 in [Vector2(-13, -5), Vector2(13, -10)]:
		var heart := middle + off
		for y in range(-6, 7):
			for x in range(-8, 9):
				var cell := Vector2i(heart) + Vector2i(x, y)
				var d := Vector2(x / 1.4, y).length() + 0.5 * sin(x * 1.3 + y * 0.9 + region.island_seed)
				if d < 3.6:
					_grid[cell] = Tile.SHALLOW
				elif d < 5.0 and int(_grid[cell]) == Tile.GRASS:
					_grid[cell] = Tile.SAND
		pond_positions.append(heart * TILE)


func _plots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if inn_position != Vector2.ZERO:
		out.append(inn_position)
	out.append_array(neighbour_plots)
	out.append_array(your_plots)
	return out


## Camps, the inn, building plots and ruins, spread across the island.
func _place_sites() -> void:
	var middle := Vector2(MAP_SIZE) / 2.0 * TILE
	camp_positions = []
	neighbour_plots = []
	your_plots = []
	ruin_positions = []
	inn_position = Vector2.ZERO
	camp_positions.append(_land_near(_decor_position(Vector2(-14, -9))))
	camp_positions.append(_land_near(middle + Vector2(-90, -240)))
	inn_position = _land_near(_decor_position(Vector2(15, -11)))
	for at: Vector2 in [Vector2(-60, -40), Vector2(40, -90), Vector2(330, 40)]:
		neighbour_plots.append(_land_near(middle + at))
	for at: Vector2 in [Vector2(-330, 30), Vector2(90, -190)]:
		your_plots.append(_land_near(middle + at))
	for at: Vector2 in [Vector2(-360, -120), Vector2(360, -110), Vector2(40, -300)]:
		ruin_positions.append(_land_near(middle + at))
	_tread_paths()


## Footpaths from the dock to everywhere worth walking to.
func _tread_paths() -> void:
	path_cells = {}
	path_points = PackedVector2Array()
	var hub := _decor_position(Vector2(0, -6))
	routes = {hub: _path(spawn_position, hub)}
	# Each place joins the nearest one already on a path.
	var joined: Array[Vector2] = [hub]
	var waiting: Array[Vector2] = camp_positions + _plots() + ruin_positions
	while not waiting.is_empty():
		var best := [INF, hub, waiting[0]]
		for p in waiting:
			for q in joined:
				if p.distance_to(q) < float(best[0]):
					best = [p.distance_to(q), q, p]
		routes[best[2]] = (routes[best[1]] as PackedVector2Array) + _path(best[1], best[2])
		joined.append(best[2])
		waiting.erase(best[2])


func _path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var from := path_points.size()
	var bend := (b - a).orthogonal().normalized() * 22.0
	var steps := int(a.distance_to(b) / 4.0) + 1
	for i in steps + 1:
		var t := float(i) / steps
		var at := a.lerp(b, t) + bend * sin(t * TAU)
		path_cells[Vector2i(at / TILE)] = true
		path_points.append(at.round())
	return path_points.slice(from)


## The first spot at or around `at` with dry ground all round a camp.
func _land_near(at: Vector2) -> Vector2:
	for ring in 40:
		for i in maxi(1, ring * 6):
			var p := at + Vector2.from_angle(TAU * i / maxf(1.0, ring * 6.0)) * ring * 8.0
			var clear := true
			for off: Vector2i in [Vector2i(-3, -2), Vector2i(3, -2), Vector2i(-3, 1), Vector2i(3, 1), Vector2i(0, 0)]:
				var cell := Vector2i(p / TILE) + off
				clear = clear and tile_at(cell) in [Tile.SAND, Tile.GRASS]
			# Out in the open: nothing hand-placed or for sale crowding it.
			for d: Array in DECOR.get(region.id, SHARED_DECOR):
				clear = clear and p.distance_to(_decor_position(d[1])) > 56.0
			for shop in shop_positions:
				clear = clear and p.distance_to(shop) > 80.0
			for other: Vector2 in camp_positions + _plots() + ruin_positions:
				clear = clear and p.distance_to(other) > 90.0
			if clear:
				return p.round()
	return at.round()


## Trees, rocks and bushes over the rest of the island, the same every visit.
## The village by the dock, the camps and the middle of each clearing stay open.
func _scatter() -> void:
	var kinds: Array = []  # [sprite, solid base, drawn flat, weight]
	var roles: Dictionary = ROLES.get(region.id, {})
	if not roles.is_empty():
		kinds = [["prop_%s" % roles["tree"], Vector2(10, 5), false, 40], ["prop_%s" % roles["rock"], Vector2(14, 8), false, 14],
				["prop_%s" % roles["bush"], Vector2.ZERO, false, 24], ["prop_%s" % roles["small"], Vector2.ZERO, false, 14],
				["prop_%s" % roles["log"], Vector2.ZERO, false, 8]]
	elif region.id == &"ember_coast":
		kinds = [["prop_deadtree", Vector2(10, 5), false, 36], ["prop_lava_rock", Vector2(14, 8), false, 16],
				["prop_obsidian", Vector2(12, 6), false, 14], ["prop_deadbush", Vector2.ZERO, false, 24], ["prop_bones", Vector2.ZERO, true, 10]]
	else:
		kinds = [["prop_palm", Vector2(8, 5), false, 40], ["prop_rock", Vector2(12, 6), false, 12],
				["prop_bush", Vector2.ZERO, false, 30], ["prop_boulders", Vector2(16, 8), false, 6], ["prop_shells", Vector2.ZERO, true, 12]]
	var total := 0
	for k: Array in kinds:
		total += int(k[3])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("scatter/%s/%d" % [region.id, region.island_seed])
	var village := Rect2(spawn_position + Vector2(-190, -260), Vector2(380, 300))
	var placed: Array[Vector2] = []
	for d in _decor:
		placed.append(d["position"])
	var middle := Vector2(MAP_SIZE) / 2.0 * TILE
	var span := (ISLAND_RADIUS + 3.0) * TILE
	var sites: Array[Vector2] = camp_positions + _plots() + ruin_positions
	var groves: Array[Vector2] = []
	while groves.size() < 22:
		var at := middle + Vector2(rng.randf_range(-span * 1.3, span * 1.3), rng.randf_range(-span, span))
		if depth_at_cell(at) == -1 and not village.has_point(at):
			groves.append(at)
		elif rng.randf() < 0.02:
			break
	var count := 0
	for attempt in 5000:
		if count >= 260:
			break
		# Most things grow in groves; the rest stand on their own.
		var at := middle + Vector2(rng.randf_range(-span * 1.35, span * 1.35), rng.randf_range(-span, span))
		if attempt % 4 != 0 and not groves.is_empty():
			at = groves[attempt % groves.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 62.0)
		at = at.round()
		var roll := rng.randi_range(0, total - 1)
		if village.has_point(at) or depth_at_cell(at) != -1 or path_cells.has(Vector2i(at / TILE)):
			continue
		if depth_at_cell(at + Vector2(-14, 2)) != -1 or depth_at_cell(at + Vector2(14, 2)) != -1:
			continue
		# Nothing on a site, or tall enough in front of one to hide it.
		if sites.any(func(c: Vector2) -> bool: return at.distance_to(c) < 56.0 or Rect2(c + Vector2(-50, -34), Vector2(100, 108)).has_point(at)) \
				or placed.any(func(q: Vector2) -> bool: return at.distance_to(q) < 27.0):
			continue
		for k: Array in kinds:
			roll -= int(k[3])
			if roll < 0:
				_decor.append({"sprite": k[0], "position": at, "solid": k[1], "flat": k[2]})
				break
		placed.append(at)
		count += 1


## depth_at from the layout alone (usable before the tiles are laid).
func depth_at_cell(world: Vector2) -> int:
	var t := tile_at(Vector2i(world / TILE))
	return 1 if t == Tile.DEEP else 0 if t == Tile.SHALLOW else -1


func _decor_position(off: Vector2) -> Vector2:
	return (Vector2(_dock_start) + off) * TILE


func _fits(off: Vector2, half_w: float, depth: int) -> bool:
	var at := _decor_position(off)
	return depth_at(at + Vector2(-half_w, -2)) == depth and depth_at(at + Vector2(half_w, -2)) == depth


## The nearest half-tile to `wanted` that is the right ground and clear of shop
## plots, the dock and the decorations already placed.
func _free_spot(wanted: Vector2, half_w: float, depth: int) -> Vector2:
	var best := Vector2.INF
	for dx in range(-6, 7):
		for dy in range(-6, 7):
			var off := wanted + Vector2(dx, dy) * 0.5
			if off.distance_to(wanted) >= best.distance_to(wanted) or not _fits(off, half_w, depth):
				continue
			var at := _decor_position(off)
			if absf(at.x - spawn_position.x) < 2.0 * TILE and at.y > (_dock_start.y - 3) * TILE:
				continue
			if shop_positions.any(func(p: Vector2) -> bool: return Rect2(p - Vector2(36, 40), Vector2(72, 56)).has_point(at)):
				continue
			if _decor.any(func(o: Dictionary) -> bool: return at.distance_to(o["position"]) < 20.0):
				continue
			best = off
	return best


## Ground taken up by solid things, with a little room around them.
func blocked_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for d: Dictionary in decorations():
		var solid: Vector2 = d["solid"]
		if solid != Vector2.ZERO:
			out.append(Rect2((d["position"] as Vector2) + Vector2(-solid.x / 2.0, -solid.y), solid).grow(5.0))
	for p in shop_positions:  # building plots
		out.append(Rect2(p + Vector2(-28, -18), Vector2(56, 22)))
	for p in camp_positions:
		out.append(Rect2(p + Vector2(-30, -20), Vector2(60, 28)))
	for p in _plots():
		out.append(Rect2(p + Vector2(-30, -26), Vector2(60, 32)))
	for p in ruin_positions:
		out.append(Rect2(p + Vector2(-24, -16), Vector2(48, 18)))
	out.append_array(extra_blocked)
	return out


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
	var seed_a := float(region.island_seed) * 1.7
	var seed_b := float(region.island_seed) * 2.3
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var off := Vector2(x, y) + Vector2(0.5, 0.5) - center
			var d := Vector2(off.x / 1.35, off.y).length()
			var a := off.angle()
			var radius := ISLAND_RADIUS + 2.8 * sin(3.0 * a + seed_a) + 1.8 * sin(5.0 * a + 1.0 + seed_b) \
					+ 0.8 * sin(9.0 * a + seed_a * 0.5)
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
	_level_village(shore_y)
	for i in DOCK_LENGTH:
		_grid[Vector2i(DOCK_X - 1, shore_y + i)] = Tile.DOCK
		_grid[Vector2i(DOCK_X, shore_y + i)] = Tile.DOCK
	_dock_start = Vector2i(DOCK_X, shore_y)
	spawn_position = Vector2(DOCK_X * TILE + TILE / 2.0, (shore_y - 1) * TILE + TILE / 2.0)
	boat_position = Vector2(DOCK_X * TILE, (shore_y + DOCK_LENGTH) * TILE + 16.0)
	market_position = Vector2(DOCK_X * TILE + 58.0, (shore_y + 3) * TILE)
	shop_position = Vector2((DOCK_X - 5) * TILE + TILE / 2.0, (shore_y - 3) * TILE + TILE)
	shop_positions = [
		shop_position,
		Vector2((DOCK_X + 5) * TILE + TILE / 2.0, (shore_y - 3) * TILE + TILE),
		Vector2((DOCK_X - 5) * TILE + TILE / 2.0, (shore_y - 8) * TILE + TILE),
		Vector2((DOCK_X + 5) * TILE + TILE / 2.0, (shore_y - 8) * TILE + TILE),
	]


## The coast may curve, but the village behind the dock is always dry, with
## shallows round whatever had to be filled in.
func _level_village(shore_y: int) -> void:
	var filled: Array[Vector2i] = []
	for y in range(shore_y - 11, shore_y):
		for x in range(DOCK_X - 9, DOCK_X + 10):
			var cell := Vector2i(x, y)
			if int(_grid[cell]) in [Tile.DEEP, Tile.SHALLOW]:
				_grid[cell] = Tile.SAND
				filled.append(cell)
	for cell in filled:
		for y in range(-3, 4):
			for x in range(-3, 4):
				if int(_grid[cell + Vector2i(x, y)]) == Tile.DEEP:
					_grid[cell + Vector2i(x, y)] = Tile.SHALLOW


# --- Placeholder tileset -----------------------------------------------------

func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()

	var src := TileSetAtlasSource.new()
	atlas = ImageTexture.create_from_image(_make_atlas())
	src.texture = atlas
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)

	var half := TILE / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	for i in 5:
		src.create_tile(Vector2i(i, 0))
	for t: int in [Tile.DEEP, Tile.SHALLOW]:  # water frames are stacked downwards
		src.set_tile_animation_columns(Vector2i(t, 0), 1)
		src.set_tile_animation_frames_count(Vector2i(t, 0), WATER_FRAMES)
		for f in WATER_FRAMES:
			src.set_tile_animation_frame_duration(Vector2i(t, 0), f, 0.25)
	# Water blocks walking; sand, grass and the dock do not.
	for t: int in [Tile.DEEP, Tile.SHALLOW]:
		var td := src.get_tile_data(Vector2i(t, 0), 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, square)
	return ts


func _make_atlas() -> Image:
	var img := Image.create(TILE * 5, TILE * WATER_FRAMES, false, Image.FORMAT_RGBA8)
	var r := region
	# Water is nearly flat: its movement comes from the Sea drawn over it.
	_paint(img, Tile.DEEP, r.deep, [r.deep_accent, r.deep_dark], 0.025)
	_paint(img, Tile.SHALLOW, r.shallow, [r.shallow_accent, r.shallow_dark], 0.025)
	_paint(img, Tile.SAND, r.sand, [r.sand_accent, r.sand_light], 0.1)
	_paint(img, Tile.GRASS, r.ground, [r.ground_light, r.ground_dark], 0.14)
	_paint(img, Tile.DOCK, Color("#8b5a2b"), [Color("#a8743c")], 0.05)
	# Every animation frame is the same still water.
	for t in [Tile.DEEP, Tile.SHALLOW]:
		var still := img.get_region(Rect2i(t * TILE, 0, TILE, TILE))
		for f in WATER_FRAMES:
			img.blit_rect(still, Rect2i(0, 0, TILE, TILE), Vector2i(t * TILE, f * TILE))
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

class_name Townsfolk
extends Node
## Fills an island with people: strollers, shore and boat fishers, the auction
## house, and every so often a thief.

const STROLLERS := 6  # spread over a big island
const SHORE_FISHERS := 2
const BOAT_FISHERS := 1
const THIEF_WAIT := Vector2(150.0, 300.0)  # seconds of free play between thieves
const THIEF_MIN_COINS := 60

## Tests turn this off.
static var thieves_enabled := true

var map: IslandMap
var player: Player
var blocked: Array[Rect2] = []
var _thief_in := 0.0
var _parent: Node


func populate(parent: Node) -> Array[Node]:
	_parent = parent
	_thief_in = randf_range(THIEF_WAIT.x, THIEF_WAIT.y)
	blocked = map.blocked_rects()
	var out: Array[Node] = []
	var region := map.region.id
	var rng := Town.rng_for(region, "people")
	var taken: Array[Vector2] = [map.spawn_position, map.storehouse_position, map.boat_position, map.market_position]
	taken.append_array(map.camp_positions)
	taken.append_array(map.your_plots)

	var house := AuctionHouse.new()
	house.region_id = region
	house.position = _auction_spot(rng)
	taken.append(house.position)
	blocked.append(Rect2(house.position + Vector2(-36, -30), Vector2(72, 58)))
	out.append(house)

	var names := Town.name_pool()
	var land := _cells(func(p: Vector2) -> bool: return _land(p))
	var shores := _shores()
	var waters := _cells(func(p: Vector2) -> bool: return _open_water(p))
	var index := 0
	var back := 3 if region == Story.REGION and Story.flag("bell") else 0  # people come home
	for spec: Array in [[Islander.Job.STROLL, STROLLERS + back, land], [Islander.Job.SHORE, SHORE_FISHERS, shores],
			[Islander.Job.BOAT, BOAT_FISHERS, waters]]:
		for i in int(spec[1]):
			var choices: Array = spec[2]
			var spot: Variant = null
			for attempt in 80:
				if choices.is_empty():
					break
				var c: Variant = choices[rng.randi_range(0, choices.size() - 1)]
				var at: Vector2 = c[0] if c is Array else c
				if taken.all(func(t: Vector2) -> bool: return t.distance_to(at) > 70.0):
					spot = c
					break
			if spot == null:
				continue
			var p := Islander.new()
			p.job = spec[0]
			p.id = "%s#%d" % [region, index]
			p.who = names.pop_at(rng.randi_range(0, names.size() - 1))
			p.look = Town.look(rng)
			p.region_id = region
			p.map = map
			p.blocked = blocked
			if spot is Array:
				p.position = spot[0]
				p.facing = spot[1]
			else:
				p.position = spot
				if p.job == Islander.Job.BOAT:  # facing out to sea
					var away: Vector2 = p.position - map.pixel_rect.get_center()
					p.facing = Vector2(signf(away.x), 0) if absf(away.x) > absf(away.y) else Vector2(0, signf(away.y))
			taken.append(p.position)
			parent.add_child(p)
			out.append(p)
			index += 1
	parent.add_child(house)
	return out


func _land(p: Vector2) -> bool:
	for off: Vector2 in [Vector2(-8, -4), Vector2(8, -4), Vector2(0, 4)]:
		if map.depth_at(p + off) != -1:
			return false
	return not blocked.any(func(r: Rect2) -> bool: return r.has_point(p))


## Water clear of the shore, for a rowboat and its line.
func _open_water(p: Vector2) -> bool:
	for off: Vector2 in [Vector2.ZERO, Vector2(-48, 0), Vector2(48, 0), Vector2(0, -40), Vector2(0, 40)]:
		if map.depth_at(p + off) < 0:
			return false
	var near := p.distance_to(map.pixel_rect.get_center())
	return near < (IslandMap.ISLAND_RADIUS + 14.0) * IslandMap.TILE and absf(p.x - map.spawn_position.x) > 70.0


func _cells(ok: Callable) -> Array:
	var out := []
	for y in range(0, IslandMap.MAP_SIZE.y, 2):
		for x in range(0, IslandMap.MAP_SIZE.x, 2):
			var p := Vector2(x, y) * IslandMap.TILE + Vector2(8, 8)
			if ok.call(p):
				out.append(p)
	return out


## [spot, facing] pairs: dry ground with water a few steps ahead.
func _shores() -> Array:
	var out := []
	for p: Vector2 in _cells(func(at: Vector2) -> bool: return _land(at)):
		for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
			if map.depth_at(p + dir * 24.0) >= 0 and map.depth_at(p + dir * 46.0) >= 0:
				out.append([p, dir])
				break
	return out


## Open ground for the podium and its audience, away from the buildings.
func _auction_spot(rng: RandomNumberGenerator) -> Vector2:
	var keep: Array[Vector2] = map.shop_positions.duplicate()
	keep.append(map.storehouse_position)
	var best := map.spawn_position
	var best_clear := -INF
	for p: Vector2 in _cells(func(at: Vector2) -> bool: return _land(at)):
		var free := true
		for off: Vector2 in [Vector2(-36, -24), Vector2(36, -24), Vector2(-36, 24), Vector2(36, 24)]:
			free = free and _land(p + off)
		if not free or map.camp_positions.any(func(c: Vector2) -> bool: return p.distance_to(c) < 100.0):
			continue
		var clear := INF
		for k in keep:
			clear = minf(clear, p.distance_to(k + Vector2(0, -16)))
		clear = minf(clear, 90.0) - p.distance_to(map.spawn_position) * 0.05 + rng.randf()
		if absf(p.x - map.spawn_position.x) < 70.0:
			clear -= 40.0  # off the path down to the dock
		if clear > best_clear:
			best_clear = clear
			best = p
	return best


func _process(delta: float) -> void:
	if not thieves_enabled or GameState.modal_open or GameState.tutorial_step >= 0 and GameState.tutorial_step < 11:
		return
	if player.indoors != null or player.aboard != null or player.fishing.blocks_movement():
		return
	if not get_tree().get_nodes_in_group("thief").is_empty():
		return
	_thief_in -= delta
	if _thief_in > 0.0:
		return
	_thief_in = randf_range(THIEF_WAIT.x, THIEF_WAIT.y)
	if Inventory.carried_count() > 0 or GameState.gold >= THIEF_MIN_COINS:
		spawn_thief()


## Sends a thief in from a little way off (null if there is no ground for one).
func spawn_thief() -> Thief:
	for i in 60:
		var p := player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(90.0, 150.0)
		if not _land(p):
			continue
		var t := Thief.new()
		t.map = map
		t.player = player
		t.blocked = blocked
		t.position = p
		_parent.add_child(t)
		return t
	return null

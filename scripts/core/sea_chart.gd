class_name SeaChart
## One sea. Every island has a place on it; you only ever have the nearest one
## loaded, and as you row past halfway the next one takes over. Out there the
## water looks the same from both, so nothing shows.

const SCALE := 24.0       ## world pixels per unit of the chart (RegionData.map_pos)
const MARGIN := 1500.0    ## how far past the outermost islands you may go
const OVERLAP := 150.0    ## how far past halfway before the hand-over


static func pos(r: RegionData) -> Vector2:
	return r.map_pos * SCALE


## The middle of an island's own map.
static func centre() -> Vector2:
	return Vector2(IslandMap.MAP_SIZE * IslandMap.TILE) / 2.0


static func to_world(local: Vector2) -> Vector2:
	return pos(GameState.current_region) + local - centre()


static func to_local(world: Vector2) -> Vector2:
	return world - pos(GameState.current_region) + centre()


static func nearest(world: Vector2) -> RegionData:
	var best: RegionData = GameState.current_region
	for id: StringName in GameState.regions:
		var r: RegionData = GameState.regions[id]
		if world.distance_to(pos(r)) < world.distance_to(pos(best)):
			best = r
	return best


static func bounds() -> Rect2:
	var box := Rect2(pos(GameState.current_region), Vector2.ZERO)
	for id: StringName in GameState.regions:
		box = box.expand(pos(GameState.regions[id]))
	return box.grow(MARGIN)


## The other island's waters that would take over at `local`, or null.
static func handover(local: Vector2) -> RegionData:
	var world := to_world(local)
	var next := nearest(world)
	var here := GameState.current_region
	if next == here or world.distance_to(pos(next)) + OVERLAP > world.distance_to(pos(here)):
		return null
	return next if GameState.region_lock_reason(next) == "" else null


## Why the boat may not go to `local` ("" = it may).
static func blocker(local: Vector2) -> String:
	var world := to_world(local)
	if not bounds().has_point(world):
		return "The sea runs wild beyond here. Turn back."
	var next := nearest(world)
	if next == GameState.current_region:
		return ""
	var why := GameState.region_lock_reason(next)
	if why == "":
		return ""
	var there := next.display_name if next.id in GameState.discovered_regions else "those waters"
	return "Rough currents guard %s. %s." % [there, why]


## The island most nearly ahead of you, and how to say where it is.
static func ahead(local: Vector2, facing: Vector2) -> String:
	var world := to_world(local)
	var best: RegionData = null
	var score := 0.5
	for id: StringName in GameState.regions:
		var r: RegionData = GameState.regions[id]
		var dot := (pos(r) - world).normalized().dot(facing)
		if r != GameState.current_region and dot > score:
			score = dot
			best = r
	if best == null:
		return "Open sea"
	var there := best.display_name if best.id in GameState.discovered_regions else "Uncharted island"
	return "%s ahead, %d m" % [there, roundi(world.distance_to(pos(best)) / 40.0) * 10]

extends Node
## Boarding, rowing, fishing from the boat and stepping off.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	await _wait(frames)
	Input.action_release(action)
	await _wait(2)


func _ready() -> void:
	SaveSystem.enabled = false
	Settings.enabled = false
	GameState.sea_events_enabled = false
	WorldState.discovery_enabled = false
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(5)
	var player := main.get_node("Player") as Player
	var map := get_tree().get_first_node_in_group("island_map") as IslandMap
	var boat: Boat
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Boat:
			boat = n

	for tier in 4:
		GameState.boat = load("res://data/boats/%s.tres" % Boat.SPRITES[tier])
		_check(player.can_float(map.boat_position), "the %s floats at its mooring" % Boat.SPRITES[tier])
	GameState.boat = load("res://data/boats/rowboat.tres")

	player.global_position = boat.global_position + Vector2(0, -20)
	await _wait(5)
	_check(player.interact_prompt().begins_with("Board"), "standing on the dock offers boarding")
	await _hold("interact", 3)
	_check(player.aboard == boat and not boat.visible, "[F] boards")
	_check(player.interact_prompt() == "Get off", "beside the dock [F] gets off")

	var from := player.global_position
	await _hold("move_down", 180)
	_check(player.global_position.y > from.y + 100.0, "rowing moves out to sea (%d px)" % (player.global_position.y - from.y))
	_check(map.depth_at(player.global_position) == 1, "out in deep water")
	_check(player.interact_prompt() == "Sail to another region", "open water [F] offers travel")

	var fisher := player.get_node("FishingController") as FishingController
	await _hold("action", 40)
	await _wait(60)
	_check(fisher.state in [FishingController.State.WAITING, FishingController.State.BITE], "a cast from the boat lands")
	var at_cast := player.global_position
	await _hold("move_up", 20)
	_check(player.global_position == at_cast, "the boat holds still while fishing")
	fisher.set("state", FishingController.State.IDLE)

	# The boat never runs onto land, from any side of the island.
	var centre := map.pixel_rect.get_center()
	var clean := true
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		# start out at sea, just off that side of the island
		var off := (IslandMap.ISLAND_RADIUS * (1.35 if dir.x != 0.0 else 1.0) + 10.0) * IslandMap.TILE
		player.global_position = centre + dir * off
		var key := "move_up" if dir == Vector2.DOWN else "move_down" if dir == Vector2.UP else "move_left" if dir == Vector2.RIGHT else "move_right"
		await _hold(key, 400)
		if map.depth_at(player.global_position) < 0 or player.global_position.distance_to(centre) > off - 1.0:
			clean = false
	_check(clean, "rowing at the island stops at the shore")
	await _hold("move_left", 1200)
	_check(SeaChart.bounds().has_point(SeaChart.to_world(player.global_position)), "and never leaves the sea")

	player.global_position = map.boat_position + Vector2(0, 8)
	await _wait(3)
	await _hold("interact", 3)
	_check(player.aboard == null and boat.visible, "[F] near the dock gets off")
	_check(map.depth_at(player.global_position) == -1, "and puts you on dry footing")
	_check(boat.global_position.distance_to(map.boat_position + Vector2(0, 8)) < 2.0, "the boat stays where you left it")

	player.board(boat)
	GameState.boat = load("res://data/boats/skiff.tres")
	GameState.rod = GameState.rods[4]
	var ember: RegionData = GameState.regions[&"ember_coast"]
	GameState.discovered_regions.append(ember.id)  # found on a chart; discovery is off here
	_check(GameState.travel_to(&"ember_coast"), "sail to Ember Coast from the boat")
	await get_tree().create_timer(1.6).timeout
	_check(player.aboard == null and map != get_tree().get_first_node_in_group("island_map"), "sailing puts you ashore in the new region")

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

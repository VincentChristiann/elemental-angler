extends Node
## One sea: rowing from island to island, and being turned back from waters
## you are not ready for.

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_failed += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	SaveSystem.enabled = false
	Settings.enabled = false
	Townsfolk.thieves_enabled = false
	GameState.sea_events_enabled = false
	WorldState.discovery_enabled = false
	GameState.tutorial_step = -1
	GameState.reset()
	Inventory.reset()
	seed(3)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	for popup in main.find_children("*", "QuestDialog", true, false):
		popup.visible = false
	GameState.modal_open = false
	var player: Player = main.player
	var coral: RegionData = GameState.regions[&"coral_isles"]
	var ember: RegionData = GameState.regions[&"ember_coast"]
	var boat := get_tree().get_first_node_in_group("boat") as Boat
	player.board(boat, true)
	WorldState.set_weather(&"clear", 99.0)

	# The rowboat is turned back short of Ember Coast.
	var east := (SeaChart.pos(ember) - SeaChart.pos(coral)).normalized()
	var half := SeaChart.pos(coral).distance_to(SeaChart.pos(ember)) / 2.0
	_check(SeaChart.blocker(SeaChart.centre() + east * (half - 60.0)) == "", "open water up to halfway")
	_check(SeaChart.blocker(SeaChart.centre() + east * (half + 60.0)).contains("Skiff"), "a rowboat may not cross: it needs the Skiff")
	_check(SeaChart.blocker(SeaChart.centre() + Vector2(-9000, 0)) != "", "there is an edge to the sea")

	# Far out there is still sea to float on, with no wall at the old map edge.
	var out := SeaChart.centre() + east * 1350.0 + Vector2(0, 200)
	_check(player.can_float(out), "the boat floats past the old edge of the map")
	player.global_position = out
	player.snap_camera()
	await _frames(20)
	_check(player.camera.limit_right > 50000, "and the camera follows")

	# With the Skiff you row on into Ember Coast, with no menu and no fade.
	for b in GameState.boats:
		if b.tier == 1:
			GameState.boat = b
	var weather := WorldState.weather
	var target := SeaChart.centre() + east * (half + SeaChart.OVERLAP)
	var world := SeaChart.to_world(target)
	player.global_position = target
	await _frames(5)
	_check(GameState.current_region == ember, "you cross into the next island's waters")
	_check(player.aboard != null, "still in your boat")
	_check(WorldState.weather == weather, "and the same weather")
	var apart := 100000.0
	for a: RegionData in GameState.regions.values():
		for b: RegionData in GameState.regions.values():
			if a != b:
				apart = minf(apart, SeaChart.pos(a).distance_to(SeaChart.pos(b)))
	_check(apart / 2.0 > GroundArt.OCEAN_FULL + 100.0, "every hand-over happens in open ocean colour (%d px apart at least)" % apart)
	_check(SeaChart.to_world(player.global_position).distance_to(world) < 4.0, "at the same spot on the sea")
	_check(&"ember_coast" in GameState.discovered_regions, "and you have discovered it")
	var live := get_tree().get_nodes_in_group("island_map").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_check(live.size() == 1 and (live[0] as IslandMap).region == ember, "the new island is there, the old one gone")
	await _frames(30)
	_check(GameState.current_region == ember, "it does not flip back and forth")
	Input.action_press("move_right")
	var from := player.global_position
	await _frames(60)
	Input.action_release("move_right")
	_check(player.global_position.x > from.x + 40.0, "and you keep rowing")

	# Salvage out at sea.
	var finds := get_tree().get_nodes_in_group("sea_find").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_check(finds.size() >= 4, "wrecks and crates adrift (%d)" % finds.size())
	var gold := GameState.gold
	player.global_position = (finds[0] as Node2D).position + Vector2(12, 0)
	await _frames(2)
	_check(player.interact_prompt().begins_with("Salvage") or player.interact_prompt().begins_with("Haul"), "row up to one to salvage it")
	player._interact_aboard()
	_check(GameState.gold > gold, "it pays")

	print("RESULT: %s" % ("OK" if _failed == 0 else "%d FAILED" % _failed))
	get_tree().quit(_failed)

extends Node
## Headless smoke test. Run from the project root:
##   godot --headless --fixed-fps 60 res://tests/smoke_test.tscn
## Exits 0 on success, 1 on failure.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _ready() -> void:
	SaveSystem.enabled = false  # tests must never touch the player's save
	GameState.sea_events_enabled = false
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(3)
	var player: Player = main.get_node("Player") as Player
	var map: IslandMap = get_tree().get_first_node_in_group("island_map") as IslandMap
	var fisher: FishingController = player.fishing

	# Data
	var fish := FishDatabase.for_region(&"coral_isles", Rarity.Type.MYTHIC)
	_check(fish.size() == 4, "4 Coral Isles fish loaded (got %d)" % fish.size())
	_check(Element.matchup(Element.Type.FIRE, Element.Type.ICE) == 1.5, "Fire rod beats Ice fish 1.5x")
	_check(Element.matchup(Element.Type.FIRE, Element.Type.WATER) == 0.6, "Fire rod loses to Water fish 0.6x")
	_check(Element.matchup(Element.NONE, Element.Type.WATER) == 1.0, "No-element rod is neutral")
	_check(map.depth_at(player.global_position) == -1, "player spawns on land")

	# Pick distribution sanity: only common fish in the shallows most of the time.
	var counts := {}
	for i in 2000:
		var f := fisher.pick_fish(0)
		counts[f.id] = int(counts.get(f.id, 0)) + 1
	_check(counts.has(&"ripple_guppy") and int(counts[&"ripple_guppy"]) > 1000, "shallows are mostly Common fish %s" % str(counts))

	# Walking south down the dock into the sea must be stopped at the dock's end or water.
	Input.action_press("move_down")
	await _wait(60 * 12)
	Input.action_release("move_down")
	GameState.gold = 0
	_check(map.depth_at(player.global_position) == -1, "player never ends up in water")
	_check(player.facing == Vector2.DOWN, "player faces down after walking down")

	# Full fishing cycle with a bot.
	var caught := [0]
	fisher.fish_landed.connect(func(_f: FishData) -> void: caught[0] += 1)
	GameState.rod = GameState.rods[4]  # strong enough to land anything the shallows throw at the bot
	var lost: Array[String] = []
	fisher.fish_lost.connect(func(r: String) -> void: lost.append(r))
	Input.action_press("action")           # start charging
	await _wait(60)
	_check(fisher.state == FishingController.State.CHARGING, "holding action charges a cast")
	Input.action_release("action")
	await _wait(2)
	_check(fisher.state == FishingController.State.FLIGHT, "release throws the bobber")
	await _wait(60)
	_check(fisher.state == FishingController.State.WAITING, "bobber lands in water and waits")
	var guard := 0
	while fisher.state == FishingController.State.WAITING and guard < 60 * 10:
		await get_tree().process_frame
		guard += 1
	_check(fisher.state == FishingController.State.BITE, "a fish bites")
	Input.action_press("action")           # hook
	await _wait(2)
	_check(fisher.state == FishingController.State.REELING, "pressing in the window hooks the fish")
	# Reel bot: hold when below the zone centre, release when above.
	guard = 0
	while fisher.state == FishingController.State.REELING and guard < 60 * 120:
		if fisher.tension < fisher.zone_center:
			Input.action_press("action")
		else:
			Input.action_release("action")
		await get_tree().process_frame
		guard += 1
	Input.action_release("action")
	_check(caught[0] == 1, "bot lands the fish (lost: %s)" % str(lost))
	_check(Inventory.catches.size() == 1, "catch is in the tank")
	_check(Inventory.essence_of(Element.Type.WATER) > 0, "essence was banked")

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

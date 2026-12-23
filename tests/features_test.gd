extends Node
## Fish weights, the weight tournament, Ice Path, Lava Step and migrations.

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_failed += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _power(id: StringName, element: int) -> void:
	GameState.unlocked_powers.append(id)
	GameState.active_elements.append(element)


func _ready() -> void:
	SaveSystem.enabled = false
	Settings.enabled = false
	Townsfolk.thieves_enabled = false
	GameState.sea_events_enabled = false
	WorldState.discovery_enabled = false
	GameState.tutorial_step = -1
	GameState.reset()
	Inventory.reset()
	seed(4)

	var guppy: FishData = load("res://data/fish/ripple_guppy.tres")
	var rec := CatchRecord.new(guppy, 1)
	rec.size = 1.0
	_check(is_equal_approx(rec.weight_kg(), 1.0), "a typical common fish weighs 1 kg")
	rec.variant = &"giant"
	_check(rec.weight_kg() > 2.0, "a giant weighs more")

	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	var player: Player = main.get_node("Player")
	var map: IslandMap = player.ice.map
	for popup in main.find_children("*", "QuestDialog", true, false):
		popup.visible = false
	GameState.modal_open = false

	# Ice Path: find a dry spot with water to its south and walk out.
	_power(&"ice_path", Element.Type.ICE)
	var shore := Vector2.INF
	for x in IslandMap.MAP_SIZE.x:
		for y in range(IslandMap.MAP_SIZE.y - 6, 0, -1):
			var at := Vector2(x, y) * IslandMap.TILE + Vector2(8, 8)
			if map.depth_at(at) == -1 and map.depth_at(at + Vector2(0, 48)) >= 0 and map.depth_at(at + Vector2(0, -16)) == -1:
				shore = at
				break
		if shore != Vector2.INF:
			break
	player.global_position = shore
	Input.action_press("power")
	await _frames(2)
	Input.action_release("power")
	_check(player.ice.active(), "[R] starts the Ice Path")
	Input.action_press("move_down")
	await _frames(70)
	Input.action_release("move_down")
	_check(map.depth_at(player.global_position) >= 0, "you can walk out over the water")
	_check(map.depth_at(player.save_position()) == -1, "a save keeps you on dry land")
	player.ice.left = 0.05
	await _frames(10)
	_check(not player.ice.active() and map.depth_at(player.global_position) == -1, "melting puts you back ashore")
	_check(not player.ice.start(player), "it must rest before the next use")
	Input.action_press("move_down")
	await _frames(70)
	Input.action_release("move_down")
	_check(map.depth_at(player.global_position) == -1, "water blocks you again")

	# Migration.
	var school: Migration = null
	for n in main.get_children():
		if n is Migration:
			school = n
	var known := GameState.discovered_regions.size()
	_check(school.begin(), "a school can start offshore")
	player.global_position = school.position
	school._process(0.02)  # before physics pushes a swimmer back ashore
	await _frames(3)
	_check(not school.running, "reaching the school ends it")
	_check(GameState.discovered_regions.size() == known + 1, "following it discovers a region")

	# Lava Step on the Ember Coast.
	GameState.discover_region(&"ember_coast")
	GameState.current_region = GameState.regions[&"ember_coast"]
	main.call("_build_region", Vector2.INF)
	await _frames(10)
	var ring := get_tree().get_first_node_in_group("lava_ring") as LavaRing
	_check(ring != null, "the Ember Coast has a lava ring")
	if ring != null:
		player.global_position = ring.global_position + Vector2(0, LavaRing.OUTER + 14)
		player.snap_camera()
		Input.action_press("move_up")
		await _frames(60)
		Input.action_release("move_up")
		_check(player.global_position.distance_to(ring.global_position) > LavaRing.OUTER - 2, "lava stops you without Lava Step")
		_power(&"lava_step", Element.Type.FIRE)
		await _frames(3)
		Input.action_press("move_up")
		for i in 60:
			await _frames(1)
			if player.global_position.distance_to(ring.global_position) < 8.0:
				break
		Input.action_release("move_up")
		_check(player.global_position.distance_to(ring.global_position) < LavaRing.INNER, "Lava Step crosses it")
		var gold := GameState.gold
		ring.interact(player)
		_check(GameState.gold >= gold + 150 and ring.looted(), "the cache pays once a day")
		GameState.active_elements.clear()
		await _frames(3)
		_check(ring.passable(), "you can always walk back out")

	# --- radar
	var mini := get_tree().get_first_node_in_group("minimap") as Minimap
	await _frames(5)
	var dots := mini.fish_dots()
	_check(mini.visible and dots.size() >= 15, "the radar shows the swimming fish")
	var rarities := {}
	for dot in dots:
		rarities[dot["rarity"]] = true
	_check(rarities.size() >= 3, "rare fish are on it in their own colours")
	_check(dots.any(func(d: Dictionary) -> bool: return not d["catchable"]), "fish beyond your rod are marked")
	mini.cycle()
	_check(mini.radius() == 50.0, "N enlarges it")
	mini.cycle()
	await _frames(2)
	_check(not mini.visible, "and hides it")
	mini.cycle()

	print("RESULT: %s" % ("OK" if _failed == 0 else "%d FAILED" % _failed))
	get_tree().quit(_failed)

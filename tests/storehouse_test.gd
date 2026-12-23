extends Node
## The storehouse: placed on every island, shared tank, catch board and counts.

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _ready() -> void:
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	WorldState.discovery_enabled = false
	Settings.enabled = false
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().physics_frame

	for id: StringName in GameState.regions:
		var map := IslandMap.new()
		map.region = GameState.regions[id]
		add_child(map)
		var at := map.storehouse_position
		_check(map.depth_at(at + Vector2(0, 6)) == -1, "%s: you can stand at the storehouse door" % id)
		_check(map.shop_positions.all(func(p: Vector2) -> bool: return p.distance_to(at) > 40.0), "%s: clear of the shop plots" % id)
		_check(map.depth_at(map.market_position) >= 0, "%s: the market boat floats" % id)
		map.free()

	var player := main.get_node("Player") as Player
	var store: Storehouse = main.get_children().filter(func(n: Node) -> bool: return n is Storehouse)[0]
	player.global_position = store.global_position + Vector2(0, 8)
	for i in 3:
		await get_tree().physics_frame
	_check(player.interact_prompt() == "Enter the storehouse", "prompt at the door: " + player.interact_prompt())

	var menu: StorehouseMenu = main.find_children("*", "StorehouseMenu", true, false)[0]
	for d in main.find_children("*", "QuestDialog", true, false) + main.find_children("*", "Tutorial", true, false):
		d.set("visible", false)
	GameState.modal_open = false
	menu.open()
	_check(menu.visible and GameState.modal_open, "the storehouse opens")

	var fish := FishDatabase.get_by_id(&"reef_wrasse")
	GameState.fish_caught.emit(fish)
	GameState.fish_caught.emit(fish)
	_check(int(GameState.catch_counts.get(fish.id, 0)) == 2, "catches are counted")
	var rec := Inventory.catches[0]
	_check(Inventory.move_to_shop_tank(rec, Inventory.HOME_TANK), "a fish goes into the storehouse tank")
	_check(Inventory.tank_used(Inventory.HOME_TANK) == rec.slots() and Inventory.carried_count() == 1, "it leaves your carried fish")
	var other := Inventory.catches[1]
	GameState.advance_days(1.0)
	_check(rec.loss > 0.0 and rec.loss <= other.loss + 0.031, "it ages like a fish in a basic tank")
	for i in StorehouseMenu.TABS.size():
		menu.show_tab(i)
		await get_tree().process_frame
		for d in get_tree().root.find_children("*", "", true, false):
			if d is QuestDialog or d is Tutorial:
				(d as CanvasItem).visible = false
		if OS.get_environment("SHOTS") != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/store%d.png" % [OS.get_environment("SHOTS"), i])

	SaveSystem.enabled = true
	SaveSystem.save_path = "user://storehouse_test.json"
	SaveSystem.save_game()
	GameState.catch_counts.clear()
	Inventory.reset()
	_check(SaveSystem.load_game(), "save loads")
	_check(int(GameState.catch_counts.get(fish.id, 0)) == 2 and Inventory.records_in(Inventory.HOME_TANK).size() == 1,
			"counts and the stored fish survive a reload")
	DirAccess.remove_absolute(SaveSystem.save_path)
	SaveSystem.enabled = false
	menu.close()
	_check(Inventory.take_from_shop_tank(Inventory.records_in(Inventory.HOME_TANK)[0]), "and comes out again")
	_check(not GameState.modal_open, "closing gives control back")

	if OS.get_environment("SHOTS") != "":
		var layer := CanvasLayer.new()
		layer.layer = 30
		add_child(layer)
		layer.add_child(CharacterCreator.new())
		for i in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/creator.png" % OS.get_environment("SHOTS"))
	print("RESULT: %s" % ("OK" if _failed == 0 else "%d FAILED" % _failed))
	get_tree().quit(1 if _failed > 0 else 0)

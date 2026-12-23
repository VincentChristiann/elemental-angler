extends Node
## The big island, camps, sleeping and eating, talking with islanders.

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
	seed(9)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	for popup in main.find_children("*", "QuestDialog", true, false):
		popup.visible = false
	GameState.modal_open = false
	var player: Player = main.player

	for rid: StringName in GameState.regions:
		GameState.current_region = GameState.regions[rid]
		var before := Time.get_ticks_msec()
		main._build_region(Vector2.INF)
		var took := Time.get_ticks_msec() - before
		await _frames(3)
		var map := get_tree().get_nodes_in_group("island_map").back() as IslandMap
		var land := 0
		for y in IslandMap.MAP_SIZE.y:
			for x in IslandMap.MAP_SIZE.x:
				if map.tile_at(Vector2i(x, y)) in [IslandMap.Tile.SAND, IslandMap.Tile.GRASS]:
					land += 1
		_check(land > 2000, "%s is big (%d land tiles, built in %d ms)" % [rid, land, took])
		_check(map.decorations().size() > 80, "%s is wooded all over (%d pieces)" % [rid, map.decorations().size()])
		_check(map.camp_positions.size() == 2 and map.camp_positions.all(func(c: Vector2) -> bool: return map.depth_at(c) == -1),
				"%s has two camps on dry land" % rid)

	GameState.current_region = GameState.regions[&"coral_isles"]
	main._build_region(Vector2.INF)
	await _frames(5)
	var camp: Camp = null
	for c in get_tree().get_nodes_in_group("camp"):
		if not c.is_queued_for_deletion():
			camp = c
			break
	player.global_position = camp.position + Vector2(0, 14)
	await _frames(5)
	_check(player.current_interactable == camp, "you can walk up to the camp")

	# Eating.
	var guppy: FishData = load("res://data/fish/ripple_guppy.tres")
	GameState.energy = 30.0
	Inventory.add_record(CatchRecord.new(guppy, GameState.day))
	var menu := main.hud.find_children("*", "CampMenu", true, false)[0] as CampMenu
	camp.interact(player)
	await _frames(2)
	_check(menu.visible and menu.edible().size() == 1, "the campfire lists your fish")
	menu._eat(menu.edible()[0], &"roast")
	_check(GameState.energy > 50.0 and Inventory.catches.is_empty(), "a roast fish restores energy")
	_check(Needs.has_bonus(&"warm") and Needs.move_mult() > 1.0, "and warms your legs")
	var turtle: FishData = load("res://data/fish/tidecaller_turtle.tres")
	Inventory.add_record(CatchRecord.new(turtle, GameState.day))
	menu._eat(menu.edible()[0], &"fry")
	_check(Inventory.catches.size() == 1, "a rare fish asks before you eat it")
	menu._eat(menu.edible()[0], &"fry")
	_check(Inventory.catches.is_empty() and Needs.zone_mult() > 1.0, "and frying steadies your hands")
	menu.close()

	# Sleep and tiredness.
	GameState.energy = 10.0
	_check(Needs.tired() and Needs.move_mult() < 1.2, "low energy tires you")
	var day := GameState.day
	Needs.sleep()
	_check(GameState.day == day + 1 and is_equal_approx(GameState.hour(), 7.0) and GameState.energy == Needs.MAX,
			"sleeping wakes you next morning, rested")

	# Islanders.
	await _frames(5)
	var folk := get_tree().get_nodes_in_group("islander").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_check(folk.size() >= 4, "islanders about (%d)" % folk.size())
	var mate := folk[0] as Islander
	var talk := main.hud.find_children("*", "TalkMenu", true, false)[0] as TalkMenu
	mate.interact(player)
	_check(talk.visible and mate.prompt_text().begins_with("Talk to"), "you can talk to them")
	_check(Chatter.small_talk(mate) != "" and Chatter.tip(mate) != "", "they chat and give tips")
	for i in 3:
		Inventory.add_record(CatchRecord.new(guppy, GameState.day))
	var gold := GameState.gold
	for i in 3:
		Chatter.give_fish(mate)
	_check(Chatter.hearts(mate.id) == 1 and GameState.gold > gold, "gifts make friends, and friends give back")
	talk.close()
	GameState.time_of_day = 23.0 / 24.0
	await _frames(5)
	_check(mate.asleep() and mate.distracted() and mate.prompt_text().ends_with("asleep"), "islanders sleep at night")
	mate.rob()
	_check(Chatter.hearts(mate.id) == 0, "picking a pocket ends the friendship")

	print("RESULT: %s" % ("OK" if _failed == 0 else "%d FAILED" % _failed))
	get_tree().quit(_failed)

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


func _live(group: String) -> Array:
	return get_tree().get_nodes_in_group(group).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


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

	# --- the wild: ponds, ruins and things to gather
	GameState.time_of_day = 0.4
	var map := get_tree().get_nodes_in_group("island_map").back() as IslandMap
	_check(map.pond_positions.size() == 2 and map.pond_positions.all(func(p: Vector2) -> bool: return map.depth_at(p) == 0),
			"two freshwater ponds to fish")
	var ruins := _live("ruin")
	_check(ruins.size() == 3 and ruins.all(func(r: Node2D) -> bool: return map.depth_at(r.position) == -1), "three ruins on land")
	var gems := GameState.gems
	(ruins[0] as Ruin).interact(player)
	(ruins[0] as Ruin).interact(player)
	_check(GameState.gems == gems + 1, "a ruin's chest opens once")
	var finds := _live("forage")
	_check(finds.size() >= 25, "plenty to gather (%d)" % finds.size())
	var wood := finds.filter(func(n: Forage) -> bool: return n.kind == &"driftwood")
	var had := int(GameState.materials.get(&"driftwood", 0))
	(wood[0] as Forage).interact(player)
	_check(int(GameState.materials[&"driftwood"]) == had + 2 and Forage.picked((wood[0] as Forage).id), "driftwood goes in your hold")

	# --- building and lodging
	var homes := _live("home")
	_check(homes.size() == 6, "an inn, three islanders' plots and two of yours")
	var mine := homes.filter(func(h: Home) -> bool: return h.owner_kind == Home.Owner.YOU)[0] as Home
	GameState.gold = 100
	_check(not Housing.start(mine.region_id, mine.plot, Housing.LODGE), "a lodge costs coins and wood")
	GameState.gold = 3000
	GameState.materials[&"driftwood"] = 10
	_check(Housing.start(mine.region_id, mine.plot, Housing.LODGE) and GameState.gold == 1500, "you start building a lodge")
	_check(mine.stage() < 0.1 and Housing.days_left(Housing.at(mine.region_id, mine.plot)) == 3, "it takes three days")
	GameState.advance_days(1.5)
	_check(mine.stage() > 0.4 and mine.stage() < 1.0, "halfway, it is still a building site")
	GameState.advance_days(1.6)
	_check(mine.stage() >= 1.0, "after three days it stands")
	var here := Housing.at(mine.region_id, mine.plot)
	Inventory.add_record(CatchRecord.new(guppy, GameState.day))
	_check(Housing.stock(here, Inventory.catches.back()) == 2, "a fish makes suppers")
	GameState.advance_days(6.0)
	Housing.settle(mine.region_id, mine.plot)
	var till := int(here["till"])
	_check(till > 0 and int(here["meals"]) == 0, "guests paid over six nights (%d coins)" % till)
	Housing.settle(mine.region_id, mine.plot)
	_check(int(here["till"]) == till, "and are only charged once a night")
	var before := GameState.gold
	_check(Housing.collect(here) == till and GameState.gold == before + till, "you collect the takings")
	_check(Housing.neighbour_progress(0) >= 1.0 and Housing.neighbour_progress(2) >= 1.0, "islanders finish their houses too")

	var rooms := main.hud.find_children("*", "HomeMenu", true, false)[0] as HomeMenu
	var inn := homes.filter(func(h: Home) -> bool: return h.owner_kind == Home.Owner.INN)[0] as Home
	GameState.gold = 100
	GameState.energy = 20.0
	inn.interact(player)
	await _frames(60)
	_check(player.indoors != null and player.indoors.kind == &"inn", "you walk into the island lodge")
	var desk := _live("station").filter(func(n: Node) -> bool: return n.get("opens") == &"desk")[0] as Node
	desk.call("interact", player)
	_check(rooms.visible, "the innkeeper's desk opens")
	rooms._rent()
	_check(GameState.gold == 100 - Housing.INN_PRICE and GameState.energy == Needs.MAX and Needs.has_bonus(&"rested"),
			"a night costs %d and rests you fully" % Housing.INN_PRICE)
	GameState.energy = 10.0
	await _frames(60)
	main.leave()
	await _frames(60)
	_check(player.indoors == null, "and walk back out")

	# --- your lodge inside, and guests on the path
	mine.interact(player)
	await _frames(60)
	_check(player.indoors.kind == &"lodge" and _live("station").size() == 6, "your lodge has four beds, a desk and a kitchen")
	main.leave()
	await _frames(60)
	var guests := _live("guest").filter(func(g: Guest) -> bool: return g.home == inn)
	_check(guests.size() == 3 and (guests[0] as Guest).route.size() > 5, "the inn's guests follow the footpath")
	GameState.time_of_day = (Guest.ARRIVE + 0.1) / 24.0
	await _frames(3)
	_check((guests[0] as Guest).visible, "you see a guest walking in at five")
	var was := (guests[0] as Guest).position
	await _frames(40)
	_check((guests[0] as Guest).position != was, "and they are moving")
	GameState.time_of_day = 0.5
	await _frames(3)
	_check(not (guests[0] as Guest).visible, "nobody on the path at noon")
	Needs.sleep(Needs.CAMP_ENERGY)
	_check(GameState.energy == Needs.CAMP_ENERGY, "camping rests you less than a bed")

	# --- and it is all still there after loading
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://life_test_save.json"
	here["till"] = 77
	SaveSystem.save_game()
	GameState.reset()
	Inventory.reset()
	_check(GameState.homes.is_empty() and GameState.ruins_found.is_empty(), "a new game has no houses")
	_check(SaveSystem.load_game(), "the save loads")
	var kept := Housing.at(mine.region_id, mine.plot)
	_check(not kept.is_empty() and int(kept["till"]) == 77 and Housing.built(kept), "your lodge and its takings are saved")
	_check(GameState.ruins_found.size() == 1 and Chatter.hearts(mate.id) == 0, "so are the ruins you searched")
	SaveSystem.delete_save()
	SaveSystem.enabled = false

	# --- touch screens: every main action has a button
	var pad := main.hud.find_children("*", "TouchControls", true, false)[0] as TouchControls
	pad.visible = true
	GameState.modal_open = false
	var tap := func(at: Vector2, down: bool) -> void:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.position = at
		event.pressed = down
		pad._input(event)
	tap.call(Vector2(422, 162), true)
	await _frames(1)
	_check(Input.is_action_pressed("interact"), "the F button presses interact")
	tap.call(Vector2(422, 162), false)
	await _frames(1)
	_check(not Input.is_action_pressed("interact"), "and lets go")
	for popup in main.find_children("*", "Control", true, false):
		if popup is HomeMenu or popup is CampMenu:
			popup.visible = false
	await _frames(60)
	if player.indoors != null:
		main.leave()
		await _frames(60)
	GameState.modal_open = false
	await _frames(2)
	tap.call(Vector2(462, 134), true)
	await _frames(2)
	tap.call(Vector2(462, 134), false)
	await _frames(3)
	var chart := main.hud.find_children("*", "WorldMapMenu", true, false)[0] as Control
	_check(chart.visible, "MAP opens the chart")
	_check(GameState.modal_open, "the open chart counts as a menu, so X shows")
	_check(Touch.text("([M] close)  [Space]") == "([M] close)  [Space]" or Touch.on, "keys stay on a computer")
	Touch.on = true
	_check(Touch.text("Hold [Space] to cast  |  [Tab] catches  |  [M] map") == "Hold CAST to cast  |  BAG catches  |  MAP map", "phones read button names")
	Touch.on = false
	tap.call(Vector2(465, 14), true)
	await _frames(2)
	tap.call(Vector2(465, 14), false)
	await _frames(3)
	_check(not chart.visible, "X closes it")
	# pushing the stick all the way runs
	var drag := func(at: Vector2, down: bool) -> void:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = at
		event.pressed = down
		pad._input(event)
	drag.call(Vector2(96, 214), true)
	await _frames(2)
	_check(Input.is_action_pressed("run"), "a full push of the stick runs")
	drag.call(Vector2(96, 214), false)
	await _frames(2)
	_check(not Input.is_action_pressed("run"), "and letting go stops")

	print("RESULT: %s" % ("OK" if _failed == 0 else "%d FAILED" % _failed))
	get_tree().quit(_failed)

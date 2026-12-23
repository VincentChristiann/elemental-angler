extends Node
## Townsfolk: islanders on every island, the island auction (buying and
## selling), robbing people, and the thief robbing you.

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	seed(7)
	SaveSystem.enabled = false
	Settings.enabled = false
	GameState.sea_events_enabled = false
	WorldState.discovery_enabled = false
	Townsfolk.thieves_enabled = false
	GameState.tutorial_step = -1
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(10)
	var player := main.get_node("Player") as Player
	var menu := main.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is NpcAuctionMenu)[0] as NpcAuctionMenu
	for d in get_tree().root.find_children("*", "", true, false):
		if d is QuestDialog:
			(d as CanvasItem).visible = false
	GameState.modal_open = false

	for rid: StringName in GameState.regions:
		GameState.current_region = GameState.regions[rid]
		main._build_region(Vector2.INF)
		await _wait(3)
		var people := main.get_children().filter(func(n: Node) -> bool: return n is Islander and not n.is_queued_for_deletion())
		var jobs := [0, 0, 0]
		for p: Islander in people:
			jobs[p.job] += 1
		var houses := main.get_children().filter(func(n: Node) -> bool: return n is AuctionHouse and not n.is_queued_for_deletion())
		var map := get_tree().get_nodes_in_group("island_map").back() as IslandMap
		var house := houses[0] as AuctionHouse
		_check(jobs[0] >= 2 and jobs[1] >= 1 and jobs[2] >= 1 and houses.size() == 1 and map.depth_at(house.position) == -1,
				"%s: %d strolling, %d shore and %d boat fishers, auction on land" % [rid, jobs[0], jobs[1], jobs[2]])
	GameState.current_region = GameState.regions[&"coral_isles"]
	main._build_region(Vector2.INF)
	await _wait(5)

	# --- Buying at the island auction
	GameState.gold = 5000
	var house := get_tree().get_nodes_in_group("auction_house").back() as AuctionHouse
	player.global_position = house.global_position + Vector2(0, 26)
	await _wait(3)
	_check(player.current_interactable == house, "you can walk up to the auction")
	house.interact(player)
	_check(menu.visible and GameState.modal_open, "the auction opens")
	menu.start_lot(0)
	var had := Inventory.carried_count()
	for i in 200:  # keep outbidding
		if menu.lot == null:
			break
		if menu.leader != "You":
			menu.player_bid(1)
		menu._process(0.5)
	menu._process(6.0)
	_check(Inventory.carried_count() == had + 1 and GameState.gold < 5000, "outbidding everyone wins the fish and costs coins")
	_check(menu._sold(0), "a won lot stays sold for the day")

	# --- Selling there
	var mine := Inventory.catches.back() as CatchRecord
	var before := GameState.gold
	menu.start_sale(mine)
	_check(not menu.can_bid(1), "you cannot bid on your own fish")
	for i in 200:
		if menu.lot == null:
			break
		menu._process(1.0)
	if mine in Inventory.catches:
		_check(GameState.gold == before, "unsold: the fish stays yours")
	else:
		_check(GameState.gold > before, "sold: you are paid")
	menu.close()
	_check(not menu.visible and not GameState.modal_open, "leaving closes it")

	# --- Robbing islanders
	var people := main.get_children().filter(func(n: Node) -> bool: return n is Islander and n.job != Islander.Job.BOAT)
	var mark := people[0] as Islander
	player.global_position = mark.global_position + Vector2(12, 0)
	await _wait(2)
	_check(mark.is_in_group("interactable"), "an islander can be robbed")
	var carried := Inventory.carried_count()
	before = GameState.gold
	Town.rob(mark.id, mark.who, mark.region_id, false, 0.0)
	_check(Inventory.carried_count() > carried or GameState.gold > before, "getting away with it pays")
	await _wait(2)
	_check(not mark.is_in_group("interactable"), "once a day each")
	before = GameState.gold
	Town.rob("x", "Someone", &"coral_isles", false, 0.99)
	_check(GameState.gold < before and Town.is_banned(&"coral_isles"), "getting caught costs a fine and the auction")
	house.interact(player)
	_check(not menu.visible, "barred from the auction")
	GameState.advance_days(1.0)
	_check(not Town.is_banned(&"coral_isles") and not menu._sold(0), "a new day clears it")

	# --- The boat fisher
	var boats: Array = main.get_children().filter(func(n: Node) -> bool: return n is Boat and not n.is_queued_for_deletion())
	var other := get_tree().get_nodes_in_group("boat_islander").back() as Islander
	player.board(boats[0], true)
	player.global_position = other.global_position + Vector2(34, 0)
	await _wait(2)
	_check(player.interact_prompt().begins_with("Steal from %s" % other.who), "you can rob a boat you row up to")
	player.leave_boat()

	# --- The thief
	for d in get_tree().root.find_children("*", "", true, false):  # popups from the new day
		if d is QuestDialog or d is SeaEventDialog:
			(d as CanvasItem).visible = false
	GameState.modal_open = false
	var folk := main.get_children().filter(func(n: Node) -> bool: return n is Townsfolk and not n.is_queued_for_deletion())[0] as Townsfolk
	var map := get_tree().get_nodes_in_group("island_map").back() as IslandMap
	player.global_position = map.spawn_position
	await _wait(2)
	Inventory.catches.clear()
	Inventory.add_record(CatchRecord.new(FishDatabase.get_by_id(&"ripple_guppy"), GameState.day))
	var thief := folk.spawn_thief()
	_check(thief != null, "a thief can turn up")
	for i in 900:
		await get_tree().process_frame
		if thief.fleeing:
			break
	_check(thief.fleeing and Inventory.carried_count() == 0, "left alone, they snatch your fish")
	thief.interact(player)
	_check(Inventory.carried_count() == 1, "catching them gets it back")
	await _wait(2)
	Inventory.catches.clear()
	GameState.gold = 1000
	thief = folk.spawn_thief()
	thief.snatch()
	_check(thief.loot_coins == 100 and GameState.gold == 900, "with no fish they take coins")
	for i in 900:
		await get_tree().process_frame
		if not is_instance_valid(thief):
			break
	_check(not is_instance_valid(thief) and GameState.gold == 900, "if they run long enough the coins are gone")

	print("RESULT: %s" % ("OK" if _failed == 0 else "%d FAILED" % _failed))
	get_tree().quit(0 if _failed == 0 else 1)

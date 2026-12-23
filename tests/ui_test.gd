extends Node
## Drives the real UI: build shop -> open menu -> auction a fish -> result.
##   godot --headless res://tests/ui_test.tscn
## Set env UI_TEST_SHOTS=dir to save screenshots (needs a rendering display).

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	var dir := OS.get_environment("UI_TEST_SHOTS")
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])


func _find(node: Node, type: String) -> Array[Node]:
	var out: Array[Node] = []
	for c in node.get_children():
		if c.get_class() == type or (c.get_script() != null and c.get_script().get_global_name() == type):
			out.append(c)
		out.append_array(_find(c, type))
	return out


func _press_interact() -> void:
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(3)


## Walks to a station: into your shop (or onto the market boat) if needed, then [F].
func _use(main: Node, player: Player, door: Node2D, title: String) -> void:
	if player.indoors == null:
		player.global_position = door.global_position + Vector2(-34 if door is MarketBoat else 0, 14)
		await _frames(3)
		await _press_interact()
		await _frames(30)
	var station: Node2D
	for c in player.indoors.get_children():
		if c.get("title") == title:
			station = c
	player.global_position = station.global_position + Vector2(0, 4)
	await _frames(3)
	await _press_interact()


func _leave(main: Node) -> void:
	main.leave()
	await _frames(30)


func _ready() -> void:
	SaveSystem.enabled = false  # tests must never touch the player's save
	GameState.sea_events_enabled = false
	WorldState.discovery_enabled = false  # no random bottles or rumors mid-test
	seed(7)
	# Character creator on its own (the main scene skips it while saving is off)
	var cc_layer := CanvasLayer.new()
	add_child(cc_layer)
	var creator := CharacterCreator.new()
	cc_layer.add_child(creator)
	await _frames(4)
	await _shot("00_creator")
	var done: Array[Dictionary] = []
	creator.finished.connect(func(c: Dictionary) -> void: done.append(c))
	var begin: Button
	for b in _find(creator, "Button"):
		if (b as Button).text == "Begin fishing":
			begin = b
	begin.pressed.emit()
	_check(done.size() == 1 and done[0]["origin"] == "dockhand" and done[0]["element"] == Element.Type.WATER, "the creator hands back a character")
	cc_layer.queue_free()
	await _frames(2)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _frames(3)
	var player := main.get_node("Player") as Player
	var shop: Shop
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Shop and (n as Shop).slot == 0:
			shop = n
	var map := get_tree().get_first_node_in_group("island_map") as IslandMap
	_check(map.depth_at(shop.global_position) == -1, "shop plot is on land")

	# Stand south of the sign and build.
	player.global_position = shop.global_position + Vector2(0, 14)
	await _frames(3)
	_check(player.current_interactable == shop, "player detects the shop plot")
	await _shot("1_plot")
	Input.action_press("interact")
	await _frames(3)
	Input.action_release("interact")
	await _frames(2)
	_check(shop.is_built() and GameState.gold == 0, "pressing [F] builds the shop for 300")
	await _shot("2_built")

	# Building blocks the player.
	player.global_position = shop.global_position + Vector2(0, 14)
	Input.action_press("move_up")
	await _frames(90)
	Input.action_release("move_up")
	_check(player.global_position.y > shop.global_position.y - 1.0, "player cannot walk through the shop")

	# Catch a few fish, open the menu.
	for id in [&"pearl_octopus", &"tidecaller_turtle", &"ripple_guppy"]:
		GameState.fish_caught.emit(FishDatabase.get_by_id(id))
	await _use(main, player, shop, "Auction stage")
	await _shot("30_shop_room")
	var menu := _find(main, "ShopMenu")[0] as ShopMenu
	_check(menu.visible and GameState.modal_open, "menu opens and freezes the world")
	var clock := GameState.time_of_day
	await _frames(30)
	_check(GameState.time_of_day == clock, "day clock stops while menu is open")
	var items := _find(menu, "ItemList")[0] as ItemList
	_check(items.item_count == 3, "menu lists the 3 catches")
	await _shot("3_list")

	# Start an auction through the real button.
	items.select(0)
	items.item_selected.emit(0)
	var start: Button
	for b in _find(menu, "Button"):
		if (b as Button).text == "Start auction":
			start = b
	start.pressed.emit()
	await _frames(2)
	Engine.time_scale = 20.0
	await get_tree().create_timer(0.15 * 3.0 / 20.0 * 20.0).timeout  # a few frames of arrivals
	await _shot("4_gather")
	var mgr: AuctionManager = menu._mgr
	var guard := 0
	while mgr.round_index < 2 and guard < 4000:
		await _frames(1)
		guard += 1
	Engine.time_scale = 1.0
	await _frames(2)
	await _shot("5_auction")
	Engine.time_scale = 20.0
	var gold_before := GameState.gold
	guard = 0
	while mgr.state != AuctionManager.State.DONE and guard < 20000:
		await _frames(1)
		guard += 1
	Engine.time_scale = 1.0
	await _frames(3)
	_check(mgr.state == AuctionManager.State.DONE, "auction ran to completion through the UI")
	var result_visible := false
	for l in _find(menu, "Label"):
		if (l as Label).text in ["SOLD!", "Unsold"] and (l as Label).is_visible_in_tree():
			result_visible = true
	_check(result_visible, "result screen is shown")
	_check(GameState.gold >= gold_before, "gold did not go down")
	_check(player.camera.get_screen_center_position().distance_to(Interior.ORIGIN + Interior.SIZE / 2.0) < 2.0, "camera survives 20x time-scale (center %s)" % player.camera.get_screen_center_position())
	await _shot("6_result")

	# Continue -> back to the list; Esc closes.
	for b in _find(menu, "Button"):
		if (b as Button).text == "Continue":
			(b as Button).pressed.emit()
	await _frames(2)
	_check(items.is_visible_in_tree(), "Continue returns to the fish list")
	menu.close()
	_check(not GameState.modal_open, "closing releases the world")

	# --- Buy a rod and a boat from the stalls on the market boat
	GameState.gold = 5000
	Engine.time_scale = 1.0
	await _leave(main)
	_check(player.indoors == null and player.global_position.distance_to(shop.global_position) < 40.0, "leaving puts you back outside your shop")
	var market: MarketBoat = get_tree().get_first_node_in_group("market_boat")
	await _shot("31_market_outside")
	await _use(main, player, market, "Rod maker")
	_check(menu.visible and menu.view == &"rods", "the rod maker's stall opens")
	await _shot("7_upgrades")
	for buy: Array in [["Rod maker", "Buy Bamboo Balanced - 400g"], ["Boatwright", "Buy Skiff - 1500g"]]:
		if buy[0] != "Rod maker":
			menu.close()
			await _use(main, player, market, buy[0])
		var clicked := false
		for b in _find(menu, "Button"):
			if (b as Button).text == buy[1] and not (b as Button).disabled:
				(b as Button).pressed.emit()
				clicked = true
				break
		_check(clicked, "can click '%s'" % buy[1])
		await _frames(3)
	_check(GameState.rod.id == &"bamboo_rod" and GameState.boat != null and GameState.gold == 3100, "rod + skiff bought (gold %d)" % GameState.gold)
	await _shot("8_upgrades_bought")
	menu.close()
	for stall: Array in [["Bait seller", "32_bait"], ["Outfitter", "33_gear"]]:
		await _use(main, player, market, stall[0])
		await _shot(stall[1])
		menu.close()
	await _shot("34_market_room")
	await _leave(main)
	for room: Array in [["Fish tank", "35_tank"], ["Builder", "36_builder"], ["Market board", "8a_market"]]:
		await _use(main, player, shop, room[0])
		await _shot(room[1])
		menu.close()
	GameState.materials[&"scales"] = 12
	GameState.materials[&"shells"] = 3
	Inventory.essence[Element.Type.FIRE] = 4
	Crafting.known.append(&"lure_fire")
	Crafting.give_hint()
	await _use(main, player, shop, "Workbench")
	await _frames(3)
	await _shot("8a2_workbench")
	menu.close()
	GameState.materials.clear()
	Crafting.reset()
	Inventory.essence.clear()
	await _use(main, player, shop, "Auctioneer")
	await _frames(3)
	await _shot("8b_staff")
	for b in _find(menu, "Button"):
		if (b as Button).text.begins_with("Apprentice - 200g"):
			(b as Button).pressed.emit()
	await _frames(3)
	_check(Auctioneers.has_auctioneer(shop.state()), "the Hire button hires an auctioneer")
	await _shot("8c_staff_hired")
	var skills := _find(main, "SkillMenu")[0] as SkillMenu
	Progress.skill_points = 6
	Progress.level = 16
	Progress.add_reputation(&"coral_isles", 320)
	skills.open()
	await _frames(3)
	await _shot("8e_skills")
	skills.close()
	Progress.reset()
	var coll := _find(main, "CollectionMenu")[0] as CollectionMenu
	coll.open()
	await _frames(3)
	await _shot("8d_collection")
	coll.close()
	menu.close()
	await _leave(main)
	var store: Node2D = get_tree().get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return n is Storehouse)[0]
	await _use(main, player, store, "Vault")
	var keep := _find(main, "StorehouseMenu")[0] as StorehouseMenu
	_check(keep.visible and keep.tab == 3, "the vault chest opens the vault")
	keep.close()
	await _shot("37_storehouse_room")
	# Walking out of the door leaves.
	player.global_position = Interior.ORIGIN + Vector2(160, 160)
	Input.action_press("move_down")
	await _frames(60)
	Input.action_release("move_down")
	await _frames(30)
	_check(player.indoors == null, "walking out of the door leaves the room")
	# Row up to the market boat, step aboard and come back to your own boat.
	var own: Boat = get_tree().get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return n is Boat)[0]
	var beside: Vector2 = market.global_position + Vector2(52, 4)
	player.board(own)
	player.global_position = beside
	await _frames(3)
	_check(player.interact_prompt() == market.prompt_text(), "rowing up offers the market")
	_check(not player.can_float(market.global_position), "you can't row through it")
	await _press_interact()
	await _frames(30)
	_check(player.indoors != null and player.aboard == null, "you step aboard on foot")
	await _leave(main)
	_check(player.aboard == own and player.global_position.distance_to(beside) < 1.0, "and return to your boat")
	player.leave_boat()
	own.global_position = (get_tree().get_first_node_in_group("island_map") as IslandMap).boat_position

	# --- Board the boat at the end of the dock and sail
	var boat: Boat
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Boat:
			boat = n
	_check(boat != null and boat.visible, "boat appears once you own one")
	player.global_position = boat.global_position + Vector2(0, -16)
	await _frames(5)
	await _shot("9_boat")
	await _frames(60)
	await _shot("9b_boat_settled")
	_check(player.camera.get_screen_center_position().distance_to(player.global_position + Player.CAMERA_OFFSET) < 2.0, "camera stays on the player (center %s)" % player.camera.get_screen_center_position())
	_check(player.current_interactable == boat, "player can interact with the boat")
	await _press_interact()
	_check(player.aboard == boat and not boat.visible, "[F] boards the boat")
	await _shot("9c_aboard")
	Input.action_press("move_down")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("move_down")
	await _frames(3)
	_check(player.interact_prompt() == "Sail to another region", "out on the water [F] opens travel")
	await _shot("9d_rowed_out")
	await _press_interact()
	var travel := _find(main, "TravelMenu")[0] as TravelMenu
	_check(travel.visible, "travel menu opens")
	await _shot("10_travel")
	var sail: Button
	for b in _find(travel, "Button"):
		if (b as Button).text == "Sail":
			sail = b
	sail.pressed.emit()
	await get_tree().create_timer(1.6).timeout
	_check(GameState.current_region.id == &"ember_coast", "arrived in Ember Coast")
	_check(not GameState.modal_open, "world unlocked after the fade")
	var maps := get_tree().get_nodes_in_group("island_map")
	var live_maps := maps.filter(func(m: Node) -> bool: return not m.is_queued_for_deletion())
	_check(live_maps.size() == 1 and (live_maps[0] as IslandMap).region.id == &"ember_coast", "old map replaced by the Ember Coast map")
	await _shot("11_ember")

	# --- Attunement menu (T), rod element and reel matchup text
	GameState.gold += 20000
	for e in [Element.Type.FIRE, Element.Type.WATER, Element.Type.LIGHTNING]:
		Inventory.essence[e] = 100
	var t_key := InputEventKey.new()
	t_key.keycode = KEY_T
	t_key.physical_keycode = KEY_T
	t_key.pressed = true
	Input.parse_input_event(t_key)
	await _frames(3)
	var att := _find(main, "AttunementMenu")[0] as AttunementMenu
	_check(att.visible and GameState.modal_open, "T opens the attunement menu")
	var unlock_btns: Array = []
	for b in _find(att, "Button"):
		if not (b as Button).disabled and (b as Button).text.ends_with(")") and not (b as Button).text.begins_with("[") and not (b as Button).text.begins_with("More"):
			unlock_btns.append(b)
	_check(unlock_btns.size() >= 2, "attunement menu offers unlock buttons (%d)" % unlock_btns.size())
	if unlock_btns.size() > 0:
		(unlock_btns[0] as Button).pressed.emit()
	await _frames(2)
	_check(GameState.unlocked_powers.size() == 1, "clicking Unlock learns a power")
	GameState.unlock_power(&"searing_hook")
	GameState.unlock_power(&"tidepull")
	att.open()
	await _frames(2)
	await _shot("13_attunement")
	att.close()
	await _frames(2)
	var fc := _find(main, "FishingController")[0] as FishingController
	fc.current_fish = FishDatabase.get_by_id(&"ripple_guppy")
	fc.begin_reel()
	await _frames(6)
	await _shot("14_reel_matchup")
	fc.set_process(false)
	fc.state = FishingController.State.IDLE
	await _frames(2)

	# --- World map, fog, weather, events (Milestone 5)
	WorldState.discovery_enabled = false
	for id in [&"mangrove_delta", &"glacier_shelf"]:
		GameState.discover_region(id)
	WorldState.set_weather(&"snow", 6.0)
	WorldState.start_event(&"ember_coast", &"magma_run")
	WorldState.start_event(&"glacier_shelf", &"frost_festival")
	await _frames(4)
	var m_key := InputEventKey.new()
	m_key.keycode = KEY_M
	m_key.physical_keycode = KEY_M
	m_key.pressed = true
	Input.parse_input_event(m_key)
	await _frames(3)
	var wmap := _find(main, "WorldMapMenu")[0] as WorldMapMenu
	_check(wmap.visible and GameState.modal_open, "M opens the world map")
	wmap.select(&"glacier_shelf")
	await _frames(2)
	await _shot("15_world_map")
	wmap.select(&"midnight_trench")
	await _frames(2)
	_check(wmap._info.text.begins_with("Unknown waters"), "undiscovered regions stay foggy on the map")
	wmap.close()
	await _frames(2)
	GameState.travel_opened.emit(null)
	await _frames(3)
	var tm := _find(main, "TravelMenu")[0] as TravelMenu
	_check(tm.visible, "travel menu opens with discovered regions")
	await _shot("16_travel_fog")
	tm.close()
	att.open()
	await _frames(2)
	(att._page_btn as Button).pressed.emit()
	await _frames(2)
	_check(att._page == 1, "attunement menu pages to Water/Void")
	await _shot("17_attunement_page2")
	att.close()
	await _frames(2)
	WorldState.set_weather(&"storm", 6.0)
	await _frames(20)
	await _shot("18_storm")
	WorldState.set_weather(&"fog", 6.0)
	await _frames(20)
	await _shot("19_fog")
	WorldState.set_weather(&"snow", 6.0)
	await _frames(20)
	await _shot("20_snow")
	WorldState.set_weather(&"clear", 6.0)

	# --- Mythic catch popup (dual-element) with juice
	GameState.tutorial_step = 4
	await _frames(2)
	main.hud._show_catch(FishDatabase.get_by_id(&"prism_kraken"))
	await _frames(12)
	await _shot("21_kraken_popup")
	await get_tree().create_timer(3.5).timeout

	# --- Pause menu
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await _frames(3)
	var pause := _find(main, "PauseMenu")[0] as PauseMenu
	_check(pause.visible and GameState.modal_open, "Esc opens the pause menu")
	await _shot("12_pause")
	pause.close()

	# --- Journal, options (colorblind shapes + large bar), help, quest dialog, tips
	Settings.enabled = false
	GameState.current_region = GameState.regions[&"coral_isles"]
	GameState.tutorial_step = 0
	var qd0 := _find(main, "QuestDialog")[0] as QuestDialog
	for i in 6:  # clear any story prompts queued by earlier steps
		if qd0.visible:
			qd0._answer(false)
	var journal := _find(main, "QuestMenu")[0] as QuestMenu
	journal.open()
	await _frames(4)
	_check(journal.visible and GameState.modal_open, "J opens the journal")
	await _shot("22_journal")
	journal.close()
	var options := _find(main, "OptionsMenu")[0] as OptionsMenu
	options.open()
	await _frames(4)
	await _shot("23_options")
	options.close()
	var help := _find(main, "HelpMenu")[0] as HelpMenu
	help.open()
	await _frames(4)
	await _shot("24_help")
	help.close()
	Settings.set_option(&"colorblind", true)
	Settings.set_option(&"large_bar", true)
	Settings.set_option(&"text_scale_index", 1)
	GameState.active_elements = [Element.Type.FIRE, Element.Type.WATER]
	var player2 := main.get_node("Player") as Player
	player2.fishing.current_fish = FishDatabase.get_by_id(&"cinder_minnow")
	player2.fishing.state = FishingController.State.REELING
	player2.fishing.tension = 0.5
	player2.fishing.zone_center = 0.5
	await _frames(6)
	await _shot("25_colorblind_reel")
	player2.fishing.state = FishingController.State.IDLE
	main.hud.show_notice("Prompt text at larger size")
	await _frames(4)
	await _shot("26_text_scale")
	for i in 3:
		Settings.set_option(&"text_scale_index", i)
		await _frames(2)
		main.hud._set_prompt("[F] Open the storehouse  |  [Space] cast  |  [Tab] catches  |  [T] powers  |  [M] map")
		var hint: Label = main.hud._prompt
		var widest := hint.get_theme_font("font").get_multiline_string_size(hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1, hint.get_theme_font_size("font_size"))
		_check(widest.x <= 480.0 and hint.position.y >= 0.0 and hint.position.y + hint.size.y <= 270.0, "controls hint fits the screen at text size %d" % i)
	Settings.set_option(&"colorblind", false)
	Settings.set_option(&"large_bar", false)
	Settings.set_option(&"text_scale_index", 0)
	Quests.chapter = 0
	Quests.chapter_progress = 0
	Quests.announced = -1
	Quests.announce_chapter()
	await _frames(4)
	var qd := _find(main, "QuestDialog")[0] as QuestDialog
	_check(qd.visible, "a story beat opens the quest dialog")
	await _shot("27_story_beat")
	for i in 6:  # other prompts (Marlow's offers) may be queued behind it
		if qd.visible:
			qd._answer(false)
	_check(not qd.visible and not GameState.modal_open, "the dialog closes when the queue is empty")
	GameState.tips_seen = []
	GameState.tutorial_step = 0
	_check(main.hud.tip_once("auction") and not main.hud.tip_once("auction"), "a tip shows once")
	await _frames(4)
	await _shot("28_tip")

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

extends Node
## Rods, boats, travel, fire heat pulses and save/load.
##   godot --headless res://tests/progression_test.tscn

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _rarities(fisher: FishingController, depth: int, n: int) -> Array[int]:
	var seen: Array[int] = []
	for i in n:
		var f := fisher.pick_fish(depth)
		if f.rarity not in seen:
			seen.append(f.rarity)
	return seen


func _ready() -> void:
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	SaveSystem.save_path = "user://test_save.json"
	seed(31337)
	GameState.reset()
	Inventory.reset()
	var fisher := FishingController.new()  # not in the tree: only pick_fish / reel maths are used

	# --- Rods enforce rarity caps
	_check(GameState.rod.id == &"wooden_rod" and GameState.rod_max_rarity == Rarity.Type.COMMON, "start with the Wooden rod (Common)")
	_check(Rarity.Type.UNCOMMON in _rarities(fisher, 1, 1500), "any fish can bite now; a too-strong one just overpowers the rod")
	GameState.gold = 5000
	_check(GameState.buy_next_rod() and GameState.rod.id == &"bamboo_rod" and GameState.gold == 4600, "buy Bamboo rod for 400")
	_check(GameState.rod.max_rarity == Rarity.Type.UNCOMMON, "Bamboo lands up to Uncommon")
	_check(GameState.buy_next_rod() and GameState.gold == 2100, "buy Steel rod for 2500")
	_check(GameState.rod.max_rarity == Rarity.Type.RARE, "Steel lands up to Rare")
	_check(not GameState.buy_next_rod() and GameState.rod.id == &"steel_rod", "cannot afford the Elemental rod (12000)")
	GameState.gold = 100000
	GameState.buy_next_rod()
	GameState.buy_next_rod()
	_check(GameState.rod.id == &"relic_rod" and GameState.next_rod() == null, "Relic rod is the last rod")
	_check(GameState.rod.zone_bonus > 0.04 and GameState.hook_window_bonus() > 0.15, "better rods give handling perks")

	# --- Boats
	GameState.reset()
	_check(GameState.destinations().is_empty() and GameState.carry_capacity() == 5 and GameState.boat.id == &"rowboat", "start in the Rowboat: nowhere to sail, 5 slots")
	GameState.gold = 10000
	_check(GameState.buy_next_boat() and GameState.boat.id == &"skiff" and GameState.gold == 8500, "buy Skiff for 1500")
	var dests := GameState.destinations()
	_check(dests.size() == 1 and dests[0].id == &"ember_coast", "Skiff can reach Ember Coast")
	_check(GameState.buy_next_boat() and GameState.carry_capacity() == 20 and GameState.fuel_capacity() == 80, "Sloop: 20 fish slots, 80 fuel")

	# --- Travel: fuel, time, fish aging, region fish
	GameState.reset()
	Inventory.reset()
	GameState.gold = 5000
	GameState.buy_next_boat()
	GameState.fish_caught.emit(FishDatabase.get_by_id(&"ripple_guppy"))
	var rec: CatchRecord = Inventory.catches[0]
	GameState.time_of_day = 0.9
	var gold := GameState.gold
	var day := GameState.day
	var arrived: Array = []
	GameState.region_changed.connect(func(r: RegionData) -> void: arrived.append(r.id))
	_check(GameState.travel_to(&"ember_coast"), "sail to Ember Coast")
	_check(GameState.gold == gold and GameState.fuel == GameState.fuel_capacity() - 12, "trip burns 12 fuel, no coins")
	_check(GameState.day == day + 1 and is_equal_approx(GameState.time_of_day, 0.9 + 0.5 / 1.2 - 1.0), "a Skiff crossing (half a day / 1.2 speed) crossing midnight rolls the day (%d, %.2f)" % [GameState.day, GameState.time_of_day])
	_check(is_equal_approx(rec.freshness(), 0.95), "carried fish aged by the trip")
	_check(arrived == [&"ember_coast"] and &"ember_coast" in GameState.discovered_regions, "region_changed fired, region discovered")
	_check(not GameState.travel_to(&"ember_coast"), "cannot sail to where you already are")
	GameState.rod = GameState.rods[3]
	var ids := {}
	for i in 400:
		ids[fisher.pick_fish(1).id] = true
	_check(not ids.has(&"ripple_guppy") and ids.has(&"cinder_minnow") and ids.has(&"emberjaw_eel"), "Ember Coast has its own fish %s" % str(ids.keys()))

	# --- Fire heat pulse spikes tension every 4 s
	GameState.rod = GameState.rods[0]
	fisher.current_fish = FishDatabase.get_by_id(&"cinder_minnow")
	fisher.begin_reel()
	var biggest := 0.0
	var at := 0.0
	var prev := fisher.tension
	var t := 0.0
	while t < 4.6:
		fisher._tick_reeling(1.0 / 60.0)
		t += 1.0 / 60.0
		var jump := fisher.tension - prev
		if jump > biggest:
			biggest = jump
			at = t
		prev = fisher.tension
		fisher.progress = 0.5  # keep the fight alive for the measurement
		fisher.strain = 0.0
		fisher.slack = 0.0
	_check(biggest > 0.0 and absf(at - 4.0) < 0.4, "heat pulse kicks tension around t=4s (biggest +%.3f at %.2fs)" % [biggest, at])

	# --- Save / load round trip
	GameState.reset()
	Inventory.reset()
	SaveSystem.delete_save()
	GameState.gold = 1234
	GameState.buy_shop(&"coral_isles")
	GameState.gold = 5000
	GameState.buy_next_rod()
	GameState.buy_next_boat()
	GameState.reputation = 0.37
	GameState.fish_caught.emit(FishDatabase.get_by_id(&"pearl_octopus"))
	GameState.fish_caught.emit(FishDatabase.get_by_id(&"ripple_guppy"))
	Inventory.catches[0].days_outside = 3
	Inventory.move_to_shop_tank(Inventory.catches[1])
	GameState.travel_to(&"ember_coast")
	GameState.day = 9
	var want := {
		"gold": GameState.gold, "day": GameState.day, "shops": GameState.owned_shops.duplicate(),
		"essence": Inventory.essence.duplicate(), "n": Inventory.catches.size(),
		"aged": Inventory.catches[0].days_outside}
	_check(SaveSystem.save_game(), "save_game succeeds")
	_check(not FileAccess.file_exists("user://test_save.json.tmp"), "no temp file left behind")
	GameState.reset()
	Inventory.reset()
	_check(GameState.gold == 300 and Inventory.catches.is_empty(), "reset gives a fresh game")
	_check(SaveSystem.load_game(), "load_game succeeds")
	_check(GameState.gold == want.gold and GameState.day == 9, "gold and day restored")
	_check(GameState.owned_shops == want.shops, "shops restored")
	_check(GameState.rod.id == &"bamboo_rod" and GameState.boat != null and GameState.boat.id == &"skiff", "gear restored")
	_check(GameState.current_region.id == &"ember_coast" and &"ember_coast" in GameState.discovered_regions, "region restored")
	_check(is_equal_approx(GameState.reputation, 0.37), "reputation restored")
	_check(Inventory.catches.size() == 2 and Inventory.catches[0].fish.id == &"pearl_octopus" and Inventory.catches[0].days_outside == want.aged and want.aged >= 3, "catches restored with freshness")
	_check(Inventory.catches[1].in_good_tank and not Inventory.catches[0].in_good_tank, "tank placement restored")
	_check(Inventory.essence == want.essence, "essence restored")

	# --- Corrupt save is quarantined, not fatal
	var f := FileAccess.open("user://test_save.json", FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	_check(not SaveSystem.load_game(), "corrupt save is rejected")
	_check(FileAccess.file_exists("user://test_save.json.corrupt") and not SaveSystem.has_save(), "corrupt save kept as .corrupt")
	DirAccess.remove_absolute("user://test_save.json.corrupt")
	_check(not SaveSystem.load_game(), "no save -> load_game false")

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

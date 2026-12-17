extends Node
## Element chart, essence/attunement, powers, fusions and reel behaviors.
##   godot --headless res://tests/elements_test.tscn

var _fails := 0
var _fisher: FishingController


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _fish(pattern: StringName, element: int, rarity := 0, stamina := 0.5) -> FishData:
	var f := FishData.new()
	f.id = &"test_fish"
	f.display_name = "Test Fish"
	f.element = element
	f.rarity = rarity
	f.base_price = 100
	f.stamina = stamina
	f.pull_pattern = pattern
	f.region_ids = [&"coral_isles"]
	return f


## Reels for `seconds` with the tension pinned on the safe zone and returns the progress gained.
func _gain(fish: FishData, seconds: float) -> float:
	_fisher.current_fish = fish
	_fisher.begin_reel()
	var start := _fisher.progress
	var t := 0.0
	while t < seconds:
		_fisher.tension = _fisher.zone_center
		_fisher._tick_reeling(1.0 / 60.0)
		t += 1.0 / 60.0
	return _fisher.progress - start


func _reset(essence := 0) -> void:
	GameState.reset()
	Inventory.reset()
	for e in GameState.tree_elements():
		Inventory.essence[e] = essence


func _ready() -> void:
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	SaveSystem.save_path = "user://test_save.json"
	seed(2024)
	_fisher = FishingController.new()  # not in the tree: reel maths only
	_fisher.forced_variant = &"standard"

	# --- The element chart (GDD table)
	var E := Element.Type
	var beats := [[E.FIRE, E.ICE], [E.ICE, E.EARTH], [E.EARTH, E.LIGHTNING], [E.LIGHTNING, E.WATER],
			[E.WATER, E.FIRE], [E.TOXIC, E.WATER], [E.TOXIC, E.EARTH], [E.FIRE, E.TOXIC]]
	var ok := true
	for pair in beats:
		ok = ok and Element.matchup(pair[0], pair[1]) == 1.5 and Element.matchup(pair[1], pair[0]) == 0.6
	_check(ok, "every GDD matchup is 1.5x strong / 0.6x weak from the other side")
	ok = true
	for a in 7:
		for b in 7:
			if a != b and b in Element.BEATS[a] and a in Element.BEATS[b]:
				ok = false
			if a == b and Element.matchup(a, b) != 1.0:
				ok = false
			if (a == E.VOID or b == E.VOID) and Element.matchup(a, b) != 1.0:
				ok = false
	_check(ok, "no two elements beat each other; same-element and Void are neutral")

	# --- Attunement rules
	_reset(500)
	_check(not GameState.unlock_power(&"current_rider"), "cannot skip tier 1")
	_check(GameState.unlock_power(&"tidepull") and Inventory.essence_of(E.WATER) == 490, "unlock Tidepull spends 10 Water essence")
	_check(GameState.active_elements == [E.WATER], "first attunement switches itself on")
	_check(GameState.unlock_power(&"current_rider") and Inventory.essence_of(E.WATER) == 460, "tier 2 unlocks after tier 1 (30 essence)")
	_check(not GameState.unlock_power(&"tidepull"), "cannot unlock twice")
	_reset(5)
	_check(not GameState.unlock_power(&"tidepull") and GameState.unlocked_powers.is_empty() and Inventory.essence_of(E.WATER) == 5, "not enough essence: nothing spent")
	_reset(500)
	GameState.unlock_power(&"tidepull")
	GameState.unlock_power(&"searing_hook")
	GameState.unlock_power(&"static_snap")
	_check(GameState.active_elements == [E.WATER, E.FIRE], "only two elements auto-activate")
	_check(not GameState.power_active(&"static_snap"), "an unlocked power of an inactive element does nothing")
	GameState.set_active(E.LIGHTNING, true)
	_check(GameState.active_elements == [E.FIRE, E.LIGHTNING] and GameState.power_active(&"static_snap") and not GameState.power_active(&"tidepull"),
			"a third element bumps the oldest active one")
	_check(not GameState.set_active(E.ICE, true), "cannot activate an element you haven't attuned")

	# --- Fusions
	_check(GameState.active_fusion().id == &"plasma_line", "Fire + Lightning = Plasma Line")
	GameState.set_active(E.FIRE, false)
	GameState.set_active(E.WATER, true)
	_check(GameState.active_fusion().id == &"storm_surge", "Lightning + Water = Storm Surge")
	GameState.set_active(E.LIGHTNING, false)
	GameState.set_active(E.FIRE, true)
	_check(GameState.active_fusion().id == &"steam_cast", "Fire + Water = Steam Cast")
	GameState.set_active(E.FIRE, false)
	_check(GameState.active_fusion() == null, "one element: no fusion")

	# --- Rod element needs an Elemental rod and an attuned element
	_check(not GameState.set_rod_element(E.WATER) and GameState.effective_rod_element() == Element.NONE, "Wooden rod has no element slot")
	GameState.rod = GameState.rods[3]
	_check(GameState.set_rod_element(E.WATER) and GameState.effective_rod_element() == E.WATER, "Elemental rod takes an attuned element")
	_check(not GameState.set_rod_element(E.ICE), "rod cannot use an unattuned element")
	GameState.rod = GameState.rods[0]
	_check(GameState.effective_rod_element() == Element.NONE, "swapping to a slotless rod drops the element")

	# --- THE MILESTONE: rod and fish elements change the reel result
	_reset(500)
	GameState.rod = GameState.rods[3]
	GameState.unlock_power(&"tidepull")
	GameState.unlock_power(&"searing_hook")
	var fire_fish := _fish(&"steady", E.FIRE)
	GameState.rod_element = Element.NONE
	var neutral := _gain(fire_fish, 5.0)
	GameState.set_rod_element(E.WATER)
	var strong := _gain(fire_fish, 5.0)
	_check(absf(strong / neutral - 1.5) < 0.02, "Water rod vs Fire fish reels 1.5x faster (%.3f vs %.3f)" % [strong, neutral])
	_check(_fisher.matchup == 1.5, "the fisher reports the matchup multiplier")
	GameState.set_rod_element(E.FIRE)
	var same := _gain(fire_fish, 5.0)
	_check(absf(same / neutral - 1.0) < 0.02, "Fire rod vs Fire fish is neutral")
	var water_fish := _fish(&"steady", E.WATER)
	var weak := _gain(water_fish, 5.0)
	GameState.rod_element = Element.NONE
	var water_neutral: float = _gain(water_fish, 5.0)
	_check(absf(weak / water_neutral - 0.6) < 0.02, "Fire rod vs Water fish reels 0.6x slower")
	var ice_fish := _fish(&"steady", E.ICE)
	GameState.rod_element = Element.NONE
	var ice_plain := _gain(ice_fish, 5.0)
	GameState.rod_element = Element.NONE
	_check(GameState.reel_multiplier(ice_fish) == 1.5, "Searing Hook: +50%% on Ice fish even without a rod element (x%.2f)" % GameState.reel_multiplier(ice_fish))
	GameState.set_rod_element(E.FIRE)
	_check(is_equal_approx(GameState.reel_multiplier(ice_fish), 2.25), "Fire rod + Searing Hook vs Ice fish: 1.5 x 1.5")
	GameState.set_active(E.FIRE, false)
	_check(GameState.reel_multiplier(ice_fish) == 1.5, "Searing Hook off when Fire isn't active (rod matchup only)")

	# --- Power effects on fishing
	_reset(500)
	GameState.unlock_power(&"static_snap")
	GameState.unlock_power(&"tidepull")
	_check(is_equal_approx(GameState.hook_window_bonus(), GameState.rod.hook_bonus + 0.3), "Static Snap: +0.3s hook window")
	_check(is_equal_approx(_fisher.snap_time(), FishingController.SNAP_TIME * 1.33), "Tidepull: line holds a third longer")
	_reset(500)
	GameState.unlock_power(&"searing_hook")
	GameState.unlock_power(&"static_snap")
	_check(is_equal_approx(GameState.hook_window_bonus(), GameState.rod.hook_bonus + 0.45), "Plasma Line fusion adds +0.15s more")

	# --- Element reel behaviors (synthetic fish: no fish of these elements exist yet)
	GameState.reset()
	Inventory.reset()
	# Ice: input is ignored while frozen.
	var ice := _fish(&"cold_snap", E.ICE)
	_fisher.current_fish = ice
	_fisher.begin_reel()
	var frozen_frames := 0
	var moved_while_frozen := false
	var moved_normally := false
	var longest := 0
	var run := 0
	for i in 60 * 40:
		_fisher.tension = 0.5
		_fisher.progress = 0.5
		_fisher.strain = 0.0
		_fisher.slack = 0.0
		_fisher._tick_reeling(1.0 / 60.0)
		if _fisher.reel_status == &"frozen":
			frozen_frames += 1
			run += 1
			longest = maxi(longest, run)
			moved_while_frozen = moved_while_frozen or not is_equal_approx(_fisher.tension, 0.5)
		else:
			run = 0
			moved_normally = moved_normally or _fisher.tension < 0.5
	_check(frozen_frames > 0 and longest >= 55 and longest <= 66, "Ice fish freeze the reel for ~1s at random (longest %d frames)" % longest)
	_check(not moved_while_frozen and moved_normally, "frozen reel ignores input; otherwise it responds")

	# Void: controls reverse.
	var void_fish := _fish(&"rift", E.VOID)
	_fisher.current_fish = void_fish
	_fisher.begin_reel()
	var reversed_rose := false
	var normal_fell := false
	for i in 60 * 40:
		_fisher.tension = 0.5
		_fisher.progress = 0.5
		_fisher.strain = 0.0
		_fisher.slack = 0.0
		_fisher._tick_reeling(1.0 / 60.0)  # action is NOT held
		if _fisher.reel_status == &"reversed":
			reversed_rose = reversed_rose or _fisher.tension > 0.5
		else:
			normal_fell = normal_fell or _fisher.tension < 0.5
	_check(reversed_rose and normal_fell, "Void fish reverse your controls (releasing raises tension)")

	# Toxic: the safe zone shrinks over the fight.
	var toxic := _fish(&"poison", E.TOXIC)
	_fisher.current_fish = toxic
	_fisher.begin_reel()
	var h0 := _fisher.zone_half()
	for i in int(60 * Rarity.REEL_TIME[0] * 0.5):
		_fisher.tension = _fisher.zone_center
		_fisher.progress = 0.5
		_fisher._tick_reeling(1.0 / 60.0)
	var h_mid := _fisher.zone_half()
	for i in int(60 * Rarity.REEL_TIME[0] * 0.5):
		_fisher.tension = _fisher.zone_center
		_fisher.progress = 0.5
		_fisher._tick_reeling(1.0 / 60.0)
	var h_end := _fisher.zone_half()
	_check(h_mid < h0 and h_end < h_mid and absf(h_end / h0 - 0.55) < 0.03, "Toxic poison shrinks the zone to ~55%% (%.3f -> %.3f -> %.3f)" % [h0, h_mid, h_end])

	# Lightning vs Earth vs Water movement of the safe zone.
	var spans := {}
	var reversals := {}
	for pattern in [&"erratic", &"stoic", &"smooth_run"]:
		_fisher.current_fish = _fish(pattern, E.LIGHTNING)
		_fisher.begin_reel()
		var lo := 1.0
		var hi := 0.0
		var rev := 0
		var last_dir := 0.0
		var prev := _fisher.zone_center
		for i in 60 * 24:
			_fisher.tension = _fisher.zone_center
			_fisher.progress = 0.5
			_fisher._tick_reeling(1.0 / 60.0)
			var c := _fisher.zone_center
			lo = minf(lo, c)
			hi = maxf(hi, c)
			var dir := signf(c - prev)
			if dir != 0.0 and last_dir != 0.0 and dir != last_dir:
				rev += 1
			if dir != 0.0:
				last_dir = dir
			prev = c
		spans[pattern] = hi - lo
		reversals[pattern] = rev
	_check(spans[&"stoic"] < 0.25 and spans[&"smooth_run"] > 0.3, "Earth barely moves the zone; Water swings it wide (%.2f vs %.2f)" % [spans[&"stoic"], spans[&"smooth_run"]])
	_check(reversals[&"erratic"] >= 8, "Lightning changes direction every 1-2s (%d reversals in 24s)" % reversals[&"erratic"])

	# Void fish can't be hooked without a Void rod.
	var void_f := _fish(&"rift", E.VOID, Rarity.Type.COMMON)
	void_f.id = &"test_void"
	FishDatabase._all.append(void_f)
	var saw_void := false
	for i in 300:
		saw_void = saw_void or _fisher.pick_fish(0).id == &"test_void"
	FishDatabase._all.erase(void_f)
	_check(not saw_void, "Void fish are never hooked without a Void-attuned rod")

	# --- Travel powers
	_reset(500)
	GameState.gold = 5000
	GameState.buy_next_boat()
	var ember: RegionData = GameState.regions[&"ember_coast"]
	_check(GameState.travel_fuel(ember) == 12 and is_equal_approx(GameState.travel_time(ember), 0.5 / 1.2), "baseline trip: 12 fuel, half a day / Skiff speed")
	GameState.unlock_power(&"tidepull")
	GameState.unlock_power(&"current_rider")
	_check(is_equal_approx(GameState.travel_time(ember), 0.5 / 1.2 / 1.3), "Current Rider: trips take 30% less time")
	_reset(500)
	GameState.gold = 5000
	GameState.buy_next_boat()
	GameState.unlock_power(&"static_snap")
	GameState.unlock_power(&"surge_dash")
	_check(GameState.travel_fuel(ember) == 12, "Surge Dash needs a shop in the destination")
	GameState.owned_shops.append(&"ember_coast")
	_check(GameState.travel_fuel(ember) == 0 and GameState.travel_time(ember) == 0.1, "Surge Dash: free, nearly instant hop to a shop region")
	var gold_before := GameState.gold
	_check(GameState.travel_to(&"ember_coast") and GameState.gold == gold_before, "dashing costs no gold")

	# --- Auction powers
	_reset(500)
	GameState.buy_shop(&"coral_isles")
	GameState.unlock_power(&"tidepull")
	GameState.unlock_power(&"current_rider")
	GameState.unlock_power(&"smooth_talker")
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	var mgr := AuctionManager.new()
	mgr.set_process(false)
	add_child(mgr)
	GameState.fish_caught.emit(guppy)
	var rec: CatchRecord = Inventory.catches[0]
	var counts := {}
	for i in 200:
		mgr.start(rec, 5, 8, false, &"coral_isles", 3)
		counts[mgr.round_count] = true
	var lo_r := 99
	var hi_r := 0
	for k: int in counts:
		lo_r = mini(lo_r, k)
		hi_r = maxi(hi_r, k)
	_check(lo_r == 7 and hi_r == 10, "Smooth Talker: 7-10 rounds instead of 6-9 (%d-%d)" % [lo_r, hi_r])

	# Heat of Bidding: same seed, first-round bids climb faster.
	var higher := 0
	for s in 12:
		var prices: Array[int] = []
		for with_power in [false, true]:
			_reset(500)
			GameState.buy_shop(&"coral_isles")
			GameState.fish_caught.emit(FishDatabase.get_by_id(&"tidecaller_turtle"))
			if with_power:
				GameState.unlock_power(&"searing_hook")
				GameState.unlock_power(&"lava_step")
				GameState.unlock_power(&"heat_of_bidding")
			seed(500 + s)
			mgr.start(Inventory.catches[0], 20, 40, false, &"coral_isles", 3)
			while mgr.state != AuctionManager.State.DONE and mgr.round_index < 2:
				mgr.advance(0.25)
			prices.append(mgr.current_price)
		if prices[1] > prices[0]:
			higher += 1
		if prices[1] < prices[0]:
			_check(false, "Heat of Bidding never lowers round-1 prices (seed %d: %d vs %d)" % [s, prices[1], prices[0]])
	_check(higher >= 3, "Heat of Bidding raises first-round prices (%d of 12 seeds higher)" % higher)

	# Quick Gavel: close at 90% of the top bid, never below reserve.
	_reset(500)
	GameState.buy_shop(&"coral_isles")
	GameState.unlock_power(&"static_snap")
	GameState.unlock_power(&"surge_dash")
	GameState.unlock_power(&"quick_gavel")
	var gavelled := 0
	var refused_checked := false
	for s in 20:
		GameState.fish_caught.emit(FishDatabase.get_by_id(&"tidecaller_turtle"))
		var r: CatchRecord = Inventory.catches[-1]
		seed(900 + s)
		mgr.start(r, 20, 30, false, &"coral_isles", 3)
		var sales: Array = []
		var cb := func(sale: AuctionSale) -> void: sales.append(sale)
		mgr.auction_finished.connect(cb)
		var guard := 0
		while mgr.state != AuctionManager.State.DONE and guard < 2000:
			mgr.advance(0.25)
			guard += 1
			if mgr.leader != null and mgr.state == AuctionManager.State.ROUNDS:
				var top := mgr.current_price
				if mgr.gavel_available():
					var gold0 := GameState.gold
					_check(mgr.quick_gavel(), "gavel closes the auction")
					var sale: AuctionSale = sales[0]
					_check(sale.sold and sale.price == floori(top * 0.9) and sale.price >= 30 and GameState.gold == gold0 + sale.net, "Quick Gavel sells at 90%% of the top bid (%d -> %d)" % [top, sale.price])
					gavelled += 1
					break
				elif floori(top * 0.9) < 30 and not refused_checked:
					refused_checked = true
					_check(not mgr.quick_gavel(), "gavel refuses when 90 percent would fall below the reserve")
		mgr.auction_finished.disconnect(cb)
		if mgr.state != AuctionManager.State.DONE:
			while mgr.state != AuctionManager.State.DONE:
				mgr.advance(0.5)
		if gavelled >= 3:
			break
	_check(gavelled >= 1, "Quick Gavel was usable in a real auction (%d)" % gavelled)

	# --- Steam Cast: cooked fish
	_reset(500)
	GameState.unlock_power(&"searing_hook")
	GameState.unlock_power(&"tidepull")
	_check(GameState.fusion_active(&"steam_cast"), "Fire + Water active: Steam Cast")
	GameState.fish_caught.emit(guppy)
	var plain: CatchRecord = Inventory.catches[0]
	var cooked: CatchRecord = CatchRecord.new(guppy, 1)
	cooked.cooked = true
	Inventory.catches.append(cooked)
	var chef := BidderDatabase.get_by_id(&"chef")
	var aq := BidderDatabase.get_by_id(&"aquarium_owner")
	var t_plain := AuctionBidder.taste_for(chef.kind, guppy, [], false, false)
	var t_cooked := AuctionBidder.taste_for(chef.kind, guppy, [], false, true)
	_check(is_equal_approx(t_cooked / t_plain, 1.6), "Chefs pay 60 percent more for cooked fish")
	_check(is_equal_approx(AuctionBidder.taste_for(aq.kind, guppy, [], false, true) / AuctionBidder.taste_for(aq.kind, guppy, [], false, false), 0.4), "Aquarium Owners pay 60 percent less for cooked fish")
	GameState.day += 5
	_check(is_equal_approx(plain.freshness(), 0.75) and cooked.freshness() == 1.0, "cooked fish never go stale (%.2f vs %.2f)" % [plain.freshness(), cooked.freshness()])

	# --- Save/load keeps powers, active elements, rod element and cooked fish
	_reset(500)
	GameState.rod = GameState.rods[3]
	GameState.unlock_power(&"tidepull")
	GameState.unlock_power(&"current_rider")
	GameState.unlock_power(&"searing_hook")
	GameState.set_rod_element(E.WATER)
	GameState.fish_caught.emit(guppy)
	Inventory.catches[0].cooked = true
	var essence := Inventory.essence.duplicate()
	var active := GameState.active_elements.duplicate()
	SaveSystem.save_game()
	_reset()
	_check(SaveSystem.load_game(), "load")
	_check(GameState.is_unlocked(&"current_rider") and GameState.is_unlocked(&"searing_hook") and GameState.unlocked_powers.size() == 3, "unlocked powers restored")
	_check(GameState.active_elements == active and GameState.rod_element == E.WATER and GameState.effective_rod_element() == E.WATER, "active elements and rod element restored")
	_check(Inventory.essence == essence and Inventory.catches[0].cooked, "essence and cooked flag restored")
	SaveSystem.delete_save()

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

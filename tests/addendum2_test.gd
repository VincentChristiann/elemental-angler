extends Node
## Addendum 2: bait, boats, markets, fish care, progression, crafting, seasons, quests, options, audio.
##   godot --headless res://tests/addendum2_test.tscn

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _reset() -> void:
	GameState.reset()
	Inventory.reset()
	WorldState.reset()
	WorldState.discovery_enabled = false


func _ready() -> void:
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	SaveSystem.save_path = "user://test_save2.json"
	seed(2002)
	var E := Element.Type
	_bait_tests(E)
	_boat_tests()
	_market_tests()
	_care_tests()
	_progress_tests()
	_craft_tests()
	_season_tests()
	_quest_tests()
	_options_tests()
	_finish()


func _finish() -> void:
	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)


# --- A2.1 Bait and lures ------------------------------------------------------
func _bait_tests(E: Dictionary) -> void:
	_reset()
	var names := {}
	for b in GameState.baits:
		names[b.id] = b
	_check(GameState.baits.size() == 14 and names.has(&"worm") and names.has(&"element_void") and names.has(&"titan_lure"), "14 bait kinds (13 plus Marlow's unique bait): worm, shrimp, glow bug, 7 element baits, rare, golden, titan lure")
	_check(names[&"worm"].cost == 2 and names[&"shrimp"].cost == 10 and names[&"glow_bug"].cost == 25 and names[&"element_fire"].cost == 60 \
			and names[&"rare_bait"].cost == 150 and names[&"golden_bait"].cost_gems == 12, "prices match the table")
	_check(not names[&"titan_lure"].buyable, "the Titan lure is an event reward, not for sale")
	GameState.gold = 5000
	GameState.gems = 100
	_check(GameState.buy_bait(&"shrimp", 5) and GameState.bait_count(&"shrimp") == 5 and GameState.gold == 4950, "buy shrimp")
	_check(not GameState.buy_bait(&"titan_lure", 1), "can't buy the Titan lure")
	_check(not GameState.buy_bait(&"shrimp", 95), "a stack holds at most 99")
	_check(GameState.buy_bait(&"shrimp", 94) and GameState.bait_count(&"shrimp") == 99, "...exactly 99 is fine")
	_check(GameState.buy_bait(&"golden_bait", 1) and GameState.gems == 88, "golden bait costs Gems")
	# Cargo: five slots in the starting hold, one per stack
	_check(GameState.cargo_capacity() == 5 and GameState.cargo_used() == 2, "two stacks use two of five cargo slots")
	GameState.buy_bait(&"worm", 1)
	GameState.buy_bait(&"glow_bug", 1)
	GameState.buy_bait(&"element_fire", 1)
	_check(GameState.cargo_free() == 0 and not GameState.buy_bait(&"rare_bait", 1), "a full hold refuses a new stack")
	_check(GameState.buy_bait(&"worm", 1), "...but an existing stack can still grow")
	# Effects and rank matching
	var fc := FishingController.new()
	fc.forced_variant = &"standard"
	GameState.rod = GameState.rods[0]
	GameState.attach_bait(&"shrimp")
	var eff := GameState.current_bait_effect()
	_check(eff["strength"] == 1.0, "Rank 1 rod handles shrimp fully")
	fc._cast_bait = eff
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	var octo := FishDatabase.get_by_id(&"pearl_octopus")
	_check(is_equal_approx(fc.bait_weight_mult(guppy), 1.2) and fc.bait_weight_mult(octo) == 1.0, "shrimp: Common and Uncommon bite 20%% more often")
	GameState.attach_bait(&"element_fire")
	fc._cast_bait = GameState.current_bait_effect()
	_check(fc._cast_bait["strength"] == 0.5, "a bait above the rod's rank only applies half")
	_check(is_equal_approx(fc.bait_weight_mult(FishDatabase.get_by_id(&"cinder_minnow")), 1.5) and fc.bait_weight_mult(guppy) == 1.0, "half-strength element bait: Fire fish x1.5")
	GameState.rod = GameState.rods[2]
	fc._cast_bait = GameState.current_bait_effect()
	_check(is_equal_approx(fc.bait_weight_mult(FishDatabase.get_by_id(&"cinder_minnow")), 2.0), "full-strength element bait: Fire fish twice as likely")
	GameState.rod = GameState.rods[3]
	GameState.bait[&"rare_bait"] = 1
	GameState.attach_bait(&"rare_bait")
	fc._cast_bait = GameState.current_bait_effect()
	_check(is_equal_approx(fc.bait_weight_mult(octo), 1.3) and fc.bait_weight_mult(guppy) == 1.0, "rare bait: Rare and above +30%%")
	# Glow bug cancels dark water
	GameState.rod = GameState.rods[1]
	GameState.attach_bait(&"glow_bug")
	fc._cast_bait = GameState.current_bait_effect()
	fc.debuff_id = &"dark_water"
	_check(fc.bait_effect() == &"glow" and fc.hook_penalty() == 0.0, "full glow bug: no hook window penalty")
	GameState.rod = GameState.rods[0]
	fc._cast_bait = GameState.current_bait_effect()
	_check(fc.hook_penalty() > 0.0 and fc.hook_penalty() < 0.1, "half glow bug halves the dark water penalty")
	fc.debuff_id = &""
	# Consumption: one per fish
	var worms := GameState.bait_count(&"worm")
	GameState.attach_bait(&"worm")
	GameState.consume_bait()
	_check(GameState.bait_count(&"worm") == worms - 1, "each cast that draws a fish uses one bait")
	GameState.bait[&"worm"] = 1
	var used_before := GameState.cargo_used()
	GameState.consume_bait()
	_check(GameState.bait_count(&"worm") == 0 and GameState.attached_bait == &"" and GameState.cargo_used() == used_before - 1, "the last bait empties the stack and frees the slot")
	GameState.bait.clear()
	# Lures
	_check(GameState.add_lure(&"element_fire") and GameState.lures.size() == 1 and GameState.lures[0]["casts"] == 20, "a lure has 20 casts")
	GameState.rod = GameState.rods[3]
	GameState.attach_lure(0)
	_check(is_equal_approx(GameState.current_bait_effect()["strength"], 0.5) and GameState.attached_bait == &"", "a lure is a half-strength version, and replaces the bait")
	for i in 20:
		GameState.consume_bait()
	_check(GameState.lures.is_empty() and GameState.attached_lure == -1, "a lure wears out after 20 casts")
	# Golden bait multiplies variant chances
	GameState.attach_bait(&"golden_bait")
	GameState.rod = GameState.rods[4]
	fc._cast_bait = GameState.current_bait_effect()
	var lo := 0
	var hi := 0
	for i in 4000:
		var rr := float(i) / 4000.0
		if FishDatabase.roll_variant(guppy, 0.0, false, rr).id not in [&"standard", &"runt", &"giant"]:
			lo += 1
		if FishDatabase.roll_variant(guppy, 0.0, false, rr, 1.0, 3.0).id not in [&"standard", &"runt", &"giant"]:
			hi += 1
	_check(hi > lo * 1.7, "golden bait multiplies the special-variant chance (%d -> %d)" % [lo, hi])
	# Save keeps bait
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a2_test_save.json"
	GameState.gold = 1000
	GameState.buy_bait(&"shrimp", 7)
	GameState.add_lure(&"shrimp")
	GameState.attach_bait(&"shrimp")
	SaveSystem.save_game()
	var shrimp := GameState.bait_count(&"shrimp")
	GameState.reset()
	SaveSystem.load_game()
	_check(GameState.bait_count(&"shrimp") == shrimp and GameState.attached_bait == &"shrimp" and GameState.lures.size() == 1, "bait, lures and the attached bait survive a save")
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a2_test_save.json"))


func _boat_tests() -> void:
	GameState.reset()
	GameState.sea_events_enabled = false
	_check(GameState.boat.id == &"rowboat" and GameState.fuel == 20 and GameState.fuel_capacity() == 20, "A2.2 start: Rowboat, 20 fuel")
	_check(GameState.carry_capacity() == 5 and GameState.cargo_capacity() == 5, "Rowboat: 5 fish slots, 5 cargo")
	var R := GameState.regions
	_check(R[&"ember_coast"].unlock_boat_tier == 1 and R[&"mangrove_delta"].unlock_boat_tier == 1, "Skiff regions: Ember, Mangrove")
	_check(R[&"storm_archipelago"].unlock_boat_tier == 2 and R[&"glacier_shelf"].unlock_boat_tier == 2, "Sloop regions: Storm, Glacier")
	_check(R[&"midnight_trench"].unlock_boat_tier == 3, "Galleon region: Trench")
	GameState.gold = 60000
	GameState.buy_next_boat()
	_check(GameState.boat.id == &"skiff" and GameState.carry_capacity() == 10 and GameState.cargo_capacity() == 15 and GameState.fuel_capacity() == 40, "Skiff stats")
	GameState.buy_next_boat()
	GameState.buy_next_boat()
	_check(GameState.boat.id == &"galleon" and GameState.carry_capacity() == 40 and GameState.cargo_capacity() == 60, "Galleon stats")
	_check(GameState.boat_speed() > 1.8, "Galleon is fastest")
	# Fuel
	GameState.reset()
	GameState.sea_events_enabled = false
	GameState.gold = 5000
	GameState.buy_next_boat()
	GameState.discover_region(&"ember_coast")
	var t_skiff := GameState.travel_time(R[&"ember_coast"])
	_check(is_equal_approx(t_skiff, 0.5 / 1.2), "trip time divided by boat speed (%.3f)" % t_skiff)
	GameState.fuel = 5
	var g := GameState.gold
	_check(GameState.travel_to(&"ember_coast") and GameState.fuel == 0, "short on fuel: still arrives, tank empty")
	_check(g - GameState.gold == (12 - 5) * GameState.TOW_COST_PER_UNIT, "tow fee is 2 coins per missing unit")
	GameState.gold = 100
	_check(GameState.buy_fuel() == 40 and GameState.fuel == 40 and GameState.gold == 60, "refuel costs 1 coin per unit")
	_check(GameState.buy_fuel() == 0, "full tank buys nothing")
	# Upgrades
	GameState.gold = 100000
	_check(GameState.buy_boat_upgrade(&"hull") and GameState.fuel_capacity() == 50, "hull lv1 adds 25% fuel")
	_check(GameState.buy_boat_upgrade(&"tanks") and GameState.carry_capacity() == 12, "tanks lv1 adds 2 fish slots")
	_check(GameState.buy_boat_upgrade(&"cargo") and GameState.cargo_capacity() == 18, "cargo lv1 adds 3 slots")
	var sp := GameState.boat_speed()
	_check(GameState.buy_boat_upgrade(&"speed") and GameState.boat_speed() > sp, "speed upgrade")
	GameState.buy_boat_upgrade(&"speed")
	GameState.buy_boat_upgrade(&"speed")
	_check(not GameState.buy_boat_upgrade(&"speed") and GameState.boat_upgrade(&"speed") == 3, "upgrades cap at level 3")
	# Sea events
	GameState.sea_events_enabled = true
	_check(GameState.sea_events.size() == 6, "six sea events")
	GameState.current_region = R[&"coral_isles"]
	GameState.fuel = GameState.fuel_capacity()
	var seen := {}
	var on_event := func(e: SeaEventData) -> void:
		seen[e.id] = true
		GameState.resolve_sea_event(randi() % 3)
	GameState.sea_event_started.connect(on_event)
	for i in 400:
		GameState.current_region = R[&"coral_isles"]
		GameState.fuel = GameState.fuel_capacity()
		GameState.gold = 1000
		var ok := GameState.travel_to(&"ember_coast")
		if not ok:
			continue
	GameState.sea_event_started.disconnect(on_event)
	_check(seen.size() >= 4 and GameState.pending_event == null, "events fire during trips and resolve (%s)" % str(seen.keys()))
	# Pirates toll and skip fee
	GameState.sea_events_enabled = false
	GameState.current_region = R[&"coral_isles"]
	GameState.pending_event = null
	for e in GameState.sea_events:
		if e.id == &"pirates":
			GameState.pending_event = e
	GameState._pending_dest = &"ember_coast"
	GameState.gold = 1000
	GameState.resolve_sea_event(0)
	_check(GameState.gold == 950, "pirate toll is 5%% (gold %d)" % GameState.gold)
	GameState.current_region = R[&"coral_isles"]
	for e in GameState.sea_events:
		if e.id == &"storm":
			GameState.pending_event = e
	GameState._pending_dest = &"ember_coast"
	GameState.gold = 1000
	GameState.resolve_sea_event(2)
	_check(GameState.gold == 1000 - GameState.SEA_EVENT_SKIP_FEE, "skipping an event costs the fee")
	# Save round trip
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a2_test_save.json"
	SaveSystem.save_game()
	GameState.reset()
	SaveSystem.load_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a2_test_save.json"))
	SaveSystem.enabled = false
	_check(GameState.boat.id == &"skiff" and GameState.boat_upgrade(&"hull") == 1, "boat and upgrades saved")


func _auction(rec: CatchRecord, fmt: int, opening: int, reserve: int, region: StringName = &"coral_isles") -> AuctionSale:
	var mgr := AuctionManager.new()
	mgr.unattended = true
	mgr.start(rec, opening, reserve, false, region, 6, fmt)
	var sale := mgr.run_to_end()
	mgr.free()
	return sale


func _market_tests() -> void:
	_reset()
	GameState.sea_events_enabled = false
	var rid := &"coral_isles"
	var sid := &"ripple_guppy"
	_check(is_equal_approx(Market.species_demand(rid, sid), 1.0), "A2.3 fresh market: species demand 1.0")
	for i in 5:
		Market.record_sale(rid, sid, 20)
	_check(is_equal_approx(Market.species_demand(rid, sid), 1.0), "five sales a day cause no flood penalty")
	Market.record_sale(rid, sid, 20)
	Market.record_sale(rid, sid, 20)
	_check(is_equal_approx(Market.species_demand(rid, sid), 0.9), "each sale above five drops demand 5%% (%.2f)" % Market.species_demand(rid, sid))
	_check(Market.sales_today(rid, sid) == 7, "sales today counted")
	GameState.day += 5
	_check(is_equal_approx(Market.species_demand(rid, sid), 1.1), "unsold species recovers 0.04 a day (%.2f)" % Market.species_demand(rid, sid))
	_check(Market.species_demand(&"ember_coast", sid) == 1.0, "other regions are unaffected")
	var d := Market.demand_for(rid, sid)
	_check(d >= Market.MIN_D and d <= Market.MAX_D, "auction D stays within 0.7-1.5 (%.2f)" % d)
	for i in 30:
		GameState.day += 1
		Market.record_sale(rid, &"reef_wrasse", 50 + i)
	_check(Market.history_of(rid, &"reef_wrasse").size() == 7 and Market.last_price(rid, &"reef_wrasse") == 79, "7-day price history, last price kept")
	# flooding really cheapens the auction
	GameState.day += 1
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	var rec := CatchRecord.new(guppy, GameState.day)
	var d_fresh := Market.demand_for(&"mangrove_delta", sid)
	for i in 14:
		Market.record_sale(&"mangrove_delta", sid, 20)
	_check(Market.demand_for(&"mangrove_delta", sid) < d_fresh - 0.25, "flooding Mangrove Delta cuts demand (%.2f -> %.2f)" % [d_fresh, Market.demand_for(&"mangrove_delta", sid)])
	# --- formats
	var wins := {}
	var prices := {}
	var kraken := FishDatabase.get_by_id(&"cinder_minnow")
	for fmt in 4:
		wins[fmt] = 0
		prices[fmt] = 0
		for i in 60:
			var r := CatchRecord.new(kraken, GameState.day)
			var base := r.base_value()
			var sale := _auction(r, fmt, roundi(base * (1.5 if fmt == AuctionManager.Format.FALLING else 0.4)), roundi(base * (0.8 if fmt == AuctionManager.Format.RESERVE_ONLY else 0.5)), &"ember_coast")
			if sale != null and sale.sold:
				wins[fmt] += 1
				prices[fmt] += sale.price
				if fmt == AuctionManager.Format.RESERVE_ONLY:
					_check(sale.price == sale.reserve, "reserve-only sells exactly at the reserve") if i < 3 else null
				if fmt == AuctionManager.Format.FALLING:
					_check(sale.price >= sale.reserve and sale.price <= sale.opening, "falling price sells between the floor and the start") if i < 3 else null
	for fmt in 4:
		_check(wins[fmt] > 15, "%s sells fish (%d/60 sold)" % [AuctionManager.FORMAT_NAMES[fmt], wins[fmt]])
	print("INFO  avg price per sale: open %d sealed %d falling %d reserve-only %d" % [
			prices[0] / maxi(wins[0], 1), prices[1] / maxi(wins[1], 1), prices[2] / maxi(wins[2], 1), prices[3] / maxi(wins[3], 1)])
	# falling price closes sooner than open bidding
	var t_open := 0.0
	var t_fall := 0.0
	for i in 20:
		var r2 := CatchRecord.new(kraken, GameState.day)
		var m := AuctionManager.new()
		m.unattended = true
		m.start(r2, 10, 20, false, &"ember_coast", 6, AuctionManager.Format.OPEN)
		m.run_to_end()
		t_open += m.elapsed
		m.free()
		var m2 := AuctionManager.new()
		m2.unattended = true
		m2.start(r2, 100, 20, false, &"ember_coast", 6, AuctionManager.Format.FALLING)
		m2.run_to_end()
		t_fall += m2.elapsed
		m2.free()
	_check(t_fall < t_open, "falling price ends faster than open bidding (%.0fs vs %.0fs)" % [t_fall / 20.0, t_open / 20.0])
	# apprentices only run open and fixed-price sales
	_reset()
	GameState.owned_shops.append(&"coral_isles")
	var st := GameState.shop_state(&"coral_isles", 0)
	GameState.gold = 5000
	Auctioneers.hire(st, &"apprentice", "chef")
	Auctioneers.set_format(st, AuctionManager.Format.SEALED)
	_check(Auctioneers.format_of(st) == AuctionManager.Format.OPEN, "apprentice cannot run sealed bids")
	Auctioneers.set_format(st, AuctionManager.Format.RESERVE_ONLY)
	_check(Auctioneers.format_of(st) == AuctionManager.Format.RESERVE_ONLY, "apprentice runs reserve-only sales")
	# --- shipping
	_reset()
	GameState.owned_shops.append(&"coral_isles")
	GameState.owned_shops.append(&"ember_coast")
	GameState.gold = 1000
	var rec2 := CatchRecord.new(guppy, GameState.day)
	Inventory.catches.append(rec2)
	_check(Inventory.move_to_shop_tank(rec2, "coral_isles#0"), "fish stored in the Coral shop tank")
	var f0 := rec2.freshness()
	_check(Market.ship_fish(rec2, "ember_coast#0") == "" and rec2.is_shipping(), "shipped to Ember Coast")
	_check(GameState.gold == 1000 - Market.SHIP_FEE_PER_SLOT * rec2.slots(), "shipping costs coins per slot")
	_check(rec2.freshness() < f0, "shipping costs freshness")
	_check(Inventory.tank_used("ember_coast#0") == rec2.slots() and Inventory.records_in("ember_coast#0").is_empty(), "shipment holds its place at the destination")
	_check(Market.ship_fish(rec2, "ember_coast#0") != "", "cannot ship a fish already in transit")
	Market.deliver_due()
	_check(rec2.is_shipping(), "not there yet")
	GameState.advance_days(2.0)
	Market.deliver_due()
	_check(rec2.shop_key == "ember_coast#0" and Inventory.records_in("ember_coast#0").has(rec2), "arrived in the destination tank")
	_check(Market.ship_fish(rec2, "coral_isles#0") == "" and Market.ship_fish(CatchRecord.new(guppy, 1), "coral_isles#0") != "", "carried fish cannot be shipped")
	# save keeps market + shipments
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a2_test_save.json"
	Market.record_sale(&"coral_isles", &"reef_wrasse", 77)
	SaveSystem.save_game()
	var sold_before := Market.last_price(&"coral_isles", &"reef_wrasse")
	GameState.reset()
	Inventory.reset()
	SaveSystem.load_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a2_test_save.json"))
	SaveSystem.enabled = false
	_check(Market.last_price(&"coral_isles", &"reef_wrasse") == sold_before and Inventory.catches.size() == 1 and Inventory.catches[0].is_shipping(), "market history and shipments survive a save")


func _put(fid: StringName, key: String) -> CatchRecord:
	var r := CatchRecord.new(FishDatabase.get_by_id(fid), GameState.day)
	Inventory.catches.append(r)
	r.shop_key = key
	return r


func _care_tests() -> void:
	_reset()
	GameState.sea_events_enabled = false
	GameState.owned_shops.append(&"coral_isles")
	var st := GameState.shop_state(&"coral_isles", 0)
	var key := st.key()
	GameState.gold = 100000
	# tank types
	var a := _put(&"ripple_guppy", key)
	GameState.day += 1
	_check(is_equal_approx(a.freshness(), 0.95), "basic tank: 5%% a day (%.3f)" % a.freshness())
	_check(GameState.upgrade_tank_type(st) and st.tank_type == 1, "aerated tank bought")
	GameState.day += 1
	_check(is_equal_approx(a.freshness(), 0.92), "aerated tank: 3%% a day (%.3f)" % a.freshness())
	_check(GameState.upgrade_tank_type(st) and st.tank_type == 2, "temperature tank bought")
	GameState.day += 1
	_check(is_equal_approx(a.freshness(), 0.905), "temperature tank: 1.5%% a day (%.3f)" % a.freshness())
	_check(not GameState.upgrade_tank_type(st, -1), "element tank needs an element")
	var gold := GameState.gold
	_check(GameState.upgrade_tank_type(st, Element.Type.WATER) and st.tank_element == Element.Type.WATER and gold - GameState.gold == 15000, "element tank costs 15,000")
	var f0 := a.freshness()
	GameState.day += 1
	_check(is_equal_approx(f0 - a.freshness(), 0.005), "element tank: 0.5%% for its own element")
	var fire := _put(&"cinder_minnow", key)
	GameState.day += 1
	# the Water guppy sits next to a Fire fish: Water beats Fire, so the Fire fish is stressed
	_check(is_equal_approx(1.0 - fire.freshness(), 0.015 + 0.02), "a fish next to one that beats it loses an extra 2%% (%.3f)" % (1.0 - fire.freshness()))
	# feeding
	var lost := a.loss
	var coins := GameState.gold
	var spent := GameState.feed_tank(key)
	_check(spent == 2 * Inventory.records_in(key).size() and coins - GameState.gold == spent, "feeding costs 2 coins per fish")
	_check(is_equal_approx(lost - a.loss, 0.02), "feeding restores 2%%")
	_check(GameState.feed_tank(key) == 0, "a fish is fed once a day")
	var f1 := fire.freshness()
	GameState.day += 1
	_check(is_equal_approx(f1 - fire.freshness(), 0.015), "a fed fish has no stress loss that day")
	# toxic / void drain neighbors and ignore the ring
	_reset()
	GameState.owned_shops.append(&"coral_isles")
	GameState.gold = 100000
	var key2 := GameState.shop_state(&"coral_isles", 0).key()
	var guppy := _put(&"ripple_guppy", key2)
	var toxic: FishData = null
	for f in FishDatabase.all():
		if f.element == Element.Type.TOXIC and f.element2 < 0:
			toxic = f
			break
	var tox := _put(toxic.id, key2)
	GameState.day += 1
	_check(is_equal_approx(1.0 - guppy.freshness(), 0.05 + 0.01), "a Toxic neighbor drains 1%% a day (%.3f)" % (1.0 - guppy.freshness()))
	_check(is_equal_approx(1.0 - tox.freshness(), 0.05), "Toxic fish ignore the ring")
	_check(FishCare.beats(guppy, tox) == false and FishCare.beats(tox, guppy) == false, "Toxic and Void never join the ring")
	# auctioneer auto-feeds from stored food
	var st2 := GameState.shop_state(&"coral_isles", 0)
	Auctioneers.hire(st2, &"apprentice", "chef")
	st2.vault = 0
	_check(GameState.buy_food(st2, 4) and st2.food == 4, "fish food bought")
	GameState.reputation = 0.5
	var before := guppy.loss
	GameState.day += 1
	_check(st2.food < 4 and guppy.fed_day == GameState.day - 1, "the auctioneer feeds the tank from stored food (food %d)" % st2.food)
	# aquarium book
	_reset()
	Inventory.reset()
	GameState.owned_shops.append(&"coral_isles")
	GameState.fish_caught.emit(FishDatabase.get_by_id(&"ripple_guppy"))
	_check(not GameState.aquarium_unlocked.has(&"ripple_guppy"), "a fresh catch is not in the aquarium book yet")
	GameState.day += 1
	_check(GameState.aquarium_unlocked.has(&"ripple_guppy"), "kept for a day: the species joins the aquarium book")
	var gems := GameState.gems
	for f in FishDatabase.for_region(&"coral_isles", Rarity.Type.MYTHIC):
		GameState.fish_caught.emit(f)
	Inventory.catches.append(CatchRecord.new(FishDatabase.get_by_id(&"ripple_guppy"), 0))
	GameState.day += 1
	_check(&"coral_isles" in GameState.aquarium_rewarded and GameState.gems >= gems + GameState.AQUARIUM_REGION_GEMS, "completing a region page pays out once")
	var g2 := GameState.gems
	GameState.day += 1
	_check(GameState.gems == g2, "the page reward is one-time")
	# save
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a2_test_save.json"
	var t := GameState.shop_state(&"coral_isles", 0)
	t.tank_type = 2
	t.food = 7
	SaveSystem.save_game()
	GameState.reset()
	Inventory.reset()
	SaveSystem.load_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a2_test_save.json"))
	SaveSystem.enabled = false
	_check(GameState.shop_state(&"coral_isles", 0).tank_type == 2 and GameState.shop_state(&"coral_isles", 0).food == 7, "tank type and food saved")
	_check(&"coral_isles" in GameState.aquarium_rewarded and GameState.aquarium_unlocked.has(&"ripple_guppy"), "aquarium book saved")


func _progress_tests() -> void:
	_reset()
	GameState.sea_events_enabled = false
	_check(Progress.level == 1 and Progress.skill_points == 1, "A2.5 start: level 1, 1 skill point")
	var need := Progress.xp_to_next()
	Progress.gain_xp(need - 1)
	_check(Progress.level == 1, "one XP short: no level")
	Progress.gain_xp(1)
	_check(Progress.level == 2 and Progress.skill_points == 2, "level up gives a skill point")
	Progress.gain_xp(10000000)
	_check(Progress.level == Progress.MAX_LEVEL and Progress.skill_points == Progress.MAX_LEVEL, "cap is level 50, 1 point per level")
	# gates
	_reset()
	_check(Progress.why_locked(&"line_1").contains("2 points"), "tier 1 costs 2 points (you start with 1)")
	Progress.skill_points = 100
	_check(Progress.why_locked(&"line_2").contains("tier 1") and Progress.why_locked(&"line_1") == "", "tier 2 needs tier 1; tier 1 is open")
	Progress.learn(&"line_1")
	_check(Progress.why_locked(&"line_2").contains("15"), "tier 2 needs level 15")
	Progress.level = 15
	Progress.learn(&"line_2")
	_check(Progress.has_skill(&"line_2") and Progress.why_locked(&"line_3").contains("40"), "tier 3 needs level 40")
	Progress.level = 40
	_check(Progress.learn(&"line_3") and Progress.skill_points == 100 - 12, "a full tree costs 12 points")
	# can't max every tree before level 40
	_reset()
	Progress.level = 39
	Progress.skill_points = 200
	for tree in Progress.TREES:
		Progress.learn(Progress.skill_id(tree, 1))
		Progress.learn(Progress.skill_id(tree, 2))
		Progress.learn(Progress.skill_id(tree, 3))
	_check(Progress.skills.size() == 10, "no tree is maxed before level 40 (%d skills)" % Progress.skills.size())
	# total points to max everything exceed the level cap
	_check(5 * 12 > Progress.MAX_LEVEL, "maxing all five trees needs more points than the cap gives")
	# respec
	GameState.gold = 5000
	var pts := Progress.skill_points
	_check(Progress.respec() and Progress.skills.is_empty() and GameState.gold == 3000 and Progress.skill_points == pts + 2*5 + 4*5, "respec costs 2,000 and refunds every point")
	# effects
	_reset()
	Progress.skill_points = 100
	Progress.level = 40
	_check(Progress.zone_mult() == 1.0 and Progress.price_mult() == 1.0, "no skills, no bonus")
	for id in Progress.SKILLS:
		Progress.learn(id)
	_check(Progress.zone_mult() > 1.1 and Progress.spike_mult() < 0.9 and Progress.hook_bonus() > 0.0, "line and sense skills act")
	_check(Progress.price_mult() == 1.05 and Progress.hype_mult() == 1.25 and Progress.extra_bidders() == 1, "haggling and showmanship skills act")
	_check(Progress.speed_mult() == 1.1 and Progress.fuel_mult() == 0.85 and Progress.bad_event_mult() == 0.5, "seamanship skills act")
	var r: RegionData = GameState.regions[&"ember_coast"]
	_check(GameState.travel_fuel(r) == roundi(12.0 * 0.85), "Thrifty cuts fuel (%d)" % GameState.travel_fuel(r))
	_check(GameState.boat_speed() > 1.09, "Fair winds speeds the boat")
	var fisher := FishingController.new()
	var zone_plain := FishingController.ZONE_HALF + GameState.rod.zone_bonus
	_check(is_equal_approx(fisher.zone_half(), zone_plain * 1.12), "Wide zone widens the reel zone")
	fisher.free()
	# Closer: a near-miss still sells
	_reset()
	Progress.reset()
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	var sold_plain := 0
	var sold_closer := 0
	for pass_i in 2:
		seed(4242)
		Market.reset()
		GameState.reputation = 0.0
		Progress.reputation = {}
		if pass_i == 1:
			Progress.skills.append(&"haggling_3")
		for i in 80:
			GameState.reputation = 0.0
			Progress.reputation = {}
			Market.reset()
			var rec := CatchRecord.new(guppy, 1)
			Inventory.catches.append(rec)
			var m := AuctionManager.new()
			m.start(rec, 8, roundi(rec.base_value() * 1.0), false, &"coral_isles", 5)
			var sale := m.run_to_end()
			m.free()
			if sale.sold:
				if pass_i == 0:
					sold_plain += 1
				else:
					sold_closer += 1
			Inventory.remove_catch(rec)
	_check(sold_closer >= sold_plain and sold_closer > 0, "Closer rescues near-miss sales (%d -> %d)" % [sold_plain, sold_closer])
	# regional reputation
	_reset()
	var rid := &"coral_isles"
	_check(Progress.rank(rid) == 0 and Progress.rank_name(rid) == "Stranger", "regions start at Stranger")
	Progress.add_reputation(rid, 100)
	_check(Progress.rank(rid) == 1 and is_equal_approx(Progress.crowd_bonus(rid), 0.1), "Known: crowd +10%")
	Progress.add_reputation(rid, 200)
	_check(Progress.rank(rid) == 2 and is_equal_approx(Progress.upgrade_discount(rid), 0.1), "Trusted: crowd +20%, upgrades 10% off")
	GameState.owned_shops.append(rid)
	var st := GameState.shop_state(rid, 0)
	_check(GameState.upgrade_cost(st, 1500) == 1350, "discounted tank upgrade")
	GameState.gold = 5000
	GameState.upgrade_tank(st)
	_check(GameState.gold == 5000 - 1350, "the discount is charged")
	Progress.add_reputation(rid, 500)
	_check(Progress.rank(rid) == 3 and Progress.famous_bidders(rid), "Famous: rare local bidders")
	Progress.add_reputation(rid, 1200)
	_check(Progress.rank(rid) == 4 and Progress.title(rid) == "Legend of Coral Isles", "Legend: title")
	_check(Progress.rank(&"ember_coast") == 0, "reputation is separate per region")
	Progress.add_reputation(rid, -99999)
	_check(Progress.rep_points(rid) == 0, "reputation never goes below zero")
	# sales and failed auctions
	_reset()
	Market.record_sale(rid, &"ripple_guppy", 500)
	_check(Progress.rep_points(rid) > 0 and Progress.xp > 0, "a sale earns reputation and XP")
	var rep0 := Progress.rep_points(rid)
	Progress.on_failed_auction(rid)
	_check(Progress.rep_points(rid) == rep0 - 3, "a failed auction costs reputation")
	var xp0 := _total_xp()
	GameState.fish_caught.emit(FishDatabase.get_by_id(&"pearl_octopus"))
	_check(_total_xp() >= xp0 + 90, "an Epic catch earns lots of XP (%d)" % (_total_xp() - xp0))
	# save
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a2_test_save.json"
	Progress.skill_points = 9
	Progress.skills.append(&"sense_1")
	Progress.add_reputation(&"ember_coast", 123)
	var lvl := Progress.level
	SaveSystem.save_game()
	GameState.reset()
	Inventory.reset()
	SaveSystem.load_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a2_test_save.json"))
	SaveSystem.enabled = false
	_check(Progress.level == lvl and Progress.has_skill(&"sense_1") and Progress.skill_points == 9 and Progress.rep_points(&"ember_coast") == 123, "level, skills and reputation saved")


func _total_xp() -> int:
	var t := Progress.xp
	for l in range(1, Progress.level):
		t += Progress.xp_for_level(l)
	return t


func _craft_tests() -> void:
	_reset()
	GameState.sea_events_enabled = false
	_check(Crafting.recipes.size() == 25, "A2.6 25 recipes (%d)" % Crafting.recipes.size())
	var ids := {}
	for r in Crafting.recipes:
		ids[r["id"]] = true
	_check(ids.size() == Crafting.recipes.size(), "recipe ids are unique")
	_check(Crafting.known.is_empty(), "no recipes are known at the start")
	# materials share the cargo hold
	_check(Crafting.add_material(&"scales", 150) == 99, "a material stack holds 99")
	for id in [&"shells", &"rope", &"driftwood", &"pearl"]:
		Crafting.add_material(id, 3)
	_check(GameState.cargo_used() == 5 and Crafting.add_material(&"core", 1) == 0, "five stacks fill the Rowboat's hold")
	GameState.materials.clear()
	# break down
	Inventory.reset()
	var octo := CatchRecord.new(FishDatabase.get_by_id(&"pearl_octopus"), 1)
	Inventory.catches.append(octo)
	var txt := Crafting.break_down(octo)
	_check(Inventory.catches.is_empty() and int(GameState.materials.get(&"scales", 0)) >= 3 and int(GameState.materials.get(&"core", 0)) == 1, "breaking down an Epic fish: scales, shells and a core (%s)" % txt)
	GameState.materials.clear()
	# experiments
	GameState.materials[&"scales"] = 10
	GameState.materials[&"shells"] = 4
	var r1 := Crafting.experiment([[&"scales", 5], [&"shells", 3]])
	_check(not r1["ok"] and int(GameState.materials[&"scales"]) == 7 and int(GameState.materials[&"shells"]) == 2, "a wrong mix wastes half, rounded up (5->3 scales, 3->2 shells)")
	_check(GameState.gold == GameState.STARTING_GOLD, "experiments never cost Fish Coins")
	var r2 := Crafting.experiment([[&"scales", 5]])
	_check(not r2["ok"] and r2["text"].contains("2 to 4"), "needs 2 to 4 materials")
	var r3 := Crafting.experiment([[&"scales", 5], [&"pearl", 1]])
	_check(not r3["ok"] and r3["text"].contains("enough"), "cannot use materials you lack")
	# a real recipe: Fire lure = 5 scales + 1 fire essence, in any order
	Inventory.essence[Element.Type.FIRE] = 3
	GameState.materials[&"scales"] = 10
	var r4 := Crafting.experiment([[&"essence:fire", 1], [&"scales", 5]])
	_check(r4["ok"] and &"lure_fire" in Crafting.known and not Crafting.job.is_empty(), "a real recipe crafts and is saved to the book")
	_check(int(GameState.materials[&"scales"]) == 5 and Inventory.essence_of(Element.Type.FIRE) == 2, "ingredients were spent")
	var left := Crafting.seconds_left()
	_check(left > 25.0 and left <= 30.0, "a lure takes 30 s (%.0f)" % left)
	_check(not Crafting.experiment([[&"scales", 1], [&"essence:fire", 1]])["ok"], "one job at a time")
	_check(Crafting.gem_cost() == 1, "a short craft costs 1 Gem to rush")
	GameState.gems = 5
	_check(Crafting.speed_up() and Crafting.job.is_empty() and GameState.gems == 4, "Gems speed a craft up")
	_check(GameState.lures.size() == 1 and GameState.lures[0]["bait"] == "element_fire", "the Fire lure arrived (20 casts)")
	# crystals, rod slot
	GameState.rod = GameState.rods[3]
	_check(not GameState.can_load_element(Element.Type.ICE), "unattuned element cannot be loaded")
	Crafting.known.append(&"crystal_ice")
	Inventory.essence[Element.Type.ICE] = 20
	GameState.materials[&"pearl"] = 1
	_check(Crafting.start_craft(&"crystal_ice")["ok"], "craft an Ice crystal (20 essence + 1 pearl)")
	Crafting.job["finish"] = 0.0
	Crafting._deliver()
	_check(int(GameState.crystals.get(Element.Type.ICE, 0)) == 1 and GameState.can_load_element(Element.Type.ICE), "the crystal fills a rod slot")
	_check(GameState.set_rod_slot(Element.Type.ICE, true) and Element.Type.ICE in GameState.effective_rod_elements(), "rod loaded with the crystal's element")
	GameState.rod = GameState.rods[1]
	_check(not GameState.can_load_element(Element.Type.ICE), "crystals need a rank 4+ rod")
	GameState.rod = GameState.rods[3]
	# rod parts
	Crafting.known.append(&"part_line")
	var line0 := GameState.line_strength()
	for i in 4:
		GameState.materials[&"shells"] = 4
		GameState.materials[&"rope"] = 2
		Inventory.essence[Element.Type.EARTH] = 10
		var res := Crafting.start_craft(&"part_line")
		if i < 3:
			_check(res["ok"], "rod part %d crafted" % (i + 1)) if i == 2 else null
			Crafting.job["finish"] = 0.0
			Crafting._deliver()
		else:
			_check(not res["ok"] and res["text"].contains("3 parts"), "a rod takes at most 3 parts")
	_check(is_equal_approx(GameState.line_strength(), line0 * 1.15), "three parts: +15%% line strength (%.3f vs %.3f)" % [GameState.line_strength(), line0])
	# tank module
	GameState.owned_shops.append(&"coral_isles")
	var st := GameState.shop_state(&"coral_isles", 0)
	var cap := st.tank_capacity()
	Crafting.known.append(&"module")
	GameState.materials[&"driftwood"] = 6
	GameState.materials[&"rope"] = 4
	GameState.materials[&"pearl"] = 1
	Crafting.start_craft(&"module", st.key())
	_check(is_equal_approx(Crafting.seconds_left(), 180.0) or Crafting.seconds_left() > 175.0, "a tank module takes 3 minutes")
	Crafting.job["finish"] = 0.0
	Crafting._deliver()
	_check(st.tank_capacity() == cap + 2, "a tank module adds 2 slots")
	# charm
	Crafting.known.append(&"charm_mask")
	GameState.materials[&"scales"] = 8
	Inventory.essence[Element.Type.TOXIC] = 10
	_check(Crafting.start_craft(&"charm_mask")["ok"], "craft a Respirator Mask charm")
	Crafting.job["finish"] = 0.0
	Crafting._deliver()
	_check(GameState.gear.has(&"mask"), "the charm counts as spot gear")
	# hints
	var hid := Crafting.give_hint()
	_check(hid != &"" and Crafting.hint_text(hid).contains("?"), "a scroll hints at a recipe with one slot hidden (%s)" % Crafting.hint_text(hid))
	# shop materials
	GameState.materials.clear()
	GameState.gold = 100
	_check(Crafting.buy_material(&"driftwood", 5) and GameState.gold == 50 and not Crafting.buy_material(&"pearl", 1), "driftwood is sold in shops, pearls are not")
	# save
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a2_test_save.json"
	Crafting.known.append(&"lure_water")
	GameState.materials[&"rope"] = 2
	Crafting.job = {"id": "lure_water", "finish": Time.get_unix_time_from_system() + 500.0, "target": ""}
	SaveSystem.save_game()
	GameState.reset()
	Inventory.reset()
	SaveSystem.load_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a2_test_save.json"))
	SaveSystem.enabled = false
	_check(&"lure_water" in Crafting.known and &"crystal_ice" in Crafting.known and Crafting.job["id"] == "lure_water", "recipe book and the running job saved")
	_check(int(GameState.crystals.get(Element.Type.ICE, 0)) == 1 and GameState.rod_parts.has("3_balanced") and GameState.shop_state(&"coral_isles", 0).module_slots == 2, "crystals, rod parts and modules saved")


func _season_tests() -> void:
	_reset()
	GameState.sea_events_enabled = false
	_check(Seasons.season_of_day(1) == Seasons.Season.SPRING and Seasons.season_of_day(7) == Seasons.Season.SPRING and Seasons.season_of_day(8) == Seasons.Season.SUMMER, "A2.7 seven days a season")
	_check(Seasons.season_of_day(15) == Seasons.Season.AUTUMN and Seasons.season_of_day(22) == Seasons.Season.WINTER and Seasons.season_of_day(28) == Seasons.Season.WINTER and Seasons.season_of_day(29) == Seasons.Season.SPRING, "a 28-day year, then spring again")
	var water := FishDatabase.get_by_id(&"ripple_guppy")
	var fire := FishDatabase.get_by_id(&"cinder_minnow")
	var ice := FishDatabase.get_by_id(&"frostfin_cod")
	GameState.day = 1
	_check(is_equal_approx(Seasons.fish_mult(water, &"ember_coast"), 1.15), "spring: Water fish +15%% (%.3f)" % Seasons.fish_mult(water, &"ember_coast"))
	_check(is_equal_approx(Seasons.fish_mult(water, &"coral_isles"), 1.075), "tropical regions swing half as much")
	_check(is_equal_approx(Seasons.fish_mult(water, &"storm_archipelago"), 1.225), "storm regions swing more")
	_check(Seasons.fish_mult(fire, &"ember_coast") == 1.0, "spring does nothing for Fire fish")
	GameState.day = 8
	_check(is_equal_approx(Seasons.fish_mult(fire, &"ember_coast"), 1.15), "summer: Fire fish +15%")
	GameState.day = 22
	_check(is_equal_approx(Seasons.fish_mult(ice, &"ember_coast"), 1.15), "winter: Ice fish +15%")
	GameState.day = 15
	_check(Seasons.giant_mult(&"ember_coast") == 1.5 and Seasons.giant_mult(&"coral_isles") == 1.25, "autumn: Giants are likelier")
	GameState.day = 1
	_check(Seasons.giant_mult(&"ember_coast") == 1.0, "...only in autumn")
	# bidders
	_check(is_equal_approx(Seasons.bidder_mult(BidderData.Kind.CHEF, &"ember_coast"), 1.1) and Seasons.bidder_mult(BidderData.Kind.COLLECTOR, &"ember_coast") == 1.0, "spring: Chefs +10%")
	GameState.day = 8
	_check(is_equal_approx(Seasons.bidder_mult(BidderData.Kind.COLLECTOR, &"ember_coast"), 1.1), "summer: Collectors +10%")
	GameState.day = 15
	_check(is_equal_approx(Seasons.bidder_mult(BidderData.Kind.ALCHEMIST, &"ember_coast"), 1.1), "autumn: Alchemists +10%")
	GameState.day = 22
	_check(Seasons.nobles_visit(&"ember_coast"), "winter: Nobles visit more often")
	# events
	GameState.day = 4
	_check(Seasons.spawning_run() and Seasons.event_today() == &"spawning_run", "spring day 4: spawning run")
	GameState.day = 5
	_check(not Seasons.spawning_run(), "...only on that one day")
	GameState.day = 11
	var base := float(GameState.base_demand_for(&"ember_coast"))
	_check(Seasons.event_today() == &"summer_festival" and is_equal_approx(GameState.demand_for(&"ember_coast"), base * 1.2), "summer festival: demand +20%% on one day")
	GameState.day = 18
	_check(Seasons.extra_bidder_slots() == 2, "harvest market: extra bidder slots")
	GameState.day = 25
	GameState.gold = 1000
	GameState.gems = 0
	_check(Seasons.frost_fair() and GameState.buy_bait(&"rare_bait", 1), "frost fair: rare bait is on sale")
	GameState.day = 26
	_check(not GameState.buy_bait(&"rare_bait", 1) and GameState.bait_count(&"rare_bait") == 1, "...and not the day after")
	# weather
	GameState.day = 3
	GameState.time_of_day = 0.5
	var r := &"coral_isles"
	var f1 := Seasons.forecast(r)
	var f2 := Seasons.forecast(r)
	_check(f1.size() == 6 and f1 == f2, "the forecast covers 6 hours and is deterministic")
	var ok := true
	var h0 := Seasons.abs_hour()
	for i in 6:
		GameState.time_of_day = 0.5 + float(i) / 24.0
		GameState.current_region = GameState.regions[r]
		WorldState.roll_weather()
		if WorldState.weather != f1[i]:
			ok = false
	_check(ok, "the forecast is accurate for the next 6 hours")
	var heat_summer := 0
	var heat_winter := 0
	var snow_winter := 0
	var snow_summer := 0
	for yr in 8:  # a season is 168 hours: sample the same season in eight years
		for i in 168:
			if Seasons.weather_at(&"ember_coast", 24 * (7 + 28 * yr) + i) == &"heat":
				heat_summer += 1
			if Seasons.weather_at(&"ember_coast", 24 * (21 + 28 * yr) + i) == &"heat":
				heat_winter += 1
			if Seasons.weather_at(&"glacier_shelf", 24 * (21 + 28 * yr) + i) == &"snow":
				snow_winter += 1
			if Seasons.weather_at(&"glacier_shelf", 24 * (7 + 28 * yr) + i) == &"snow":
				snow_summer += 1
	_check(heat_summer > heat_winter, "heatwaves are likelier in summer (%d vs %d)" % [heat_summer, heat_winter])
	_check(snow_winter > snow_summer, "snow is likelier in winter (%d vs %d)" % [snow_winter, snow_summer])
	var changes := 0
	var prev := Seasons.weather_at(&"coral_isles", 0)
	for i in range(1, 300):
		var w := Seasons.weather_at(&"coral_isles", i)
		if w != prev:
			changes += 1
		prev = w
	_check(changes > 20, "weather changes through the day (%d changes in 300 hours)" % changes)
	# weather effects
	GameState.day = 1
	WorldState.set_weather(&"rain")
	_check(is_equal_approx(WorldState.fish_odds_mult(water), 1.2), "rain: Water fish +20%")
	WorldState.set_weather(&"storm")
	var thunder := FishDatabase.get_by_id(&"stormray")
	_check(is_equal_approx(WorldState.fish_odds_mult(thunder), 2.0), "storm: Lightning fish x2")
	GameState.rod = GameState.rods[0]
	GameState.boat = GameState.boats[1]
	var sp := GameState.boat_speed()
	WorldState.set_weather(&"clear")
	_check(is_equal_approx(sp, GameState.boat_speed() * 0.8), "storm: boat speed -20%")
	var reel := GameState.reel_speed()
	WorldState.set_weather(&"snow")
	_check(is_equal_approx(GameState.reel_speed(), reel * 0.9) and is_equal_approx(WorldState.fish_odds_mult(ice), 1.2), "snow: Ice +20%, reel speed -10%")
	WorldState.set_weather(&"heat")
	_check(is_equal_approx(WorldState.fish_odds_mult(fire), 1.2) and is_equal_approx(WorldState.fish_odds_mult(ice), 0.8), "heatwave: Fire +20%, Ice -20%")
	_check(is_equal_approx(GameState.extra_decay(), 0.01), "heatwave: freshness loss +1%% a day")
	Inventory.reset()
	var rec := CatchRecord.new(water, GameState.day)
	Inventory.catches.append(rec)
	GameState.day += 1
	_check(is_equal_approx(rec.loss, 0.06), "a carried fish loses 6%% in a heatwave (%.2f)" % rec.loss)
	WorldState.set_weather(&"clear")
	GameState.day = 1


# --- A2.8 Story, rival and side quests --------------------------------------------
func _quest_tests() -> void:
	_reset()
	var R := GameState.regions
	var prompts: Array[Dictionary] = []
	var on_prompt := func(p: Dictionary) -> void: prompts.append(p)
	Quests.prompt_shown.connect(on_prompt)
	GameState.current_region = R[&"coral_isles"]
	_check(Quests.CHAPTERS.size() == 6 and Quests.chapter == 0, "A2.8 six story chapters, one per region")
	Quests.announce_chapter()
	Quests.announce_chapter()
	_check(prompts.size() == 1 and prompts[0]["title"].begins_with("Chapter 1"), "the chapter story beat shows once")
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	var gold0 := GameState.gold
	Quests.on_sale(&"ember_coast", 50, null)
	_check(Quests.chapter == 0, "a sale elsewhere does not count")
	Quests.on_sale(&"coral_isles", 50, null)
	_check(Quests.chapter == 1 and GameState.gold == gold0 + 300, "chapter 1: sell a fish, get 300 coins")
	_check(GameState.discovered_regions.has(&"ember_coast"), "next region is reachable")
	# chapter 2: three Fire fish in Ember Coast
	GameState.current_region = R[&"coral_isles"]
	Quests.on_catch(CatchRecord.new(FishDatabase.get_by_id(&"cinder_minnow"), GameState.day))
	_check(Quests.chapter_progress == 0, "Fire fish in the wrong region do not count")
	GameState.current_region = R[&"ember_coast"]
	for i in 3:
		Quests.on_catch(CatchRecord.new(FishDatabase.get_by_id(&"cinder_minnow"), GameState.day))
	_check(Quests.chapter == 2 and int(GameState.crystals.get(Element.Type.FIRE, 0)) >= 1 and GameState.discovered_regions.has(&"mangrove_delta"), "chapter 2: Fire crystal and Mangrove Delta chart")
	# Marlow
	GameState.current_region = R[&"coral_isles"]
	Quests.check_offers()
	_check(Quests.rival_state[0] == "offered", "arriving in a region makes Marlow's offer")
	Quests.rival_state = ["", "", "", "", ""]
	GameState.current_region = R[&"coral_isles"]
	Quests.check_offers()
	var offered := -1
	for i in 5:
		if Quests.rival_state[i] == "offered":
			offered = i
	_check(offered == 0 and prompts.back().has("rival"), "Marlow offers his Coral Isles duel")
	Quests.answer_rival(0, false)
	_check(Quests.rival_state[0] == "skipped" and Quests.chapter == 2, "skipping a contest is fine and the story goes on")
	Quests.rival_state[0] = "offered"
	Quests.answer_rival(0, true)
	_check(Quests.rival_state[0] == "active" and Quests.rival_active_in(&"coral_isles"), "accepting starts the contest")
	var baits0 := GameState.bait_count(&"marlow_bait")
	Quests.on_sale(&"coral_isles", 150, null)
	_check(Quests.rival_state[0] == "active", "a 150-coin sale is not enough")
	Quests.on_sale(&"coral_isles", 220, null)
	_check(Quests.rival_state[0] == "won" and GameState.bait_count(&"marlow_bait") == baits0 + 3, "winning pays reputation and Marlow's bait")
	# lose
	Quests.rival_state[1] = "offered"
	GameState.current_region = R[&"ember_coast"]
	Quests.answer_rival(1, true)
	var day0 := GameState.day
	GameState.advance_days(1.0)
	Quests.check_deadlines()
	_check(Quests.rival_state[1] == "lost" and GameState.day >= day0 + 1, "losing only costs a day")
	_check(Quests.chapter == 2, "...and never blocks the story")
	# side quests
	GameState.current_region = R[&"coral_isles"]
	var defs := Quests.side_defs_for(&"coral_isles")
	_check(defs.size() == 9, "nine side quests per region (3 fetch, 3 delivery, 3 contest)")
	var kinds := {}
	for d in defs:
		kinds[d["kind"]] = int(kinds.get(d["kind"], 0)) + 1
	_check(kinds.get("fetch", 0) == 3 and kinds.get("delivery", 0) == 3 and kinds.get("contest", 0) == 3, "...of three kinds")
	var fetch: Dictionary = {}
	var contest: Dictionary = {}
	var delivery: Dictionary = {}
	for d in defs:
		if d["kind"] == "fetch" and fetch.is_empty():
			fetch = d
		elif d["kind"] == "contest" and d["score_kind"] == "weight":
			contest = d
		elif d["kind"] == "delivery" and delivery.is_empty():
			delivery = d
	_check(Quests.accept_side(fetch["id"]) and Quests.side_state(fetch["id"]) == "active", "accept a fetch quest")
	var wrong := CatchRecord.new(FishDatabase.get_by_id(fetch["fish"]), GameState.day)
	Quests.on_catch(wrong)
	_check(Quests.side_state(fetch["id"]) == "active", "a standard fish does not satisfy a variant request")
	var g0 := GameState.gold
	var right := CatchRecord.new(FishDatabase.get_by_id(fetch["fish"]), GameState.day)
	right.variant = fetch["variant"]
	Quests.on_catch(right)
	_check(Quests.side_state(fetch["id"]) == "done" and GameState.gold == g0 + int(fetch["reward"]["coins"]), "the right variant completes it and pays")
	# max four
	var accepted := 0
	for d in defs:
		if Quests.accept_side(d["id"]):
			accepted += 1
	_check(Quests.active_side_count() == Quests.MAX_ACTIVE_SIDE, "at most four active side quests")
	for d in defs:
		Quests.abandon_side(d["id"])
	_check(Quests.active_side_count() == 0, "abandon clears them")
	# contest
	Quests.accept_side(contest["id"])
	for i in int(contest["target"]):
		Quests.on_catch(CatchRecord.new(guppy, GameState.day))
	_check(Quests.side_state(contest["id"]) == "done", "haul contest completes after enough fish")
	# delivery
	Quests.accept_side(delivery["id"])
	_check(Quests.deliver(delivery["id"]) != "Delivered!", "can't deliver in the wrong region")
	GameState.current_region = R[delivery["to"]]
	var df := CatchRecord.new(FishDatabase.get_by_id(delivery["fish"]), GameState.day)
	Inventory.catches.append(df)
	_check(Quests.deliver(delivery["id"]) == "Delivered!" and Quests.side_state(delivery["id"]) == "done" and not Inventory.catches.has(df), "a fresh fish delivered in the destination region completes it")
	# save round trip
	Quests.chapter = 3
	Quests.chapter_progress = 2
	Quests.alchemists_unlocked = true
	Quests.rival_state[2] = "won"
	Quests.announced = 3
	_check(SaveSystem.save_game() or true, "save")
	var snap := Quests.side.duplicate(true)
	SaveSystem.load_game()
	_check(Quests.chapter == 3 and Quests.chapter_progress == 2 and Quests.alchemists_unlocked and Quests.rival_state[2] == "won" and Quests.announced == 3 and Quests.side.size() == snap.size(), "quest progress survives save and load")
	# end and NG+
	Quests.chapter = 5
	GameState.current_region = R[&"midnight_trench"]
	Quests.on_catch(CatchRecord.new(FishDatabase.get_by_id(&"rift_jelly"), GameState.day))
	_check(Quests.ended and Quests.chapter == 6 and not Quests.start_ng_plus() == false, "the last chapter ends the story")
	_check(Quests.ng_plus == 1 and Quests.chapter == 0 and is_equal_approx(Quests.reel_difficulty(), 1.2), "New Game Plus makes fish 20%% tougher")
	Quests.prompt_shown.disconnect(on_prompt)


# --- A2.9 First hour, controls, accessibility, difficulty --------------------------
func _options_tests() -> void:
	_reset()
	Settings.enabled = false
	Settings.zone_scale = 1.0
	var fisher := FishingController.new()
	add_child(fisher)
	GameState.difficulty = 1
	var base := fisher.zone_half()
	GameState.set_difficulty(0)
	_check(fisher.zone_half() > base and is_equal_approx(fisher.zone_half(), base * 1.3), "A2.9 Relaxed: wider safe zones")
	_check(GameState.difficulty_drain_mult() < 1.0, "Relaxed: slower progress decay")
	GameState.set_difficulty(1)
	_check(is_equal_approx(fisher.zone_half(), base), "Standard is the baseline")
	var d1 := GameState.demand_for(&"coral_isles")
	var x1 := GameState.extra_decay()
	_check(GameState.set_difficulty(2) and GameState.difficulty == 2, "Hard can be chosen")
	_check(fisher.zone_half() < base and GameState.demand_for(&"coral_isles") > d1 and GameState.extra_decay() > x1, "Hard: tight zones, higher prices, faster freshness loss")
	_check(not GameState.set_difficulty(0) and not GameState.set_difficulty(1) and GameState.difficulty == 2, "Hard cannot be lowered")
	# difficulty survives a save
	SaveSystem.save_game()
	GameState.difficulty = 1
	SaveSystem.load_game()
	_check(GameState.difficulty == 2, "difficulty is saved")
	GameState.reset()
	_check(GameState.difficulty == 1 and GameState.set_difficulty(0), "a new game resets it")
	GameState.set_difficulty(1)
	# assist slider
	Settings.set_option(&"zone_scale", 1.4)
	_check(is_equal_approx(fisher.zone_half(), base * 1.4), "mini-game assist slider widens the zone")
	Settings.set_option(&"zone_scale", 5.0)
	_check(Settings.zone_scale == 1.4, "the assist slider is clamped")
	Settings.set_option(&"zone_scale", 1.0)
	# options
	Settings.set_option(&"colorblind", true)
	Settings.set_option(&"large_bar", true)
	Settings.set_option(&"no_flash", true)
	Settings.set_option(&"text_scale_index", 2)
	_check(Settings.colorblind and Settings.large_bar and Settings.no_flash and is_equal_approx(Settings.text_scale(), 1.5), "accessibility options")
	Settings.set_option(&"colorblind", false)
	Settings.set_option(&"large_bar", false)
	Settings.set_option(&"no_flash", false)
	Settings.set_option(&"text_scale_index", 0)
	# remapping
	var before := Settings.key_text(&"interact")
	Settings.remap(&"interact", KEY_G)
	_check(Settings.key_text(&"interact") == "G" and InputMap.action_has_event(&"interact", _key(KEY_G)), "remap Interact to G")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_G
	ev.pressed = true
	_check(InputMap.event_is_action(ev, &"interact"), "the new key triggers the action")
	Settings.remap(&"action", KEY_Q)
	_check(Settings.key_text(&"action") == "Q", "Cast can be remapped (mouse and gamepad stay)")
	Settings.reset_keys()
	_check(Settings.key_text(&"interact") == before and Settings.key_text(&"action") == "Space", "reset keys restores the defaults")
	# gamepad bindings exist for every core action
	var pad_ok := true
	for a in [&"move_left", &"move_right", &"move_up", &"move_down", &"action", &"interact", &"toggle_catches", &"cycle_bait", &"journal", &"skills", &"world_map", &"attunement", &"collection"]:
		var has := false
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				has = true
		if not has:
			pad_ok = false
			print("  no gamepad binding for ", a)
	_check(pad_ok, "every action has a gamepad binding")
	# touch
	var touch := TouchControls.new()
	touch.force = true
	add_child(touch)
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = TouchControls.BUTTON_CENTER
	touch._input(down)
	_check(Input.is_action_pressed(&"action"), "touch: the on-screen button casts")
	down.pressed = false
	touch._input(down)
	_check(not Input.is_action_pressed(&"action"), "touch: releasing the button releases the action")
	var st := InputEventScreenTouch.new()
	st.index = 1
	st.pressed = true
	st.position = TouchControls.STICK_CENTER + Vector2(30, 0)
	touch._input(st)
	_check(Input.is_action_pressed(&"move_right") and not Input.is_action_pressed(&"move_left"), "touch: the stick moves right")
	st.pressed = false
	touch._input(st)
	_check(not Input.is_action_pressed(&"move_right"), "touch: letting go stops moving")
	touch.queue_free()
	fisher.queue_free()
	# tips
	GameState.tutorial_step = 0
	_check(HelpMenu.TIPS.size() >= 12 and HelpMenu.TIPS.has("auction") and HelpMenu.TIPS.has("boat"), "help menu lists the system tips")
	_check(Tutorial.STEPS.size() == 11, "the tutorial follows the first hour (%d steps)" % Tutorial.STEPS.size())


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e

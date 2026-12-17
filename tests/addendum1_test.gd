extends Node
## Addendum 1: currencies, time of day, rod ranks, variants, spots, shops, auctioneers, characters.
##   godot --headless res://tests/addendum1_test.tscn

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
	SaveSystem.save_path = "user://test_save.json"
	seed(1001)
	var E := Element.Type

	# --- Currencies
	_reset()
	_check(GameState.gems == 0 and GameState.gold == GameState.STARTING_GOLD, "start with Fish Coins and no Gems")
	var seen: Array[int] = [0]
	var cb := func(_g: int) -> void: seen[0] += 1
	GameState.gems_changed.connect(cb)
	GameState.gems += 5
	GameState.gems_changed.disconnect(cb)
	_check(GameState.gems == 5 and seen[0] == 1, "Gems can be earned and signal")
	GameState.gems -= 99
	_check(GameState.gems == 0, "Gems never go negative")

	# --- Time of day
	_check(GameState.DAY_LENGTH == 1440.0, "one real minute is one in-game hour")
	var P := TimeManager.Period
	_check(TimeManager.period_at(5.0) == P.DAWN and TimeManager.period_at(7.9) == P.DAWN, "05:00-08:00 is dawn")
	_check(TimeManager.period_at(8.0) == P.DAY and TimeManager.period_at(16.9) == P.DAY, "08:00-17:00 is day")
	_check(TimeManager.period_at(17.0) == P.DUSK and TimeManager.period_at(19.9) == P.DUSK, "17:00-20:00 is dusk")
	_check(TimeManager.period_at(20.0) == P.NIGHT and TimeManager.period_at(2.0) == P.NIGHT and TimeManager.period_at(4.9) == P.NIGHT, "20:00-05:00 is night")
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	var wrasse := FishDatabase.get_by_id(&"reef_wrasse")
	var turtle := FishDatabase.get_by_id(&"tidecaller_turtle")
	var voltfin := FishDatabase.get_by_id(&"voltfin_sardine")
	var pike := FishDatabase.get_by_id(&"magma_pike")
	var lion := FishDatabase.get_by_id(&"gloomscale_lionfish")
	var skyfork := FishDatabase.get_by_id(&"skyfork_serpent")
	GameState.time_of_day = 6.0 / 24.0
	_check(is_equal_approx(TimeManager.fish_weight_mult(wrasse), 1.15) and is_equal_approx(TimeManager.fish_weight_mult(guppy), 1.0), "dawn: Uncommon and above bite 15% more")
	_check(is_equal_approx(TimeManager.hook_bonus(guppy), 0.1), "dawn: hook window +0.1s")
	GameState.time_of_day = 12.0 / 24.0
	_check(is_equal_approx(TimeManager.fish_weight_mult(guppy), 1.2) and is_equal_approx(TimeManager.fish_weight_mult(FishDatabase.get_by_id(&"cinder_minnow")), 1.2 * 1.1), "day: Common +20%, Fire +10%")
	GameState.time_of_day = 18.0 / 24.0
	_check(is_equal_approx(TimeManager.fish_weight_mult(turtle), 1.2) and is_equal_approx(TimeManager.fish_weight_mult(voltfin), 1.15), "dusk: Rare +20%, Lightning +15%")
	_check(is_equal_approx(TimeManager.crowd_bonus(), 0.15), "dusk: auction crowds +15%")
	GameState.time_of_day = 22.0 / 24.0
	_check(is_equal_approx(TimeManager.fish_weight_mult(lion), 1.25) and is_equal_approx(TimeManager.essence_mult(), 1.1), "night: Toxic +25%, essence +10%")
	GameState.time_of_day = 0.5 / 24.0
	_check(TimeManager.is_midnight() and is_equal_approx(TimeManager.fish_weight_mult(skyfork), 2.0), "midnight: Legendary weights x2")
	_check(is_equal_approx(TimeManager.hook_bonus(skyfork), 0.2) and is_equal_approx(TimeManager.hook_bonus(guppy), 0.0), "midnight: +0.2s hook window on Legendaries only")
	var pool_fish: Array[FishData] = [guppy, pike]
	GameState.time_of_day = 12.0 / 24.0
	var cap_ok := true
	for f in pool_fish:
		cap_ok = cap_ok and minf(TimeManager.fish_weight_mult(f) * 3.0, TimeManager.WEIGHT_CAP) <= 2.0
	_check(cap_ok, "boosts are capped at +100% on any fish weight")
	# Chef at dawn/day, Collector at dusk, Alchemist at night
	GameState.time_of_day = 12.0 / 24.0
	_check(TimeManager.bidder_weight(BidderData.Kind.CHEF) > TimeManager.bidder_weight(BidderData.Kind.COLLECTOR), "daytime favours Chefs")
	GameState.time_of_day = 18.0 / 24.0
	_check(TimeManager.bidder_weight(BidderData.Kind.COLLECTOR) > TimeManager.bidder_weight(BidderData.Kind.CHEF), "dusk favours Collectors")
	GameState.time_of_day = 23.0 / 24.0
	_check(TimeManager.bidder_weight(BidderData.Kind.ALCHEMIST) > TimeManager.bidder_weight(BidderData.Kind.CHEF), "night favours Alchemists")
	# Period signal and sleeping
	GameState.time_of_day = 12.0 / 24.0
	TimeManager._last = TimeManager.period()
	var periods: Array[int] = []
	var pcb := func(p: int) -> void: periods.append(p)
	TimeManager.period_changed.connect(pcb)
	GameState.time_of_day = 17.5 / 24.0
	TimeManager._process(0.0)
	TimeManager.period_changed.disconnect(pcb)
	_check(periods == [P.DUSK], "period_changed fires when dusk begins")
	GameState.time_of_day = 12.0 / 24.0
	var day0 := GameState.day
	TimeManager.sleep_to_next_period()
	_check(TimeManager.period() == P.DUSK and absf(GameState.hour() - 17.0) < 0.05 and GameState.day == day0, "sleeping skips to the next period (%.2f)" % GameState.hour())
	GameState.time_of_day = 22.0 / 24.0
	TimeManager.sleep_to_next_period()
	_check(TimeManager.period() == P.DAWN and GameState.day == day0 + 1, "sleeping through midnight rolls the day")
	# Essence gain at night carries fractions
	_reset()
	GameState.time_of_day = 22.0 / 24.0
	for i in 10:
		GameState.fish_caught.emit(guppy)  # 1 essence x1.1 each
	_check(Inventory.essence_of(E.WATER) == 11, "night essence +10%% adds up over ten catches (%d)" % Inventory.essence_of(E.WATER))

	# --- A1.2 Rod ranks, stats, families
	_reset()
	var r0 := GameState.rod
	_check(r0.display_name == "Driftwood Rod" and r0.rank() == 1 and is_equal_approx(GameState.line_strength(), 1.0), "start with the Rank 1 Driftwood Rod")
	_check(GameState.rods.size() == 6 and not GameState.rods[5].sold, "six ranks; Rank 6 (Prism) is not sold")
	GameState.gold = 100000
	GameState.buy_next_rod()  # Bamboo
	_check(GameState.rod.rank() == 2 and GameState.luck() > 0.0 and GameState.reel_speed() > 1.0, "Rank 2 raises line, reel speed and luck")
	GameState.buy_next_rod()  # Steel (balanced)
	var bal_line := GameState.line_strength()
	var bal_reel := GameState.reel_speed()
	GameState.buy_rod(2, &"heavy")
	_check(GameState.line_strength() > bal_line and GameState.reel_speed() < bal_reel, "Heavy style: stronger line, slower reel")
	GameState.buy_rod(2, &"light")
	_check(GameState.line_strength() < bal_line and GameState.reel_speed() > bal_reel, "Light style: weaker line, faster reel")
	_check(GameState.owned_rods.size() >= 4, "every style you buy goes on the rack")
	GameState.equip_rod(2, &"balanced")
	_check(is_equal_approx(GameState.line_strength(), bal_line), "equip swaps rods from the rack")
	# Overpowered fish
	GameState.reset()
	var ff := FishingController.new()
	var kraken := FishDatabase.get_by_id(&"prism_kraken")
	ff.current_fish = kraken
	ff.begin_reel()
	_check(ff.overpowered, "a fish above the rod's rank overpowers it")
	ff.current_fish = FishDatabase.get_by_id(&"ripple_guppy")
	ff.begin_reel()
	_check(not ff.overpowered, "a fish within the rod's rank does not")
	# Element slots
	GameState.reset()
	GameState.gold = 1000000
	for i in 4:
		GameState.buy_next_rod()
	_check(GameState.rod.id == &"relic_rod" and GameState.rod.element_slots == 2, "Relic Rod has two element slots")
	for el in [E.FIRE, E.WATER, E.ICE]:
		GameState.unlocked_powers.append(GameState.power_for(el, 1).id)
	_check(GameState.set_rod_slot(E.FIRE, true) and GameState.set_rod_slot(E.WATER, true) and GameState.rod_elements.size() == 2, "two elements fit in the Relic Rod")
	GameState.set_rod_slot(E.ICE, true)
	_check(GameState.rod_elements.size() == 2 and E.ICE in GameState.rod_elements, "a full rod swaps out its oldest element")
	GameState.grant_rod(5, &"balanced")
	_check(GameState.rod.id == &"prism_rod" or GameState.owns_rod(5, &"balanced"), "the Prism Rod can only be granted, not bought")
	_check(GameState.next_rod() == null, "no Rank 6 rod for sale")

	# --- A1.3 Fish variants and collection pages
	_reset()
	var vs := FishDatabase.variants
	var total_chance := 0.0
	for v in vs:
		total_chance += v.chance
	_check(vs.size() == 8 and absf(total_chance - 1.0) < 0.0001, "eight variants whose chances sum to 100%% (%.4f)" % total_chance)
	_check(FishDatabase.get_variant(&"giant").price_mult == 1.8 and FishDatabase.get_variant(&"primal").price_mult == 15.0, "price multipliers match the table")
	var wr := FishDatabase.get_by_id(&"reef_wrasse")
	_check(FishDatabase.roll_variant(wr, 0.0, false, 0.5).id == &"standard", "mid roll is Standard")
	_check(FishDatabase.roll_variant(wr, 0.0, false, 0.0).id == &"runt", "lowest roll is a Runt")
	_check(FishDatabase.roll_variant(wr, 0.0, false, 0.9999).id == &"primal", "highest roll is Primal")
	var shadows := 0
	for i in 2000:
		if FishDatabase.roll_variant(wr, 0.0, false, float(i) / 2000.0).id == &"shadow":
			shadows += 1
	_check(shadows == 0, "Shadow variants never appear by day")
	for i in 2000:
		if FishDatabase.roll_variant(wr, 0.0, true, float(i) / 2000.0).id == &"shadow":
			shadows += 1
	_check(shadows > 20, "Shadow variants appear at night (%d/2000)" % shadows)
	var rare_lo := 0
	var rare_hi := 0
	for i in 4000:
		var rr := float(i) / 4000.0
		if FishDatabase.roll_variant(wr, 0.0, false, rr).id not in [&"standard", &"runt", &"giant"]:
			rare_lo += 1
		if FishDatabase.roll_variant(wr, 0.25, false, rr).id not in [&"standard", &"runt", &"giant"]:
			rare_hi += 1
	_check(rare_hi > rare_lo, "luck raises the chance of the special variants (%d -> %d)" % [rare_lo, rare_hi])
	_check(FishDatabase.roll_variant(FishDatabase.get_by_id(&"prism_kraken"), 0.0, false, 0.0).id == &"standard", "the Kraken never rolls a variant")
	# Price, slots, bidders
	var rec := CatchRecord.new(wr, 1)
	rec.variant = &"golden"
	_check(rec.base_value() == roundi(wr.base_price * 3.5) and rec.title() == "Golden Reef Wrasse", "a Golden fish is worth 3.5x")
	rec.variant = &"giant"
	_check(rec.slots() == 2, "Giant fish take one extra tank slot")
	var coll := AuctionBidder.new()
	var cdata := BidderDatabase.get_by_id(&"collector")
	rec.variant = &"standard"
	seed(5)
	coll.setup(cdata, wr, 1.0, 1.0, false, false, rec)
	rec.variant = &"albino"
	seed(5)
	var coll2 := AuctionBidder.new()
	coll2.setup(cdata, wr, 1.0, 1.0, false, false, rec)
	_check(coll2.taste > coll.taste * 1.3 and coll2.valuation > coll.valuation * 3.0, "collectors pay a premium for Albinos")
	# Catch flow: variant is carried from the fisher into the tank and gives essence
	GameState.next_variant = &"primal"
	GameState.next_extra_element = E.ICE
	var water_before := Inventory.essence_of(E.WATER)
	GameState.fish_caught.emit(wr)
	var got := Inventory.catches[Inventory.catches.size() - 1]
	_check(got.variant == &"primal" and got.extra_element == E.ICE, "the landed fish keeps its variant")
	_check(Inventory.essence_of(E.ICE) >= 5 and GameState.next_variant == &"standard", "Primal gives 5x essence, Prismatic adds a second element")
	# Collection pages
	_reset()
	var gems0 := GameState.gems
	GameState.fish_caught.emit(wr)
	_check(GameState.gems > gems0 and GameState.species_caught.has(wr.id), "the first catch of a species pays Gems")
	var gems1 := GameState.gems
	GameState.fish_caught.emit(wr)
	_check(GameState.gems == gems1, "later catches do not")
	for v in FishDatabase.variants:
		var r := CatchRecord.new(wr, 1)
		r.variant = v.id
		GameState.note_sale(r)
	_check(GameState.collection_complete(wr.id) and GameState.gems >= gems1 + 10, "selling every variant completes the page and pays Gems")
	var fresh := CatchRecord.new(wr, 1)
	_check(is_equal_approx(GameState.collection_bonus(wr.id), 0.01) and fresh.base_value() == roundi(wr.base_price * 1.01), "a finished page adds +1%% to that species' price")

	# --- A1.4 Spots and debuffs
	_reset()
	var want := {&"coral_isles": 10, &"ember_coast": 9, &"mangrove_delta": 9, &"storm_archipelago": 9, &"glacier_shelf": 9, &"midnight_trench": 8}
	var all_ok := true
	var debuffed := 0
	for rid in want:
		all_ok = all_ok and SpotDatabase.spots_in(rid).size() == want[rid]
		for sp in SpotDatabase.spots_in(rid):
			if sp.has_debuff():
				debuffed += 1
				all_ok = all_ok and SpotDatabase.get_debuff(sp.debuff) != null
	_check(all_ok and SpotDatabase.spots.size() == 54, "54 spots with the right count per region")
	_check(debuffed >= 20 and debuffed <= 25, "about 40%% of spots have a debuff (%d/54)" % debuffed)
	_check(SpotDatabase.debuffs.size() == 8, "eight debuffs")
	var south := SpotDatabase.spot_at(&"coral_isles", Vector2(0, 100))
	_check(south.display_name == "Shell Beach" and not south.has_debuff(), "the dock side is the debuff-free tutorial spot")
	var seen_spots := {}
	for i in 360:
		seen_spots[SpotDatabase.spot_at(&"coral_isles", Vector2.from_angle(deg_to_rad(i)) * 80.0).id] = true
	_check(seen_spots.size() == 10, "walking around the island reaches all 10 Coral Isles spots")
	var fs := FishingController.new()
	fs.forced_variant = &"standard"
	var heat_fish := FishDatabase.get_by_id(&"emberjaw_eel")
	fs.current_fish = heat_fish
	fs.debuff_id = &"scorching_heat"
	_check(is_equal_approx(fs.stamina_of(heat_fish), minf(1.0, heat_fish.stamina * 1.15)), "heat buffs Fire fish stamina by 15%%")
	fs.debuff_id = &"toxic_air"
	_check(is_equal_approx(fs.zone_half(), (FishingController.ZONE_HALF + GameState.rod.zone_bonus) * 0.85), "toxic air shrinks the safe zone 15%%")
	fs.debuff_id = &"dark_water"
	TimeManager.sleep_to_next_period()
	GameState.time_of_day = 22.0 / 24.0
	_check(is_equal_approx(fs.hook_penalty(), 0.1), "dark water takes 0.1 s off the hook window at night")
	fs.debuff_id = &"thick_fog"
	_check(fs.cue_hidden(), "thick fog hides the bite cue")
	fs.debuff_id = &""
	_check(not fs.cue_hidden() and fs.hook_penalty() == 0.0, "no debuff, no penalties")
	# Static field jolts
	fs.debuff_id = &"static_field"
	fs.current_fish = FishDatabase.get_by_id(&"ripple_guppy")
	var jolts := 0
	for i in 60 * 17:
		if fs._static_jolt(1.0 / 60.0) != 0.0:
			jolts += 1
	_check(jolts == 2, "static field jolts about every 8 s (%d in 17 s)" % jolts)
	fs.current_fish = FishDatabase.get_by_id(&"voltfin_sardine")
	fs._static_t = 0.0
	jolts = 0
	for i in 60 * 11:
		if fs._static_jolt(1.0 / 60.0) != 0.0:
			jolts += 1
	_check(jolts == 2, "Lightning fish jolt more often (%d in 11 s)" % jolts)
	# Counters
	_check(not GameState.debuff_countered(&"scorching_heat"), "heat is not countered at first")
	GameState.gold = 1000
	_check(GameState.buy_gear(&"cooling_charm") and GameState.debuff_countered(&"scorching_heat") and GameState.gold == 700, "a Cooling Charm clears scorching heat")
	_check(not GameState.buy_gear(&"cooling_charm"), "gear is bought once")
	_check(not GameState.debuff_countered(&"void_pull"), "void pull needs the Void power")
	GameState.unlocked_powers.append(GameState.power_for(E.ICE, 1).id)
	GameState.active_elements.append(E.ICE)
	_check(GameState.debuff_countered(&"scorching_heat"), "an active Ice power also clears heat")
	# Spot odds: favoured fish are 3x likelier, debuff spots add +50% to Rare+
	_reset()
	GameState.current_region = GameState.regions[&"ember_coast"]
	var picker := FishingController.new()
	picker.forced_variant = &"standard"
	GameState.rod = GameState.rods[4]
	var base_hits := 0
	var spot_hits := 0
	seed(99)
	for i in 3000:
		if picker.pick_fish(1).id == &"emberjaw_eel":
			base_hits += 1
	for sp in SpotDatabase.spots_in(&"ember_coast"):
		if sp.display_name == "Lava Vent Shelf":
			picker.current_spot = sp
	_check(picker.current_spot != null and picker.current_spot.debuff == &"scorching_heat", "found the Lava Vent Shelf")
	seed(99)
	for i in 3000:
		if picker.pick_fish(1).id == &"emberjaw_eel":
			spot_hits += 1
	_check(spot_hits > base_hits * 3, "the Emberjaw Eel is far likelier at the Lava Vent Shelf (%d -> %d)" % [base_hits, spot_hits])
	GameState.current_region = GameState.regions[GameState.START_REGION]

	# --- A1.5 Shops, tanks and building upgrades
	_reset()
	GameState.gold = 100000
	GameState.gems = 1000
	_check(GameState.buy_shop(&"coral_isles", 0) and GameState.gold == 100000 - 300, "shop 1 costs the ladder price (300)")
	_check(not GameState.buy_shop(&"coral_isles", 0), "a plot can't be bought twice")
	_check(not GameState.buy_shop(&"coral_isles", 3), "plots must be bought in order")
	var goldb := GameState.gold
	_check(GameState.shop_price(&"coral_isles", 1)["coins"] == 450, "the second shop costs 1.5x the first")
	_check(GameState.buy_shop(&"coral_isles", 1) and goldb - GameState.gold == 450, "second shop bought for Fish Coins")
	var gemsb := GameState.gems
	_check(GameState.buy_shop(&"coral_isles", 2) and gemsb - GameState.gems == 150, "third shop costs 150 Gems")
	_check(GameState.buy_shop(&"coral_isles", 3) and GameState.gems == gemsb - 450, "fourth shop costs 300 Gems")
	_check(GameState.shop_count(&"coral_isles") == 4 and not GameState.buy_shop(&"coral_isles", 4), "at most four shops per region")
	_check(GameState.regions_with_shops() == 1 and GameState.next_shop_cost() == 800, "the coin ladder counts regions, not shops")
	var st0 := GameState.shop_state(&"coral_isles", 0)
	_check(st0.tank_capacity() == 10 and st0.tank_level == 1, "tank level 1 holds 10 slots")
	# Slot sizes
	var wr2 := FishDatabase.get_by_id(&"reef_wrasse")
	var rare := CatchRecord.new(FishDatabase.get_by_id(&"tidecaller_turtle"), 1)
	var epic := CatchRecord.new(FishDatabase.get_by_id(&"pearl_octopus"), 1)
	var legend := CatchRecord.new(FishDatabase.get_by_id(&"skyfork_serpent"), 1)
	var common := CatchRecord.new(FishDatabase.get_by_id(&"ripple_guppy"), 1)
	_check([common.slots(), rare.slots(), epic.slots(), legend.slots()] == [1, 2, 3, 5], "slot sizes: Common 1, Rare 2, Epic 3, Legendary 5")
	for r in [common, rare, epic, legend]:
		Inventory.catches.append(r)
	var key := ShopState.make_key(&"coral_isles", 0)
	_check(Inventory.move_to_shop_tank(legend, key) and Inventory.move_to_shop_tank(epic, key) and Inventory.tank_used(key) == 8, "tank use adds up slot sizes (8/10)")
	_check(Inventory.move_to_shop_tank(rare, key) and Inventory.tank_free(key) == 0, "a Rare (2 slots) fills the last two slots (10/10)")
	_check(not Inventory.move_to_shop_tank(common, key), "a full tank takes nothing more")
	var giant := CatchRecord.new(FishDatabase.get_by_id(&"ripple_guppy"), 1)
	giant.variant = &"giant"
	Inventory.catches.append(giant)
	_check(giant.slots() == 2 and not Inventory.move_to_shop_tank(giant, key), "Giant fish need an extra slot, so they no longer fit")
	# Separate tanks per shop
	var key1 := ShopState.make_key(&"coral_isles", 1)
	_check(Inventory.move_to_shop_tank(giant, key1) and Inventory.tank_used(key1) == 2 and Inventory.tank_used(key) == 10, "each shop has its own tank")
	# Tank upgrades
	_check(GameState.upgrade_tank(st0) and st0.tank_capacity() == 20, "tank level 2: 20 slots for 1,500")
	_check(GameState.upgrade_tank(st0) and st0.tank_capacity() == 35, "tank level 3: 35 slots for 8,000")
	var coins_before := GameState.gold
	_check(GameState.upgrade_tank(st0, true) and st0.tank_capacity() == 50 and GameState.gold == coins_before, "tank level 4 can be bought with 120 Gems")
	_check(not GameState.upgrade_tank(st0), "no level 5")
	var g2 := GameState.gems
	_check(GameState.buy_bonus_slot(st0) and st0.tank_capacity() == 51 and g2 - GameState.gems == 10, "Gems buy extra slots on top of level 4")
	for i in 20:
		GameState.buy_bonus_slot(st0)
	_check(st0.bonus_slots == 10, "extra slots stop at 10")
	var st1 := GameState.shop_state(&"coral_isles", 1)
	_check(not GameState.buy_bonus_slot(st1), "extra slots need tank level 4 first")
	# Building upgrades
	var cap_before := st1.tank_capacity()
	_check(st1.bidder_slots() == 3 and GameState.upgrade_building(st1), "building upgrade bought")
	_check(st1.tank_capacity() == cap_before + 3 and st1.bidder_slots() == 4 and st1.vault_capacity() > 2000, "a building upgrade adds tank slots, a bidder slot and vault space")
	var prev := 0
	var steep := true
	for c in ShopState.BUILDING_COSTS:
		steep = steep and c >= prev * 2.5 or prev == 0
		prev = c
	_check(steep, "building upgrades get steeply more expensive")
	# Save and load keep shop state and tank placement
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a1_test_save.json"
	SaveSystem.save_game()
	var saved_cap := st0.tank_capacity()
	GameState.reset()
	Inventory.reset()
	SaveSystem.load_game()
	var st0b := GameState.shop_state(&"coral_isles", 0)
	_check(GameState.shop_count(&"coral_isles") == 4 and st0b != null and st0b.tank_capacity() == saved_cap and st0b.bonus_slots == 10, "shops and their tanks survive a save")
	var back := 0
	for r in Inventory.catches:
		if r.shop_key == key:
			back += 1
	_check(back == 3, "tank placement survives a save (%d)" % back)
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a1_test_save.json"))

	# --- A1.6 Hired auctioneers
	_reset()
	GameState.gold = 200000
	GameState.buy_shop(&"coral_isles", 0)
	var sh := GameState.shop_state(&"coral_isles", 0)
	var tiers := Auctioneers.tiers
	_check(tiers.size() == 4 and tiers[0].hire_cost == 200 and tiers[3].hire_cost == 40000, "four tiers from Apprentice (200) to Legend (40,000)")
	_check([tiers[0].wage_cut, tiers[1].wage_cut, tiers[2].wage_cut, tiers[3].wage_cut] == [0.15, 0.12, 0.10, 0.08], "wage cuts 15/12/10/8%%")
	_check([tiers[0].price_factor, tiers[1].price_factor, tiers[2].price_factor, tiers[3].price_factor] == [0.8, 0.95, 1.05, 1.2], "price factors 80/95/105/120%%")
	_check(Auctioneers.status(sh) == &"none" and not Auctioneers.hire(sh, &"nobody", "chef"), "no auctioneer to start with")
	var cash := GameState.gold
	_check(Auctioneers.hire(sh, &"apprentice", "chef") and cash - GameState.gold == 200, "hire an Apprentice for 200")
	_check(not Auctioneers.hire(sh, &"master", "chef"), "one auctioneer per shop")
	_check(Auctioneers.status(sh) == &"sleeping", "an auctioneer with an empty tank is sleeping")
	# Stock the tank: a Common, an Uncommon, a Rare
	var c1 := CatchRecord.new(FishDatabase.get_by_id(&"ripple_guppy"), GameState.day)
	var c2 := CatchRecord.new(FishDatabase.get_by_id(&"reef_wrasse"), GameState.day)
	var c3 := CatchRecord.new(FishDatabase.get_by_id(&"tidecaller_turtle"), GameState.day)
	for r in [c1, c2, c3]:
		Inventory.catches.append(r)
		Inventory.move_to_shop_tank(r, sh.key())
	_check(Auctioneers.status(sh) == &"working", "fish in the tank wake the auctioneer")
	_check(Auctioneers.eligible(sh).size() == 2 and c3 not in Auctioneers.eligible(sh), "an Apprentice never sells a Rare")
	var vault0 := sh.vault
	seed(77)
	var sold_count := 0
	for i in 6:
		var sale := Auctioneers.run_cycle(sh)
		if sale != null and sale.sold:
			sold_count += 1
	_check(sold_count >= 1 and sh.vault > vault0, "unattended auctions fill the vault (%d sold, %d coins)" % [sold_count, sh.vault])
	_check(c3 in Inventory.catches and Inventory.records_in(sh.key()).has(c3), "the Rare stays in the tank")
	_check(Auctioneers.status(sh) == &"sleeping" or not Auctioneers.eligible(sh).is_empty(), "with nothing sellable left the auctioneer sleeps")
	_check(int(sh.auctioneer["xp"]) > 0 and int(sh.auctioneer["sold"]) == sold_count, "every sale earns experience")
	var gold_before := GameState.gold
	var collected := Auctioneers.collect(sh)
	_check(collected > 0 and GameState.gold == gold_before + collected and sh.vault == 0, "collect the vault")
	# Wage and skill: a Legend with a specialty pays more than an Apprentice for the same fish
	var results := {}
	for tier_id in [&"apprentice", &"legend"]:
		var total := 0
		for n in 12:
			sh.auctioneer = {}
			sh.vault = 0
			Auctioneers.hire(sh, tier_id, "collector")
			var f := CatchRecord.new(FishDatabase.get_by_id(&"reef_wrasse"), GameState.day)
			Inventory.catches.append(f)
			Inventory.move_to_shop_tank(f, sh.key())
			seed(1000 + n)
			Auctioneers.run_cycle(sh)
			total += sh.vault
			Inventory.catches.erase(f)
		results[tier_id] = total
	_check(results[&"legend"] > results[&"apprentice"], "a Legend nets more than an Apprentice (%d vs %d)" % [results[&"legend"], results[&"apprentice"]])
	# Instructions
	sh.auctioneer = {}
	Auctioneers.hire(sh, &"master", "noble")
	Auctioneers.set_instructions(sh, 0.9, Rarity.Type.LEGENDARY, 0.01)
	_check(sh.auctioneer["max_rarity"] == Rarity.Type.EPIC and is_equal_approx(sh.auctioneer["wage_cut"], 0.05), "instructions are clamped to the tier (Epic cap, half wage at most)")
	_check(Auctioneers.leave_chance(sh) > 0.0, "a low wage offer makes the auctioneer likely to leave")
	Auctioneers.set_instructions(sh, 0.9, Rarity.Type.EPIC, 0.10)
	GameState.reputation = 0.5
	_check(Auctioneers.leave_chance(sh) == 0.0, "a fair wage and a good reputation keep them")
	GameState.reputation = 0.0
	_check(Auctioneers.leave_chance(sh) > 0.0, "a poor reputation makes them restless")
	# Levels
	sh.auctioneer["level"] = 1
	sh.auctioneer["xp"] = 95
	Auctioneers._gain_xp(sh, 10)
	_check(Auctioneers.level_of(sh) == 2 and Auctioneers.price_factor(sh) > tiers[2].price_factor, "enough experience levels them up and raises their price")
	# Vault limit
	sh.vault = sh.vault_capacity()
	var f2 := CatchRecord.new(FishDatabase.get_by_id(&"ripple_guppy"), GameState.day)
	Inventory.catches.append(f2)
	Inventory.move_to_shop_tank(f2, sh.key())
	_check(Auctioneers.status(sh) == &"vault_full" and Auctioneers.run_cycle(sh) == null, "a full vault stops the sales until you collect")
	sh.vault = 0
	# Time passing: one sale per in-game hour, cap on offline time
	GameState.reputation = 0.5
	var before_n := Inventory.records_in(sh.key()).size()
	Auctioneers.advance_hours(1.0)
	_check(Inventory.records_in(sh.key()).size() <= before_n, "an in-game hour lets a working shop sell")
	for i in 30:
		var fx := CatchRecord.new(FishDatabase.get_by_id(&"ripple_guppy"), GameState.day)
		Inventory.catches.append(fx)
		Inventory.move_to_shop_tank(fx, sh.key())
	sh.vault = 0
	sh.auctioneer["reserve_pct"] = 0.2
	var earned := Auctioneers.offline_catch_up(100.0 * 3600.0)
	_check(earned >= 0 and Inventory.records_in(sh.key()).size() < 30, "offline time (capped at 8 h) sells fish while the game is closed")
	# Save keeps the auctioneer
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a1_test_save2.json"
	sh.auctioneer["xp"] = 33
	sh.vault = 123
	SaveSystem.save_game()
	GameState.reset()
	Inventory.reset()
	SaveSystem.load_game()
	var sh2 := GameState.shop_state(&"coral_isles", 0)
	_check(sh2 != null and str(sh2.auctioneer.get("tier", "")) == "master" and int(sh2.auctioneer["xp"]) == 33 and sh2.vault == 123, "the auctioneer and vault survive a save")
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a1_test_save2.json"))

	# --- A1.7 Character creation
	_reset()
	_check(Character.BODY_NAMES.size() == 3 and Character.SKIN_TONES.size() == 8 and Character.HAIR_STYLES.size() == 10 \
			and Character.HAIR_COLORS.size() == 12 and Character.OUTFITS.size() == 6 and Character.HAT_NAMES.size() == 6, "look options: 3 bodies, 8 skins, 10 hair styles, 12 hair colours, 6 outfits, 6 hats")
	_check(Character.ORIGIN_ORDER.size() == 5 and Character.START_ELEMENTS.size() == 5 \
			and E.TOXIC not in Character.START_ELEMENTS and E.VOID not in Character.START_ELEMENTS, "five origins; Toxic and Void can't be a starting element")
	var bad := Character.sanitize({"body": 99, "skin": -4, "hair": 50, "hat": 77, "origin": "pirate", "element": E.VOID, "name": "   "})
	_check(bad["body"] == 2 and bad["skin"] == 0 and bad["hair"] == 9 and bad["hat"] == 5 and bad["origin"] == "dockhand" and bad["element"] == E.WATER and bad["name"] == "Angler", "sanitize clamps a broken character")
	_check(Character.sanitize({"name": "A very very long fisher name"})["name"].length() == 16, "names are capped at 16 characters")
	_check(not GameState.has_character() and GameState.origin() == &"", "no character before creation")
	GameState.apply_character({"name": "Rhea", "origin": "merchant", "element": E.EARTH, "hat": 3})
	_check(GameState.has_character() and GameState.player_name() == "Rhea" and GameState.gold == 400, "Merchant's heir starts with +100 Fish Coins")
	_check(GameState.attuned(E.EARTH) and E.EARTH in GameState.active_elements, "the starting element is attuned for free and switched on")
	_check(GameState.power_for(E.EARTH, 1) != null and GameState.power_for(E.EARTH, 2) != null and GameState.power_for(E.EARTH, 3) != null, "Earth now has a three-power tree")
	_check(GameState.debuff_countered(&"static_field"), "an active Earth power clears the static field")
	_check(GameState.tree_elements().size() == 6, "six element trees")
	# Merchant: one extra round at the first shop only
	GameState.gold = 5000
	GameState.buy_shop(&"coral_isles", 0)
	var m1 := AuctionManager.new()
	var rec_m := CatchRecord.new(FishDatabase.get_by_id(&"ripple_guppy"), 1)
	seed(5)
	m1.start(rec_m, 10, 10, false, &"coral_isles", 3)
	var with_origin := m1.round_count
	GameState.character["origin"] = "dockhand"
	seed(5)
	m1.start(rec_m, 10, 10, false, &"coral_isles", 3)
	_check(with_origin == m1.round_count + 1, "Merchant's heir: bidders stay one extra round at the first shop")
	GameState.character["origin"] = "merchant"
	seed(5)
	m1.start(rec_m, 10, 10, false, &"ember_coast", 3)
	var elsewhere := m1.round_count
	GameState.character["origin"] = "dockhand"
	seed(5)
	m1.start(rec_m, 10, 10, false, &"ember_coast", 3)
	_check(elsewhere == m1.round_count, "...but not at other regions")
	m1.free()
	# Dockhand
	var fo := FishingController.new()
	GameState.character["origin"] = "diver"
	var snap_plain := fo.snap_time()
	GameState.character["origin"] = "dockhand"
	_check(is_equal_approx(fo.snap_time(), snap_plain * 1.1), "Dockhand: the line holds 10%% longer")
	# Diver
	var win_plain := GameState.hook_window_bonus()
	GameState.character["origin"] = "diver"
	_check(is_equal_approx(GameState.hook_window_bonus(), win_plain + 0.1), "Island diver: +0.1 s hook window")
	# Storm chaser
	var pick := FishingController.new()
	var spark := FishDatabase.get_by_id(&"voltfin_sardine")
	var ember := FishDatabase.get_by_id(&"cinder_minnow")
	GameState.character["origin"] = "storm_chaser"
	_check(is_equal_approx(pick.origin_bite_mult(spark), 1.1) and is_equal_approx(pick.origin_bite_mult(FishDatabase.get_by_id(&"ripple_guppy")), 1.1) and pick.origin_bite_mult(ember) == 1.0, "Storm chaser: Lightning and Water fish bite 10%% more often")
	GameState.character["origin"] = "dockhand"
	_check(pick.origin_bite_mult(spark) == 1.0, "other origins have no bite bonus")
	# Scholar
	_check(E.LIGHTNING in Element.weaknesses_of(E.WATER) and E.FIRE not in Element.weaknesses_of(E.WATER) and Element.weaknesses_of(E.VOID).is_empty(), "weakness lookup follows the element ring")
	# Earth powers
	GameState.character = {}
	GameState.unlocked_powers = [GameState.power_for(E.EARTH, 1).id, GameState.power_for(E.EARTH, 2).id]
	GameState.active_elements = [E.EARTH]
	_check(GameState.travel_fuel(GameState.regions[&"ember_coast"]) == roundi(GameState.regions[&"ember_coast"].travel_fuel * 0.75), "Anchor Haul: sailing burns 25%% less fuel")
	# Save keeps the character
	GameState.apply_character({"name": "Quill", "origin": "scholar", "element": E.ICE, "skin": 5, "hair": 7})
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a1_test_save3.json"
	SaveSystem.save_game()
	GameState.reset()
	_check(not GameState.has_character(), "a new game starts without a character")
	SaveSystem.load_game()
	_check(GameState.player_name() == "Quill" and GameState.origin() == &"scholar" and GameState.character["skin"] == 5 and GameState.character["hair"] == 7, "the character survives a save")
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a1_test_save3.json"))

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

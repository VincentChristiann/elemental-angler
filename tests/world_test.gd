extends Node
## Milestone 5: six regions, fog of war, weather, events, new bidders and powers.
##   godot --headless res://tests/world_test.tscn

var _fails := 0
var _fisher: FishingController


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _reset() -> void:
	GameState.reset()
	Inventory.reset()
	WorldState.reset()
	WorldState.discovery_enabled = false


func _gear(rod_tier: int, boat_tier: int) -> void:
	for r in GameState.rods:
		if r.tier == rod_tier:
			GameState.rod = r
	for b in GameState.boats:
		if b.tier == boat_tier:
			GameState.boat = b


func _ready() -> void:
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	SaveSystem.save_path = "user://test_save.json"
	seed(55)
	_fisher = FishingController.new()
	_fisher.forced_variant = &"standard"
	var E := Element.Type

	# --- Content: six regions, 16 roster fish
	_reset()
	_check(GameState.regions.size() == 6, "six regions load (%d)" % GameState.regions.size())
	for id in [&"coral_isles", &"ember_coast", &"mangrove_delta", &"storm_archipelago", &"glacier_shelf", &"midnight_trench"]:
		var r: RegionData = GameState.regions[id]
		var fish_here := FishDatabase.for_region(id, 5)
		_check(fish_here.size() >= 2, "%s has fish (%d)" % [id, fish_here.size()])
		_check(not r.weather.is_empty(), "%s has a weather table" % id)
		for w in r.weather:
			_check(WorldState.WEATHER.has(w), "%s weather '%s' is defined" % [id, w])
		var evs := WorldState.defs_for(id)
		_check(evs.size() >= 2 and evs.size() <= 3, "%s has 2-3 events (%d)" % [id, evs.size()])
	var total := 0
	for id in GameState.regions:
		total += FishDatabase.for_region(id, 5).size()
	_check(total >= 19, "fish roster covers the GDD list (%d)" % total)
	for fid in [&"frostfin_cod", &"rime_ray", &"glass_narwhal", &"voltfin_sardine", &"stormray", &"skyfork_serpent",
			&"clay_mudskipper", &"geode_crab", &"gloomscale_lionfish", &"rift_jelly", &"abyssal_anglerwitch"]:
		_check(FishDatabase.get_by_id(fid) != null, "fish %s exists" % fid)
	_check(FishDatabase.get_by_id(&"skyfork_serpent").base_price == 4500 and FishDatabase.get_by_id(&"abyssal_anglerwitch").rarity == Rarity.Type.LEGENDARY, "roster prices and rarities match the GDD")

	# --- Fog of war and unlock requirements
	_reset()
	_check(GameState.discovered_regions == [&"coral_isles"], "only the start region is discovered")
	_check(GameState.undiscovered_regions().size() == 5, "five regions start in the fog")
	var R := GameState.regions
	_check(GameState.region_lock_reason(R[&"ember_coast"]).contains("Skiff"), "Ember Coast needs the Skiff")
	_check(GameState.region_lock_reason(R[&"storm_archipelago"]).contains("Sloop"), "Storm Archipelago needs the Sloop")
	GameState.gold = 10000
	GameState.boat = GameState.boats[0]
	GameState.buy_next_boat()
	_check(&"ember_coast" in GameState.discovered_regions, "buying the Skiff charts Ember Coast")
	_check(GameState.destinations().size() == 1 and GameState.destinations()[0].id == &"ember_coast", "boat menu lists only discovered regions")
	_check(not GameState.travel_to(&"mangrove_delta"), "cannot sail to an undiscovered region")
	_check(GameState.discover_region(&"mangrove_delta") and not GameState.discover_region(&"mangrove_delta"), "discover_region works once")
	_check(GameState.region_lock_reason(R[&"mangrove_delta"]) == "", "Skiff reaches Mangrove Delta")
	_check(GameState.travel_to(&"mangrove_delta") and GameState.current_region.id == &"mangrove_delta", "sailed to Mangrove Delta")
	GameState.discover_region(&"glacier_shelf")
	GameState.discover_region(&"storm_archipelago")
	GameState.buy_next_boat()
	_check(GameState.boat.tier == 2, "bought the Sloop")
	_check(GameState.region_lock_reason(R[&"glacier_shelf"]).contains("Frost Line"), "Glacier Shelf needs Frost Line")
	_check(not GameState.travel_to(&"glacier_shelf"), "locked Glacier refuses the trip")
	_check(GameState.travel_to(&"storm_archipelago"), "Sloop reaches Storm Archipelago")
	GameState.discover_region(&"midnight_trench")
	_check(GameState.region_lock_reason(R[&"midnight_trench"]).contains("Galleon"), "Midnight Trench needs the Galleon")
	GameState.boat = GameState.boats[3]
	_check(GameState.region_lock_reason(R[&"midnight_trench"]).contains("Relic"), "Midnight Trench needs the Relic Rod")
	_gear(4, 3)
	GameState.discovered_regions = [&"coral_isles", &"midnight_trench"]
	_check(GameState.region_lock_reason(R[&"midnight_trench"]).contains("Discover 3"), "Midnight Trench needs 3 regions found")
	GameState.discover_region(&"ember_coast")
	GameState.discover_region(&"mangrove_delta")
	_check(GameState.region_lock_reason(R[&"midnight_trench"]) == "", "Trench opens with Relic Rod + 3 regions")

	# --- Bottles and rumors reveal regions
	_reset()
	WorldState.discovery_enabled = true
	var before := GameState.discovered_regions.size()
	for i in 200:
		GameState.fish_caught.emit(FishDatabase.get_by_id(&"ripple_guppy"))
	_check(GameState.discovered_regions.size() > before, "messages in bottles reveal regions (%d found)" % GameState.discovered_regions.size())
	_reset()
	WorldState.discovery_enabled = true
	var sale := AuctionSale.new()
	sale.sold = true
	for i in 100:
		GameState.auction_finished.emit(sale)
	_check(GameState.discovered_regions.size() > 1, "rumors from bidders reveal regions")
	WorldState.discovery_enabled = false

	# --- Frost Line / Rift Cast gateway costs
	_reset()
	var fl: PowerData = GameState.powers[&"frost_line"]
	Inventory.essence[E.ICE] = 100
	_check(not GameState.unlock_power(&"frost_line"), "Frost Line is not bought with Ice essence")
	Inventory.essence[E.WATER] = 15
	_check(GameState.unlock_power(&"frost_line") and Inventory.essence_of(E.WATER) == 0, "Frost Line costs 15 Water essence")
	_check(GameState.attuned(E.ICE) and E.ICE in GameState.active_elements, "Frost Line attunes Ice")
	_check(is_equal_approx(GameState.spike_mult(), 0.7), "Frost Line: tension spikes 30% weaker")
	_gear(0, 2)
	GameState.discover_region(&"glacier_shelf")
	_check(GameState.region_lock_reason(R[&"glacier_shelf"]) == "", "Frost Line + Sloop opens Glacier Shelf")
	Inventory.essence[E.TOXIC] = 15
	_check(GameState.unlock_power(&"rift_cast") and Inventory.essence_of(E.TOXIC) == 0, "Rift Cast costs 15 Toxic essence")

	# --- Weather
	_reset()
	WorldState.set_weather(&"storm")
	var thunder := FishDatabase.get_by_id(&"stormray")
	_check(is_equal_approx(WorldState.fish_odds_mult(thunder), 2.0), "storms double Lightning fish odds")
	WorldState.set_weather(&"clear")
	_check(is_equal_approx(WorldState.fish_odds_mult(thunder), 1.0), "clear weather changes nothing")
	WorldState.roll_weather()
	_check(WorldState.WEATHER.has(WorldState.weather), "rolled weather is valid (%s)" % WorldState.weather)
	GameState.current_region = R[&"storm_archipelago"]
	var counts := {}
	for i in 400:
		var w := Seasons.weather_at(&"storm_archipelago", i * 3)
		counts[w] = int(counts.get(w, 0)) + 1
	var top: StringName = &"clear"
	for w in counts:
		if int(counts[w]) > int(counts.get(top, 0)):
			top = w
	_check(top == &"storm" and int(counts[&"storm"]) > 120, "Storm Archipelago is mostly thunderstorms %s" % str(counts))

	# --- Events
	_reset()
	GameState.current_region = R[&"ember_coast"]
	GameState.discover_region(&"ember_coast")
	var base := GameState.demand_for(&"ember_coast")
	WorldState.start_event(&"ember_coast", &"magma_festival")
	_check(GameState.demand_for(&"ember_coast") > base * 1.2, "festival raises demand")
	WorldState.events.erase(&"ember_coast")
	WorldState.start_event(&"ember_coast", &"magma_rival")
	_check(GameState.demand_for(&"ember_coast") < base * 0.9, "rival auction lowers demand")
	WorldState.events.erase(&"ember_coast")
	WorldState.start_event(&"ember_coast", &"magma_run")
	WorldState.set_weather(&"clear")
	_check(is_equal_approx(WorldState.fish_odds_mult(FishDatabase.get_by_id(&"cinder_minnow")), 2.5), "fish run: Fire fish x2.5")
	_check(is_equal_approx(WorldState.fish_odds_mult(FishDatabase.get_by_id(&"reef_wrasse")), 1.0), "fish run leaves other fish alone")
	_check(WorldState.active_event(&"ember_coast") != null and WorldState.event_days_left(&"ember_coast") > 1.0, "event has days left")
	GameState.advance_days(2.0)
	WorldState._process(0.0)
	_check(WorldState.active_event(&"ember_coast") == null, "event expires")
	WorldState.events = {}
	for i in 40:
		GameState.advance_days(1.0)
		WorldState._process(0.0)
	_check(true, "40 days of midnight rolls run")
	var started_n: Array[int] = [0]
	var cb := func(_r: StringName, _e: EventData) -> void: started_n[0] += 1
	WorldState.event_started.connect(cb)
	WorldState.events = {}
	for i in 60:
		GameState.advance_days(1.0)
		WorldState._process(0.0)
	WorldState.event_started.disconnect(cb)
	var started: int = started_n[0]
	_check(started >= 3, "events start at midnight in discovered regions (%d in 60 days)" % started)

	# --- Void fish and Rift Cast
	_reset()
	GameState.current_region = R[&"midnight_trench"]
	_gear(4, 2)
	_check(_fisher.pick_fish(1) == null, "Trench is empty without a Void rod")
	GameState.rod_element = E.VOID
	GameState.unlocked_powers.append(&"rift_cast")
	GameState.active_elements = [E.VOID]
	var jellies := 0
	for i in 400:
		var f := _fisher.pick_fish(1)
		if f != null and f.id == &"rift_jelly":
			jellies += 1
	_check(jellies > 0, "a Void rod hooks Rift Jelly (%d/400)" % jellies)

	# --- Rift Step
	_reset()
	_gear(0, 2)
	GameState.gold = 1000
	GameState.discover_region(&"ember_coast")
	GameState.owned_shops = [&"coral_isles", &"ember_coast"]
	GameState.unlocked_powers.append(&"rift_step")
	GameState.active_elements = [E.VOID]
	_check(GameState.rift_step_ready(R[&"ember_coast"]), "Rift Step is ready")
	var g0 := GameState.gold
	_check(GameState.travel_to(&"ember_coast") and GameState.gold == g0, "Rift Step travel is free")
	_check(not GameState.rift_step_ready(R[&"coral_isles"]), "Rift Step is used up for today")
	GameState.advance_days(1.0)
	_check(GameState.rift_step_ready(R[&"coral_isles"]), "Rift Step recharges the next day")

	# --- Bidders: Alchemist, Noble, rarity gate
	var legend := FishDatabase.get_by_id(&"skyfork_serpent")
	var jelly := FishDatabase.get_by_id(&"rift_jelly")
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	_check(is_equal_approx(AuctionBidder.taste_for(BidderData.Kind.ALCHEMIST, jelly, [], false), 1.4), "Alchemist pays 1.4x for Void")
	_check(is_equal_approx(AuctionBidder.taste_for(BidderData.Kind.ALCHEMIST, guppy, [], false), 1.0), "Alchemist is neutral on Water")
	_check(is_equal_approx(AuctionBidder.taste_for(BidderData.Kind.NOBLE, legend, [], false), 2.0), "Noble pays 2x for Legendary")
	_check(is_equal_approx(AuctionBidder.taste_for(BidderData.Kind.NOBLE, guppy, [], false), 0.5), "Noble pays 0.5x otherwise")
	_reset()
	GameState.gold = 5000
	GameState.owned_shops = [&"mangrove_delta"]
	var mgr := AuctionManager.new()
	add_child(mgr)
	var alch_common := 0
	var alch_epic := 0
	for i in 40:
		GameState.fish_caught.emit(guppy)
		mgr.start(Inventory.catches[-1], 20, 20, false, &"mangrove_delta", 8)
		for b in mgr.bidders:
			if b.data.kind == BidderData.Kind.ALCHEMIST:
				alch_common += 1
		GameState.fish_caught.emit(jelly)
		mgr.start(Inventory.catches[-1], 20, 20, false, &"mangrove_delta", 8)
		for b in mgr.bidders:
			if b.data.kind == BidderData.Kind.ALCHEMIST:
				alch_epic += 1
	_check(alch_common == 0, "Alchemists skip Common fish (%d)" % alch_common)
	_check(alch_epic > 0, "Alchemists attend Epic fish (%d)" % alch_epic)

	# --- Phantom Bidder
	_reset()
	GameState.unlocked_powers.append(&"phantom_bidder")
	GameState.active_elements = [E.VOID]
	var done := false
	for s in 30:
		GameState.fish_caught.emit(jelly)
		seed(300 + s)
		mgr.start(Inventory.catches[-1], 100, 100, false, &"mangrove_delta", 5)
		var guard := 0
		while mgr.state != AuctionManager.State.DONE and guard < 3000:
			mgr.advance(0.25)
			guard += 1
			if mgr.phantom_available():
				var before_price := mgr.current_price
				_check(mgr.phantom_bid(), "phantom bid is placed")
				_check(mgr.current_price > before_price and mgr.current_price <= mgr.leader.max_bid, "phantom bid raises the price within the leader's means")
				_check(not mgr.phantom_available(), "only one phantom bid per auction")
				done = true
				break
		while mgr.state != AuctionManager.State.DONE:
			mgr.advance(0.5)
		if done:
			break
	_check(done, "Phantom Bidder was usable in a real auction")

	# --- Save / load keeps the world
	_reset()
	SaveSystem.delete_save()
	GameState.discover_region(&"mangrove_delta")
	GameState.rift_step_day = 3
	WorldState.set_weather(&"fog", 6.0)
	WorldState.start_event(&"coral_isles", &"tide_run")
	_check(SaveSystem.save_game(), "world saves")
	_reset()
	_check(SaveSystem.load_game(), "world loads")
	_check(&"mangrove_delta" in GameState.discovered_regions, "discoveries persist")
	_check(WorldState.weather == &"fog", "weather persists")
	_check(WorldState.active_event(&"coral_isles") != null and WorldState.active_event(&"coral_isles").id == &"tide_run", "running event persists")
	_check(GameState.rift_step_day == 3, "Rift Step day persists")
	SaveSystem.delete_save()

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

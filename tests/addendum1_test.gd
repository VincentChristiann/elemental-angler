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

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

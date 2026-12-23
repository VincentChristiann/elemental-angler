extends Node
## Economy report (not a pass/fail test): simulates a competent player fishing
## and auctioning in each region with each rod and prints gold per real hour.
##   godot --headless res://tests/balance_sim.tscn
## Assumptions: a catch cycle = cast + wait + reel (at 90% efficiency, 8% of
## fights lost) and one auction per fish (default opening 40%, reserve 50% of base).

const AUCTIONS_PER_FISH := 40


func _ready() -> void:
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	WorldState.discovery_enabled = false
	seed(77)
	var mgr := AuctionManager.new()
	add_child(mgr)
	print("rod tier / region : fish-cycle s, auction s, avg net per fish, gold per hour")
	for region_id in [&"coral_isles", &"ember_coast", &"mangrove_delta", &"storm_archipelago", &"glacier_shelf", &"midnight_trench"]:
		for rod_tier in [0, 1, 2, 3, 4]:
			_report(mgr, region_id, rod_tier)
	_report_side_income(mgr)
	print("RESULT: OK")
	get_tree().quit()


func _report(mgr: AuctionManager, region_id: StringName, rod_tier: int) -> void:
	GameState.reset()
	Inventory.reset()
	for r in GameState.rods:
		if r.tier == rod_tier:
			GameState.rod = r
	GameState.current_region = GameState.regions[region_id]
	GameState.owned_shops = [region_id]
	var pool := FishDatabase.for_region(region_id, GameState.rod.max_rarity)
	if pool.is_empty():
		return
	# Expected value per fish, weighting by the game's own drop weights (mid-depth).
	var per_rarity := {}
	for f in pool:
		per_rarity[f.rarity] = int(per_rarity.get(f.rarity, 0)) + 1
	var total_w := 0.0
	var exp_net := 0.0
	var exp_reel := 0.0
	var exp_essence := 0.0
	var sold_share := 0.0
	var exp_round := 0.0
	for f in pool:
		var w: float = Rarity.DROP_WEIGHTS[f.rarity] / float(per_rarity[f.rarity]) * Rarity.depth_weight(f.rarity, 1)
		var net := _avg_net(mgr, f, region_id)
		exp_net += w * net[0]
		sold_share += w * net[1]
		exp_reel += w * Rarity.REEL_TIME[f.rarity]
		exp_round += w * (AuctionManager.QUICK_ROUND_TIME if f.rarity <= Rarity.Type.UNCOMMON else AuctionManager.ROUND_TIME)
		total_w += w
	exp_net /= total_w
	exp_reel /= total_w
	sold_share /= total_w
	exp_round /= total_w
	var cycle := 3.5 + (WAIT() + 0.6) + exp_reel / 0.9 + 0.8
	cycle /= 0.92  # lost fights waste time
	var auction := 3.0 + 7.5 * exp_round + 4.0  # gather + avg 7.5 rounds + result screen
	var per_fish := cycle + auction
	var gph := exp_net * 0.92 * 3600.0 / per_fish
	print("%-18s rod %d : cycle %5.1fs, auction %4.1fs, net/fish %7.1f (sold %3.0f%%), ~%6.0f gold/hour" % [
		region_id, rod_tier, cycle, auction, exp_net, sold_share * 100.0, gph])


func WAIT() -> float:
	return (FishingController.WAIT_MIN + FishingController.WAIT_MAX) / 2.0


## Average net gold per fish over many auctions, and the share that sold.
func _avg_net(mgr: AuctionManager, f: FishData, region_id: StringName) -> Array:
	var total := 0.0
	var sold := 0
	var nets: Array[int] = [0]
	var cb := func(sale: AuctionSale) -> void: nets[0] = sale.net if sale.sold else 0
	mgr.auction_finished.connect(cb)
	for i in AUCTIONS_PER_FISH:
		GameState.fish_caught.emit(f)
		var rec: CatchRecord = Inventory.catches[-1]
		var opening := maxi(1, roundi(f.base_price * 0.4))
		var reserve := maxi(opening, roundi(f.base_price * 0.5))
		mgr.start(rec, opening, reserve, false, region_id, 3)
		var guard := 0
		while mgr.state != AuctionManager.State.DONE and guard < 4000:
			mgr.advance(0.5)
			guard += 1
		Inventory.catches.erase(rec)
		total += float(nets[0])
		if nets[0] > 0:
			sold += 1
	mgr.auction_finished.disconnect(cb)
	return [total / AUCTIONS_PER_FISH, float(sold) / AUCTIONS_PER_FISH]


## The other ways to earn: reselling island auction lots, and picking pockets.
func _report_side_income(mgr: AuctionManager) -> void:
	for region_id: StringName in [&"coral_isles", &"ember_coast", &"glacier_shelf"]:
		GameState.reset()
		Inventory.reset()
		for r in GameState.rods:
			if r.tier == 2:
				GameState.rod = r
		GameState.current_region = GameState.regions[region_id]
		GameState.owned_shops = [region_id]
		var cache := {}
		var profit := 0.0
		var bought := 0
		var days := 25
		for day in days:
			GameState.day = day + 1
			for rec in Town.lots(region_id):
				var limit := 0
				for r in Town.rivals(region_id, rec):
					limit = maxi(limit, int(r["limit"]))
				var price := NpcAuctionMenu.opening(rec)
				if limit >= price:
					price = limit + Town.step_for(limit)  # just past the keenest rival
				if not cache.has(rec.fish.id):
					cache[rec.fish.id] = _avg_net(mgr, rec.fish, region_id)[0]
				var gain: float = cache[rec.fish.id] - price
				if gain > 0.0:  # a player who only buys bargains, with perfect knowledge
					profit += gain
					bought += 1
		var steal := 0.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 400:
			var loot := Town.random_catch(region_id, rng, Rarity.Type.UNCOMMON)
			steal += 0.65 * loot.base_value() * 0.9 + 0.35 * 25.0
		steal /= 400.0
		var per_day := 7.0 * (0.85 * steal - 0.15 * Town.CAUGHT_FINE_MIN)
		print("side income %-14s island flips %5.0f/day (%.1f lots), theft at best %5.0f/day (a day is 24 real minutes)" % [
			region_id, profit / days, float(bought) / days, per_day])

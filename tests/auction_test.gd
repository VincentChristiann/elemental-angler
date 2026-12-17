extends Node
## Headless economy/auction test. Run:
##   godot --headless res://tests/auction_test.tscn

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _run_auction(mgr: AuctionManager, rec: CatchRecord, opening: int, reserve: int, live := false, hype := false) -> AuctionSale:
	var box: Array = []
	var cb := func(s: AuctionSale) -> void: box.append(s)
	mgr.auction_finished.connect(cb)
	mgr.start(rec, opening, reserve, live, &"coral_isles", 3)
	var t := 0.0
	var hyped := false
	while mgr.state != AuctionManager.State.DONE and t < 200.0:
		mgr.advance(0.1)
		t += 0.1
		if hype and not hyped and mgr.round_index == 2:
			for k in 3:
				mgr.use_hype(k)
			hyped = true
	mgr.auction_finished.disconnect(cb)
	_check(t <= 3.0 + 9 * 10.0 + 1.5, "auction finishes within 93s (%.1fs)" % t)
	return box[0] as AuctionSale if not box.is_empty() else null


func _ready() -> void:
	SaveSystem.enabled = false  # tests must never touch the player's save
	GameState.sea_events_enabled = false
	seed(4242)
	# --- Shop purchase
	_check(GameState.gold == 300, "start with 300 gold")
	_check(GameState.buy_shop(&"coral_isles"), "can buy Shop 1")
	_check(GameState.gold == 0, "Shop 1 costs 300")
	_check(not GameState.buy_shop(&"coral_isles"), "cannot buy the same shop twice")
	_check(GameState.next_shop_cost() == 800 , "next shop costs 800")

	# --- Tanks and freshness
	var octo := FishDatabase.get_by_id(&"pearl_octopus")
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	GameState.fish_caught.emit(octo)
	GameState.fish_caught.emit(guppy)
	var rec_o: CatchRecord = Inventory.catches[0]
	var rec_g: CatchRecord = Inventory.catches[1]
	GameState.day += 2
	_check(is_equal_approx(rec_o.freshness(), 0.9), "fish lose 5%% per day outside a good tank (%.2f)" % rec_o.freshness())
	_check(Inventory.move_to_shop_tank(rec_g), "move fish to shop tank")
	GameState.day += 1
	_check(is_equal_approx(rec_g.freshness(), 0.85), "a basic shop tank also loses 5%% a day (%.2f)" % rec_g.freshness())
	_check(is_equal_approx(rec_o.freshness(), 0.85), "carried fish keep decaying")
	_check(Inventory.carried_count() == 1 and Inventory.stored_count() == 1, "carried/stored counts")
	_check(Inventory.take_from_shop_tank(rec_g), "take fish back out")

	# --- Valuation formula V = P x F x T x D x M
	var b := AuctionBidder.new()
	b.setup(BidderDatabase.get_by_id(&"aquarium_owner"), octo, rec_o.freshness(), 1.2, false)
	var expect := 950.0 * 0.85 * 1.3 * 1.2 * b.mood
	_check(absf(b.valuation - expect) < 0.01, "valuation formula (%.1f vs %.1f)" % [b.valuation, expect])
	_check(b.max_bid <= b.budget, "bid never exceeds budget")
	_check(AuctionBidder.taste_for(BidderData.Kind.CHEF, octo, [], false) == 1.0, "chef likes Water fish")
	var toxic := FishData.new()
	toxic.element = Element.Type.TOXIC
	_check(AuctionBidder.taste_for(BidderData.Kind.CHEF, toxic, [], false) == 0.4, "chef dislikes Toxic")
	_check(AuctionBidder.taste_for(BidderData.Kind.COLLECTOR, octo, [Element.Type.WATER], false) == 1.6, "collector loves matching element")
	_check(AuctionBidder.taste_for(BidderData.Kind.COLLECTOR, octo, [Element.Type.FIRE], false) == 0.8, "collector shrugs otherwise")

	# --- Many auctions
	var mgr := AuctionManager.new()
	mgr.set_process(false)
	add_child(mgr)
	var sold := 0
	var unsold := 0
	Quests.chapter = Quests.CHAPTERS.size()  # story rewards would change the gold this test balances
	for i in 40:
		GameState.fish_caught.emit(guppy)
		var rec: CatchRecord = Inventory.catches[-1]
		var gold_before := GameState.gold
		var count_before := Inventory.catches.size()
		var sale := _run_auction(mgr, rec, 6, 10)
		if sale == null:
			_check(false, "auction produced a sale")
			continue
		if sale.sold:
			sold += 1
			if sale.fee != roundi(sale.price * 0.05) or GameState.gold != gold_before + sale.net \
					or Inventory.catches.size() != count_before - 1 or sale.price < sale.reserve \
					or sale.price > sale.winner.max_bid:
				_check(false, "sold auction bookkeeping")
		else:
			unsold += 1
			if Inventory.catches.size() != count_before or GameState.gold != gold_before:
				_check(false, "unsold fish must stay in tank, gold unchanged")
	_check(sold > 0, "some auctions sell (%d sold, %d unsold)" % [sold, unsold])

	# --- Reserve above anyone's budget -> unsold, fish kept
	var rec2: CatchRecord = Inventory.catches[0]
	var before := Inventory.catches.size()
	var sale2 := _run_auction(mgr, rec2, 10, 99999)
	_check(sale2 != null and not sale2.sold and Inventory.catches.size() == before, "impossible reserve -> unsold, fish kept")

	# --- Hype rules
	GameState.fish_caught.emit(octo)
	var rec3: CatchRecord = Inventory.catches[-1]
	mgr.start(rec3, 100, 200, false, &"coral_isles", 3)
	_check(mgr.use_hype(0) == "", "no hype during gather")
	while mgr.round_index < 2:
		mgr.advance(0.5)
	_check(mgr.use_hype(0) != "", "hype works mid-auction")
	_check(mgr.use_hype(0) == "", "each hype only once")
	while mgr.round_index < mgr.round_count and mgr.state == AuctionManager.State.ROUNDS:
		mgr.advance(0.5)
	if mgr.state == AuctionManager.State.ROUNDS:
		_check(not mgr.hype_available(1), "no hype in the final round")
	while mgr.state != AuctionManager.State.DONE:
		mgr.advance(0.5)

	# --- Octopus sells well with hype
	var hyped_sale := _run_auction(mgr, rec3 if rec3 in Inventory.catches else Inventory.catches[0], 380, 500, false, true)
	_check(hyped_sale != null, "hyped auction completes")

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

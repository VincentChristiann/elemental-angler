class_name AuctionManager
extends Node
## Runs one auction: list -> gather -> bid in 10-second rounds -> hype -> close.
## Pure logic: the UI listens to the signals. `advance(delta)` is driven by
## _process but can be called directly (tests fast-forward with it).

signal bidder_arrived(bidder: AuctionBidder)
signal round_started(round_index: int, round_count: int)
signal bid_placed(bidder: AuctionBidder, amount: int)
signal bidder_dropped(bidder: AuctionBidder)
signal hype_used(kind: int, text: String)
signal gavel_struck
signal phantom_placed(amount: int)
signal auction_finished(sale: AuctionSale)

enum State { IDLE, GATHER, ROUNDS, DONE }
enum Hype { DESCRIBE, SHOW_OFF, DRAMATIZE }

const HYPE_NAMES: PackedStringArray = ["Describe", "Show off", "Dramatize"]
const ROUND_TIME := 10.0
const QUICK_ROUND_TIME := 6.0  # Common and Uncommon lots move faster
## Auction formats (Addendum 2). Open bidding is the default.
enum Format { OPEN, SEALED, FALLING, RESERVE_ONLY }
const FORMAT_NAMES: PackedStringArray = ["Open bidding", "Sealed bid", "Falling price", "Reserve-only"]
const FORMAT_HINTS: PackedStringArray = [
	"Rising price in rounds. Good for most fish.",
	"One hidden bid each; highest wins. Best for rare fish with strong bidders.",
	"Starts high and drops each round; the first buyer wins. Quick sales.",
	"A fixed price (your reserve); one buyer takes it. Safe sales.",
]
const GATHER_TIME := 3.0
const MIN_ROUNDS := 6
const MAX_ROUNDS := 9
const LISTING_FEE := 0.05

var state: State = State.IDLE
var record: CatchRecord
var fish: FishData
var opening := 0
var reserve := 0
var live := false
var format := Format.OPEN
var round_time := ROUND_TIME
var _buy_threshold := 1.0
var bidders: Array[AuctionBidder] = []
var leader: AuctionBidder
var _phantom_used := false
var current_price := 0
var round_index := 0
var round_count := 0
var elapsed := 0.0

var _t := 0.0
var _round_t := 0.0
var _arrivals: Array = []  # of Evt
var _events: Array = []    # of Evt
var _hype_used: Array[bool] = [false, false, false]
var _demand := 1.0
var _region_id: StringName
## Hired-auctioneer runs: no player hype, no payout here (Auctioneers pays out), and the
## tier's price factor / mood handling apply. See Auctioneers.run_cycle.
var unattended := false
var price_factor := 1.0
var steady_moods := false
var noble_boost := false


class Evt extends RefCounted:
	var t: float
	var bidder: AuctionBidder

	func _init(p_t: float, p_b: AuctionBidder) -> void:
		t = p_t
		bidder = p_b


func _process(delta: float) -> void:
	advance(delta)


func start(rec: CatchRecord, opening_price: int, reserve_price: int, as_live: bool, region_id: StringName, slots: int, fmt := Format.OPEN) -> void:
	format = fmt
	var full := QUICK_ROUND_TIME if rec.fish.rarity <= Rarity.Type.UNCOMMON else ROUND_TIME
	round_time = full if fmt == Format.OPEN or fmt == Format.SEALED else ROUND_TIME * 0.6
	record = rec
	fish = rec.fish
	opening = maxi(1, opening_price)
	reserve = maxi(opening, reserve_price)
	live = as_live
	leader = null
	current_price = opening
	round_index = 0
	round_count = randi_range(MIN_ROUNDS, MAX_ROUNDS)
	match fmt:
		Format.SEALED:
			round_count = 2     # round 1: hype the room; round 2: the envelopes open
		Format.FALLING:
			round_count = 6
			opening = maxi(1, opening_price)
			reserve = clampi(reserve_price, 1, opening)  # the floor may be below the start
			opening = maxi(opening, reserve)
		Format.RESERVE_ONLY:
			round_count = 3
			opening = reserve
	if fmt == Format.OPEN and GameState.power_active(&"smooth_talker"):
		round_count += 1  # bidders stay for one extra round
	if fmt == Format.OPEN and GameState.origin() == &"merchant" and not GameState.owned_shops.is_empty() and GameState.owned_shops[0] == region_id:
		round_count += 1  # Merchant's heir: bidders linger at your first shop
	elapsed = 0.0
	_t = 0.0
	_events.clear()
	_hype_used = [false, false, false]
	_phantom_used = false
	_region_id = region_id
	_demand = Market.demand_for(region_id, fish.id) * GameState.difficulty_price_mult()
	_gather(slots)
	state = State.GATHER


func _gather(slots: int) -> void:
	bidders.clear()
	_arrivals.clear()
	slots += Seasons.extra_bidder_slots()  # harvest market
	var chance := clampf(0.55 + GameState.reputation * 0.5 + _time_bonus() + Progress.crowd_bonus_skill(), 0.3, 1.0)
	chance = minf(1.0, chance * (1.0 + Progress.crowd_bonus(_region_id)))  # regional reputation draws a crowd
	var n := 0
	for i in slots:
		if randf() < chance:
			n += 1
	n = mini(maxi(n, 1) + (Progress.extra_bidders() if not unattended else 0), slots + 1)
	if Quests.rival_active_in(_region_id) and n > 1 and randf() < 0.3:
		n -= 1  # Captain Marlow steals a bidder
	# Some bidders only bother with rarer fish (Alchemists: Epic and higher).
	var pool: Array[StringName] = []
	for id in (GameState.regions[_region_id] as RegionData).bidder_ids:
		if BidderDatabase.get_by_id(id).min_rarity <= fish.rarity:
			pool.append(id)
	if pool.is_empty():
		pool = (GameState.regions[_region_id] as RegionData).bidder_ids.duplicate()
	if Quests.alchemists_unlocked and &"alchemist" not in pool and fish.rarity >= Rarity.Type.EPIC:
		pool.append(&"alchemist")  # the healer's cure: Alchemists attend everywhere
	if (Progress.famous_bidders(_region_id) or Seasons.nobles_visit(_region_id)) and &"noble" not in pool and fish.rarity >= Rarity.Type.RARE:
		pool.append(&"noble")  # Famous or winter: nobles turn up
	elif Seasons.nobles_visit(_region_id) and &"noble" in pool:
		pool.append(&"noble")  # winter: nobles visit more often
	for i in n:
		var data := BidderDatabase.get_by_id(_pick_bidder(pool))
		var b := AuctionBidder.new()
		b.setup(data, fish, record.freshness(), _demand, live and not record.cooked, record.cooked, record)
		var sm := Seasons.bidder_mult(data.kind, _region_id)
		if sm != 1.0:
			b.apply_hype(sm)  # seasonal taste: Chefs in spring, Collectors in summer, Alchemists in autumn
		if not unattended and Progress.price_mult() > 1.0:
			b.apply_hype(Progress.price_mult())  # Hard bargain: final prices +5%
		if steady_moods and b.mood < 0.98:
			b.valuation *= 0.98 / b.mood  # Masters and Legends handle bidder moods well
			b.mood = 0.98
			b.max_bid = mini(int(b.valuation), b.budget)
		if record.variant == &"golden" and data.kind == BidderData.Kind.NOBLE:
			# Nobles can't resist a golden fish: they always pay over the reserve.
			var floor_bid := ceili(float(reserve) * 1.1)
			b.budget = maxi(b.budget, floor_bid)
			b.valuation = maxf(b.valuation, float(floor_bid))
			b.max_bid = mini(int(b.valuation), b.budget)
		bidders.append(b)
		_arrivals.append(Evt.new(float(i + 1) * GATHER_TIME / float(n + 1), b))


## Picks a bidder type, weighting by who is around at this hour (Chefs by day,
## Collectors at dusk, Alchemists at night).
func _pick_bidder(pool: Array[StringName]) -> StringName:
	var total := 0.0
	var weights: Array[float] = []
	for id in pool:
		var w := TimeManager.bidder_weight(BidderDatabase.get_by_id(id).kind)
		if noble_boost and BidderDatabase.get_by_id(id).kind == BidderData.Kind.NOBLE:
			w *= 3.0
		weights.append(w)
		total += w
	var roll := randf() * total
	for i in pool.size():
		roll -= weights[i]
		if roll <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]


## Dusk draws bigger crowds (Addendum 1: +15%).
func _time_bonus() -> float:
	return TimeManager.crowd_bonus()


func advance(delta: float) -> void:
	match state:
		State.GATHER:
			_t += delta
			elapsed += delta
			while not _arrivals.is_empty() and _arrivals[0].t <= _t:
				bidder_arrived.emit(_arrivals.pop_front().bidder)
			if _t >= GATHER_TIME:
				_begin_round(1)
		State.ROUNDS:
			_round_t += delta
			elapsed += delta
			while not _events.is_empty() and _events[0].t <= _round_t:
				_run_event(_events.pop_front())
			if _round_t >= round_time:
				if round_index >= round_count or _nobody_can_raise_now():
					_close()
				else:
					_begin_round(round_index + 1)


func round_progress() -> float:
	return clampf(_round_t / round_time, 0.0, 1.0) if state == State.ROUNDS else 0.0


func _min_increment() -> int:
	return maxi(1, roundi(current_price * 0.03))


func _bid_floor() -> int:
	return current_price + _min_increment() if leader != null else opening


func _can_raise(b: AuctionBidder) -> bool:
	return b != leader and b.max_bid >= _bid_floor()


func _nobody_can_raise() -> bool:
	for b in bidders:
		if _can_raise(b):
			return false
	return true


func _nobody_can_raise_now() -> bool:
	match format:
		Format.SEALED:
			return round_index >= 2
		Format.FALLING, Format.RESERVE_ONLY:
			for b in bidders:
				if b.max_bid >= reserve:
					return false
			return true
	return _nobody_can_raise()


func _begin_round(i: int) -> void:
	round_index = i
	_round_t = 0.0
	_events.clear()
	state = State.ROUNDS
	if format != Format.OPEN:
		_begin_special_round(i)
		return
	var frac := float(i - 1) / float(maxi(round_count - 1, 1))
	for b in bidders:
		if b.active and b != leader and b.max_bid < _bid_floor():
			b.active = false
			bidder_dropped.emit(b)
		if not b.active or b == leader:
			continue
		# Early bidders fade as the auction goes on; late bidders wake up.
		var p := lerpf(lerpf(0.9, 0.4, frac), lerpf(0.35, 0.95, frac), b.data.lateness)
		if randf() > p:
			continue
		var t := lerpf(randf_range(0.5, 5.0), randf_range(5.0, 9.5), b.data.lateness)
		_events.append(Evt.new(t * round_time / ROUND_TIME, b))
	_events.sort_custom(func(a: Evt, c: Evt) -> bool: return a.t < c.t)
	round_started.emit(i, round_count)


func _run_event(e: Evt) -> void:
	var b := e.bidder
	if format == Format.FALLING or format == Format.RESERVE_ONLY:
		if state == State.ROUNDS and float(b.max_bid) * _buy_threshold >= float(current_price):  # first buyer takes it
			leader = b
			b.last_bid = current_price
			bid_placed.emit(b, current_price)
			_close()
		return
	if not b.active or b == leader:
		return
	var floor_price := _bid_floor()
	if b.max_bid < floor_price:
		b.active = false
		bidder_dropped.emit(b)
		return
	var pct := lerpf(0.05, 0.12, b.data.aggression) + randf_range(0.0, 0.04) + (Progress.raise_bonus() if not unattended else 0.0)
	if round_index == 1 and GameState.power_active(&"heat_of_bidding"):
		pct += 0.08  # first-round bids rise faster
	var target := maxi(floor_price, ceili(current_price * (1.0 + pct)))
	if leader == null:
		var lift := randf_range(0.1, 0.15) if GameState.power_active(&"appraisers_eye") else randf_range(0.0, pct)
		target = maxi(opening, ceili(opening * (1.0 + lift)))
	var amount := mini(b.max_bid, target)
	current_price = amount
	leader = b
	b.last_bid = amount
	bid_placed.emit(b, amount)


## Sealed, falling and reserve-only rounds.
func _begin_special_round(i: int) -> void:
	match format:
		Format.SEALED:
			if i == 2:  # envelopes: each bidder shades their top price a little
				for b in bidders:
					var bid := roundi(float(b.max_bid) * randf_range(0.82, 0.98))
					if bid >= opening and bid > current_price and (leader == null or bid > current_price):
						leader = b
						current_price = bid
						b.last_bid = bid
						bid_placed.emit(b, bid)
		Format.FALLING:
			current_price = roundi(lerpf(float(opening), float(reserve), float(i - 1) / float(maxi(round_count - 1, 1))))
			_schedule_buyers(0.7, 0.85)  # patient buyers wait for a bargain
		Format.RESERVE_ONLY:
			current_price = reserve
			_schedule_buyers(0.55, 1.0)
	round_started.emit(i, round_count)


## Every bidder who can pay today's price may step up at some moment of the round.
func _schedule_buyers(chance: float, patience: float) -> void:
	_buy_threshold = patience
	for b in bidders:
		if float(b.max_bid) * patience >= float(current_price) and randf() < chance:
			_events.append(Evt.new(randf_range(0.5, round_time - 0.5), b))
	_events.sort_custom(func(a: Evt, c: Evt) -> bool: return a.t < c.t)


# --- Hype --------------------------------------------------------------------

## Hype can be used once each, during the rounds, but not in the final round.
func hype_available(kind: int) -> bool:
	return state == State.ROUNDS and round_index < round_count and not _hype_used[kind]


func use_hype(kind: int) -> String:
	if not hype_available(kind):
		return ""
	_hype_used[kind] = true
	var text := ""
	match kind:
		Hype.DESCRIBE:
			_hype_all(1.05, [])
			text = "You describe the %s in loving detail. (+5%%)" % fish.display_name
		Hype.SHOW_OFF:
			_hype_all(1.08, [BidderData.Kind.COLLECTOR, BidderData.Kind.AQUARIUM_OWNER])
			text = "You show off the catch! Collectors and aquarists lean in. (+8%)"
		Hype.DRAMATIZE:
			if randf() < 0.7:
				_hype_all(1.12, [])
				text = "You tell a thrilling tale of the fight! (+12%)"
			else:
				_hype_all(0.96, [])
				text = "Your story falls flat... (-4%)"
	hype_used.emit(kind, text)
	return text


func _hype_all(factor: float, only_kinds: Array) -> void:
	factor = 1.0 + (factor - 1.0) * Progress.hype_mult()
	for b in bidders:
		if only_kinds.is_empty() or b.data.kind in only_kinds:
			b.apply_hype(factor)
		# A bidder priced out earlier may jump back in.
		if not b.active and b.max_bid >= _bid_floor():
			b.active = true


# --- Quick Gavel -------------------------------------------------------------

## The price a Quick Gavel would close at: 90% of the top bid.
func gavel_price() -> int:
	return floori(current_price * 0.9)


## Quick Gavel (Lightning power): end the auction now at 90% of the top bid,
## as long as that still meets your reserve.
func gavel_available() -> bool:
	return state == State.ROUNDS and format == Format.OPEN and leader != null and GameState.power_active(&"quick_gavel") \
			and gavel_price() >= reserve


func quick_gavel() -> bool:
	if not gavel_available():
		return false
	current_price = gavel_price()
	gavel_struck.emit()
	_close()
	return true


## Phantom Bidder (Void power): once per auction, place a fake bid that lifts the
## price one step. It can never push the price past what the real leader would pay.
func phantom_available() -> bool:
	return state == State.ROUNDS and format == Format.OPEN and leader != null and not _phantom_used \
			and GameState.power_active(&"phantom_bidder") and leader.max_bid > current_price


func phantom_bid() -> bool:
	if not phantom_available():
		return false
	_phantom_used = true
	current_price = mini(leader.max_bid, current_price + maxi(_min_increment(), roundi(current_price * 0.1)))
	phantom_placed.emit(current_price)
	return true


# --- Close -------------------------------------------------------------------

func _close() -> void:
	state = State.DONE
	var sale := AuctionSale.new()
	sale.fish = fish
	sale.record = record
	sale.opening = opening
	sale.reserve = reserve
	sale.rounds = round_index
	sale.winner = leader
	if leader != null and not unattended and format == Format.OPEN and current_price < reserve \
			and Progress.has_skill(&"haggling_3") and float(current_price) >= float(reserve) * 0.9:
		current_price = reserve  # Closer: a near-miss still sells at your reserve
	sale.price = current_price if leader != null else 0
	sale.sold = leader != null and current_price >= reserve
	if unattended:
		if sale.sold:
			sale.price = roundi(float(sale.price) * price_factor)
		auction_finished.emit(sale)
		return
	if sale.sold:
		sale.fee = roundi(sale.price * LISTING_FEE)
		sale.net = sale.price - sale.fee
		GameState.gold += sale.net
		GameState.note_sale(record)
		Market.record_sale(_region_id, fish.id, sale.price)
		Inventory.remove_catch(record)
		GameState.reputation += 0.02 + (0.02 if sale.price > record.base_value() else 0.0)
	else:
		Progress.on_failed_auction(_region_id)
	auction_finished.emit(sale)
	GameState.auction_finished.emit(sale)


## Runs a whole auction instantly (used for hired auctioneers).
func run_to_end() -> AuctionSale:
	var result: Array[AuctionSale] = []
	var cb := func(s: AuctionSale) -> void: result.append(s)
	auction_finished.connect(cb)
	var guard := 0
	while state != State.DONE and guard < 4000:
		advance(1.0)
		guard += 1
	auction_finished.disconnect(cb)
	return result[0] if not result.is_empty() else null

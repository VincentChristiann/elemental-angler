extends Node
## Autoload: hired auctioneers. A hired auctioneer runs a shop's auctions while you are
## away, using fish stored in that shop's own tanks and your standing instructions.
##   Working   the tank holds a fish they are allowed to sell (and the vault has room)
##   Sleeping  nothing to sell: no auctions, no wages, the sleeping sign goes up
## One unattended auction takes one in-game hour (= one real minute). Offline progress is
## capped at 8 hours.

signal auctioneer_left(state: ShopState)
signal sale_made(state: ShopState, sale: AuctionSale)

const OFFLINE_CAP_HOURS := 8.0
const MAX_CYCLES_PER_STEP := 200
const MAX_LEVEL := 10
const XP_PER_LEVEL := 100
const LEVEL_PRICE_BONUS := 0.01  # +1% price per level above 1
const SPECIALTY_BONUS := 0.10
const WAGE_MIN_MULT := 0.5
const WAGE_MAX_MULT := 1.5
const LEAVE_REPUTATION := 0.05

var tiers: Array[AuctioneerData] = []
var _last_hours := -1.0


func _ready() -> void:
	for t in ResLoader.load_dir("res://data/auctioneers"):
		tiers.append(t as AuctioneerData)
	tiers.sort_custom(func(a: AuctioneerData, b: AuctioneerData) -> bool: return a.tier < b.tier)


func tier_data(id: StringName) -> AuctioneerData:
	for t in tiers:
		if t.id == id:
			return t
	return null


func _now_hours() -> float:
	return float(GameState.day) * 24.0 + GameState.hour()


## Moves the clock mark to now without running anything (after load / new game).
func resync() -> void:
	_last_hours = _now_hours()


func _process(_delta: float) -> void:
	var now := _now_hours()
	if _last_hours < 0.0 or now < _last_hours:
		_last_hours = now
		return
	var cycles := floori(now - _last_hours)
	if cycles <= 0:
		return
	_last_hours += float(cycles)
	advance_hours(cycles)


# --- Hiring --------------------------------------------------------------------

func has_auctioneer(st: ShopState) -> bool:
	return not st.auctioneer.is_empty()


func tier_of(st: ShopState) -> AuctioneerData:
	return tier_data(StringName(str(st.auctioneer.get("tier", "")))) if has_auctioneer(st) else null


func specialty_names() -> PackedStringArray:
	var out: PackedStringArray = []
	for k in BidderData.Kind.keys():
		out.append(String(k).to_lower())
	return out


func hire(st: ShopState, tier_id: StringName, specialty: String) -> bool:
	var t := tier_data(tier_id)
	if t == null or has_auctioneer(st) or GameState.gold < t.hire_cost or specialty not in specialty_names():
		return false
	GameState.gold -= t.hire_cost
	st.auctioneer = {
		"tier": String(t.id), "specialty": specialty, "level": 1, "xp": 0, "sold": 0,
		"wage_cut": t.wage_cut, "reserve_pct": 0.6, "max_rarity": t.max_rarity,
	}
	GameState.notice.emit("Hired a %s auctioneer." % t.display_name)
	GameState.shops_changed.emit()
	return true


func fire(st: ShopState) -> void:
	st.auctioneer = {}
	GameState.shops_changed.emit()


## Standing instructions: reserve as a share of the fish's base value, highest rarity to sell,
## and the wage cut you offer (0.5x to 1.5x of the tier's; low offers make them leave).
func set_instructions(st: ShopState, reserve_pct: float, max_rarity: int, wage_cut := -1.0) -> void:
	var t := tier_of(st)
	if t == null:
		return
	st.auctioneer["reserve_pct"] = clampf(reserve_pct, 0.2, 1.5)
	st.auctioneer["max_rarity"] = clampi(max_rarity, 0, t.max_rarity)
	if wage_cut >= 0.0:
		st.auctioneer["wage_cut"] = clampf(wage_cut, t.wage_cut * WAGE_MIN_MULT, t.wage_cut * WAGE_MAX_MULT)


func level_of(st: ShopState) -> int:
	return int(st.auctioneer.get("level", 1)) if has_auctioneer(st) else 0


## Tier price factor plus a small bonus for every level they have earned.
func price_factor(st: ShopState) -> float:
	var t := tier_of(st)
	return 0.0 if t == null else t.price_factor + LEVEL_PRICE_BONUS * float(level_of(st) - 1)


func sell_cap(st: ShopState) -> int:
	var t := tier_of(st)
	return -1 if t == null else mini(t.max_rarity, int(st.auctioneer.get("max_rarity", t.max_rarity)))


## Fish in this shop's tank the auctioneer is allowed to sell, best value first.
func eligible(st: ShopState) -> Array[CatchRecord]:
	var out: Array[CatchRecord] = []
	var cap := sell_cap(st)
	for r in Inventory.records_in(st.key()):
		if r.fish.rarity <= cap:
			out.append(r)
	out.sort_custom(func(a: CatchRecord, b: CatchRecord) -> bool: return a.base_value() > b.base_value())
	return out


## &"none", &"working", &"sleeping" (nothing they may sell) or &"vault_full".
## The auction format a shop's auctioneer runs. Apprentices only manage open
## bidding and fixed-price sales; later tiers handle every format.
func format_of(st: ShopState) -> int:
	var f := int(st.auctioneer.get("format", AuctionManager.Format.OPEN))
	var t := tier_of(st)
	if t != null and t.id == &"apprentice" and f != AuctionManager.Format.OPEN and f != AuctionManager.Format.RESERVE_ONLY:
		return AuctionManager.Format.OPEN
	return f


func set_format(st: ShopState, fmt: int) -> void:
	if has_auctioneer(st):
		st.auctioneer["format"] = fmt


func status(st: ShopState) -> StringName:
	if not has_auctioneer(st):
		return &"none"
	if st.vault >= st.vault_capacity():
		return &"vault_full"
	return &"working" if not eligible(st).is_empty() else &"sleeping"


func status_text(st: ShopState) -> String:
	match status(st):
		&"working": return "Working"
		&"sleeping": return "Zzz... Sleeping (no fish they can sell)"
		&"vault_full": return "Waiting: the vault is full"
	return "No auctioneer"


# --- Running auctions ----------------------------------------------------------

## One auction for one shop. Returns the sale (null if nothing was listed).
func run_cycle(st: ShopState) -> AuctionSale:
	if status(st) != &"working":
		return null
	var rec: CatchRecord = eligible(st)[0]
	var t := tier_of(st)
	var mgr := AuctionManager.new()
	mgr.unattended = true
	mgr.price_factor = 1.0
	mgr.steady_moods = t.steadies_moods
	mgr.noble_boost = t.attracts_nobles
	var base := float(rec.base_value())
	var opening := maxi(1, roundi(base * 0.4))
	var reserve := maxi(opening, roundi(base * float(st.auctioneer.get("reserve_pct", 0.6))))
	var fmt := format_of(st)
	if fmt == AuctionManager.Format.FALLING:
		opening = roundi(base * 1.5)
	mgr.start(rec, opening, reserve, false, st.region_id, st.bidder_slots(), fmt)
	var sale := mgr.run_to_end()
	mgr.free()
	if sale == null:
		return null
	if sale.sold:
		var skill := price_factor(st)
		if str(st.auctioneer.get("specialty", "")) == String(BidderData.Kind.keys()[sale.winner.data.kind]).to_lower():
			skill += SPECIALTY_BONUS  # a bidder type they know well pays 10% more
		sale.price = roundi(float(sale.price) * skill)
		var wage := roundi(float(sale.price) * float(st.auctioneer.get("wage_cut", t.wage_cut)))
		sale.fee = wage
		sale.net = sale.price - wage
		st.vault = mini(st.vault + sale.net, st.vault_capacity())
		GameState.note_sale(rec)
		Market.record_sale(st.region_id, rec.fish.id, sale.price)
		Inventory.remove_catch(rec)
		GameState.reputation += 0.01
		_gain_xp(st, 10 + 5 * rec.fish.rarity)
		sale_made.emit(st, sale)
	return sale


func _gain_xp(st: ShopState, xp: int) -> void:
	var a := st.auctioneer
	a["sold"] = int(a.get("sold", 0)) + 1
	a["xp"] = int(a.get("xp", 0)) + xp
	while int(a["level"]) < MAX_LEVEL and int(a["xp"]) >= int(a["level"]) * XP_PER_LEVEL:
		a["xp"] = int(a["xp"]) - int(a["level"]) * XP_PER_LEVEL
		a["level"] = int(a["level"]) + 1
		GameState.notice.emit("Your %s auctioneer reached level %d!" % [tier_of(st).display_name, a["level"]])


## Chance, per sale, that the auctioneer walks out for a rival shop: an offer below 80% of
## the tier's wage cut adds 3%, and a poor shop reputation adds 2%.
func leave_chance(st: ShopState) -> float:
	var t := tier_of(st)
	if t == null:
		return 0.0
	var chance := 0.0
	if float(st.auctioneer.get("wage_cut", t.wage_cut)) < t.wage_cut * 0.8:
		chance += 0.03
	if GameState.reputation < LEAVE_REPUTATION:
		chance += 0.02
	return chance


## Runs `hours` in-game hours: every working shop sells one fish per hour.
func advance_hours(hours: float) -> void:
	var cycles := mini(ceili(hours), MAX_CYCLES_PER_STEP)
	for st in GameState.all_shop_states():
		for i in cycles:
			if status(st) != &"working":
				break
			run_cycle(st)
			if randf() < leave_chance(st):
				var t := tier_of(st)
				GameState.notice.emit("Your %s auctioneer left for a rival shop in %s!" % [t.display_name, (GameState.regions[st.region_id] as RegionData).display_name])
				st.auctioneer = {}
				auctioneer_left.emit(st)
				break
	GameState.shops_changed.emit()


## Takes the coins out of a shop's vault.
func collect(st: ShopState) -> int:
	var n := st.vault
	st.vault = 0
	GameState.gold += n
	if n > 0:
		GameState.shops_changed.emit()
	return n


func total_vault() -> int:
	var n := 0
	for st in GameState.all_shop_states():
		n += st.vault
	return n


## Called after loading a save: sells for the time the game was closed (capped at 8 hours).
func offline_catch_up(seconds: float) -> int:
	var hours := minf(seconds / 60.0, OFFLINE_CAP_HOURS * 60.0)  # one sale per real minute
	var before := total_vault()
	advance_hours(hours)
	resync()
	return total_vault() - before

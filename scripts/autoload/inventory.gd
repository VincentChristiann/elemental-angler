extends Node
## Autoload: tanks (carried + shop tank), freshness decay and essence.

signal catch_added(record: CatchRecord)
signal tanks_changed
signal essence_changed(element: int, amount: int)

## The storehouse tank: its shop_key and size. Fish keep like in a basic shop tank.
const HOME_TANK := "home"
const HOME_SLOTS := 12

## Fish you carry with you (6, plus the boat's tank slots). Full = you cannot
## cast until you sell or store.
var carry_capacity: int:
	get:
		return GameState.carry_capacity()
var catches: Array[CatchRecord] = []
## Element.Type -> banked essence.
var essence: Dictionary = {}

var _last_day := 1
var _essence_frac: Dictionary = {}


func _ready() -> void:
	GameState.fish_caught.connect(_on_fish_caught)
	GameState.day_changed.connect(_on_day_changed)


## Back to an empty tank (new game / before loading a save).
func reset() -> void:
	catches.clear()
	essence.clear()
	_essence_frac.clear()
	_last_day = 1
	tanks_changed.emit()


func carried_count() -> int:
	var n := 0
	for r in catches:
		if not r.in_good_tank:
			n += 1
	return n


## Fish sitting in tanks (all shops).
func stored_count() -> int:
	return catches.size() - carried_count()


func can_carry_more() -> bool:
	return carried_count() < carry_capacity


## The tank key used when none is given: the first shop in the current region (else the first shop at all).
func default_shop_key() -> String:
	var rid: StringName = GameState.current_region.id if GameState.current_region != null else &""
	if GameState.has_shop(rid, 0):
		return ShopState.make_key(rid, 0)
	if not GameState.owned_shops.is_empty():
		return ShopState.make_key(GameState.owned_shops[0], 0)
	return ShopState.make_key(&"coral_isles", 0)


## Tank slots used in one shop tank (Rare takes 2, Epic 3, Legendary+ 5; Giant/Primal +1).
func tank_used(key: String) -> int:
	var n := 0
	for r in catches:
		if r.shop_key == key or r.shop_key == "ship:" + key:  # shipments hold their place
			n += r.slots()
	return n


func tank_capacity(key: String) -> int:
	if key == HOME_TANK:
		return HOME_SLOTS
	var parts := key.split("#")
	var st := GameState.shop_state(StringName(parts[0]), int(parts[1])) if parts.size() == 2 else null
	return st.tank_capacity() if st != null else ShopState.TANK_SLOTS[0]


func tank_free(key: String) -> int:
	return tank_capacity(key) - tank_used(key)


func records_in(key: String) -> Array[CatchRecord]:
	var out: Array[CatchRecord] = []
	for r in catches:
		if r.shop_key == key:
			out.append(r)
	return out


## Moves a fish into a shop tank if its slots fit.
func move_to_shop_tank(rec: CatchRecord, key := "") -> bool:
	if key == "":
		key = default_shop_key()
	if rec.in_good_tank or tank_free(key) < rec.slots():
		return false
	rec.shop_key = key
	tanks_changed.emit()
	return true


func take_from_shop_tank(rec: CatchRecord) -> bool:
	if not rec.in_good_tank or rec.is_shipping() or not can_carry_more():
		return false
	rec.shop_key = ""
	tanks_changed.emit()
	return true


## A fish that arrives by other means than your line (bought, stolen, won back):
## no catch rewards.
func add_record(rec: CatchRecord) -> void:
	rec.shop_key = ""
	catches.append(rec)
	tanks_changed.emit()


func remove_catch(rec: CatchRecord) -> void:
	catches.erase(rec)
	tanks_changed.emit()


## Spend banked essence; false (and nothing spent) if you don't have enough.
func spend_essence(element: int, amount: int) -> bool:
	if essence_of(element) < amount:
		return false
	essence[element] = essence_of(element) - amount
	essence_changed.emit(element, essence_of(element))
	return true


## Adds essence, carrying fractions so the +10% night bonus is not rounded away.
func _add_essence(element: int, amount: float) -> void:
	var total: float = amount + float(_essence_frac.get(element, 0.0))
	var whole := int(floor(total + 0.0001))
	_essence_frac[element] = total - float(whole)
	essence[element] = essence_of(element) + whole
	essence_changed.emit(element, essence_of(element))


func essence_of(element: int) -> int:
	return int(essence.get(element, 0))


func _on_fish_caught(fish: FishData) -> void:
	var record := CatchRecord.new(fish, GameState.day)
	record.variant = GameState.next_variant
	record.extra_element = GameState.next_extra_element
	GameState.next_variant = &"standard"
	GameState.next_extra_element = -1
	GameState.note_catch(fish)
	catches.append(record)
	catch_added.emit(record)
	Progress.on_catch(record)
	Crafting.on_catch(record)
	tanks_changed.emit()
	for e in record.elements():  # dual-element and Prismatic fish drop essence of both
		_add_essence(e, float(fish.essence_value()) * TimeManager.essence_mult() * record.variant_data().essence_mult)


## Ages carried fish by the days that actually passed (travel can skip several).
func _on_day_changed(day: int) -> void:
	var elapsed := day - _last_day
	_last_day = day
	if elapsed <= 0:
		return
	for i in elapsed:
		_decay_one_day(day - elapsed + i)
	# Species kept for a whole day unlock their aquarium-book entry.
	var kept: Array[FishData] = []
	for r in catches:
		if r.day_caught < day and r.freshness() > 0.0 and r.fish not in kept:
			kept.append(r.fish)
	GameState.aquarium_day_tick(kept)


## One in-game day passes (`ended` is the day that just finished).
func _decay_one_day(ended: int) -> void:
	var extra := GameState.extra_decay()
	# Auctioneers feed their tank from stored food.
	for st in GameState.all_shop_states():
		if st.food > 0 and Auctioneers.has_auctioneer(st):
			for r in records_in(st.key()):
				if st.food > 0 and r.fed_day != ended and not r.cooked:
					st.food -= 1
					r.fed_day = ended
					r.loss = maxf(0.0, r.loss - FishCare.FEED_RESTORE)
	for r in catches:
		if r.cooked or r.is_shipping():
			continue
		if r.shop_key == "":
			r.loss = minf(1.0, r.loss + FishCare.CARRIED_LOSS + extra)
			continue
		var parts := r.shop_key.split("#")
		var st := GameState.shop_state(StringName(parts[0]), int(parts[1])) if parts.size() == 2 else null
		var rate := FishCare.base_rate(st, r) if st != null else FishCare.TANK_RATES[0]
		var mates := records_in(r.shop_key)
		rate += FishCare.neighbor_loss(r, mates, r.fed_day == ended) + extra
		r.loss = minf(1.0, r.loss + rate)

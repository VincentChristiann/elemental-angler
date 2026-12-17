extends Node
## Autoload: tanks (carried + shop tank), freshness decay and essence.

signal catch_added(record: CatchRecord)
signal tanks_changed
signal essence_changed(element: int, amount: int)

## Fish you carry with you (6, plus the boat's tank slots). Full = you cannot
## cast until you sell or store.
var carry_capacity: int:
	get:
		return GameState.carry_capacity()
## Slots in the shop's good tank (only reachable at the shop).
var good_tank_capacity := 4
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


func stored_count() -> int:
	return catches.size() - carried_count()


func can_carry_more() -> bool:
	return carried_count() < carry_capacity


func move_to_shop_tank(rec: CatchRecord) -> bool:
	if rec.in_good_tank or stored_count() >= good_tank_capacity:
		return false
	rec.in_good_tank = true
	tanks_changed.emit()
	return true


func take_from_shop_tank(rec: CatchRecord) -> bool:
	if not rec.in_good_tank or not can_carry_more():
		return false
	rec.in_good_tank = false
	tanks_changed.emit()
	return true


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
	tanks_changed.emit()
	for e in record.elements():  # dual-element and Prismatic fish drop essence of both
		_add_essence(e, float(fish.essence_value()) * TimeManager.essence_mult() * record.variant_data().essence_mult)


## Ages carried fish by the days that actually passed (travel can skip several).
func _on_day_changed(day: int) -> void:
	var elapsed := day - _last_day
	_last_day = day
	if elapsed <= 0:
		return
	for r in catches:
		if not r.in_good_tank and not r.cooked:
			r.days_outside += elapsed

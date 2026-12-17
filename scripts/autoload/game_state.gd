extends Node
## Autoload: gold, day clock, regional demand, shops, reputation and global signals.

signal gold_changed(gold: int)
signal day_changed(day: int)
signal fish_caught(fish: FishData)
signal notice(text: String)
signal shops_changed
signal shop_opened(shop: Node)
signal auction_finished(sale: AuctionSale)

## Enough for exactly one Shop 1, since shops are how you earn gold.
const STARTING_GOLD := 300
## Shop 1, 2, 3 (shop 4+ will be previous cost x 2.5).
const SHOP_COSTS: Array[int] = [300, 800, 2000]
## Real seconds per in-game day.
const DAY_LENGTH := 300.0

var gold := STARTING_GOLD:
	set(v):
		gold = v
		gold_changed.emit(gold)
var day := 1:
	set(v):
		day = v
		day_changed.emit(day)
## 0..1 through the day (0.5 = noon).
var time_of_day := 0.35
var discovered_regions: Array[StringName] = [&"coral_isles"]
var owned_shops: Array[StringName] = []
var current_region: RegionData
## Grows with successful sales; draws more bidders to your shops.
var reputation := 0.0
## True while a full-screen menu is open: the clock stops and the player freezes.
var modal_open := false
## region id -> demand multiplier (0.7 to 1.5), re-rolled every in-game day.
var demand: Dictionary = {}

## Element of the equipped rod (Element.NONE for the Wooden rod).
var rod_element: int = Element.NONE
## Highest rarity the rod can hook. Milestone 1 lets every rarity through so
## all three starter fish can be caught; milestone 3 enforces the rod tiers
## (Wooden = Common ... Relic = Legendary).
var rod_max_rarity: int = Rarity.Type.EPIC
## Seconds added to every hook window (Static Snap power etc.).
var hook_window_bonus := 0.0


func _ready() -> void:
	current_region = load("res://data/regions/coral_isles.tres") as RegionData


func _process(delta: float) -> void:
	if modal_open:
		return
	time_of_day += delta / DAY_LENGTH
	if time_of_day >= 1.0:
		time_of_day -= 1.0
		_roll_demand()
		day += 1


func hour() -> float:
	return time_of_day * 24.0


func clock_text() -> String:
	var h := int(hour())
	return "%02d:%02d" % [h, int((hour() - h) * 60.0)]


func demand_for(region_id: StringName) -> float:
	return float(demand.get(region_id, 1.0))


func _roll_demand() -> void:
	for id in discovered_regions:
		demand[id] = clampf(demand_for(id) + randf_range(-0.2, 0.2), 0.7, 1.5)


func next_shop_cost() -> int:
	var n := owned_shops.size()
	if n < SHOP_COSTS.size():
		return SHOP_COSTS[n]
	return roundi(SHOP_COSTS[-1] * pow(2.5, n - SHOP_COSTS.size() + 1))


func buy_shop(region_id: StringName) -> bool:
	if region_id in owned_shops:
		return false
	var cost := next_shop_cost()
	if gold < cost:
		notice.emit("You need %d gold to build a shop." % cost)
		return false
	gold -= cost
	owned_shops.append(region_id)
	shops_changed.emit()
	notice.emit("Shop built! Press [F] at the shop to run auctions.")
	return true

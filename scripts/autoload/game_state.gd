extends Node
## Autoload: gold, day clock, regions, gear, shops, reputation and global signals.

signal gold_changed(gold: int)
signal day_changed(day: int)
signal fish_caught(fish: FishData)
signal notice(text: String)
signal shops_changed
signal equipment_changed
signal region_changed(region: RegionData)
signal shop_opened(shop: Node)
signal travel_opened(boat: Node)
signal auction_finished(sale: AuctionSale)

## Enough for exactly one Shop 1, since shops are how you earn gold.
const STARTING_GOLD := 300
const START_REGION := &"coral_isles"
## Shop 1, 2, 3 (shop 4+ is previous cost x 2.5).
const SHOP_COSTS: Array[int] = [300, 800, 2000]
## Real seconds per in-game day.
const DAY_LENGTH := 300.0
const BASE_CARRY := 6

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
var discovered_regions: Array[StringName] = [START_REGION]
var owned_shops: Array[StringName] = []
## Grows with successful sales; draws more bidders to your shops.
var reputation := 0.0
## True while a full-screen menu is open: the clock stops and the player freezes.
var modal_open := false
## region id -> demand multiplier (0.7 to 1.5), re-rolled every in-game day.
var demand: Dictionary = {}

var regions: Dictionary = {}  # StringName -> RegionData
var rods: Array[RodData] = []
var boats: Array[BoatData] = []
var current_region: RegionData
var rod: RodData
## null until the Skiff is bought.
var boat: BoatData

## Element of the equipped rod (Element.NONE for the Wooden rod). Milestone 4.
var rod_element: int = Element.NONE
## Extra hook window from powers (Static Snap etc.), on top of the rod's.
var power_hook_bonus := 0.0

## Highest rarity the equipped rod can hook.
var rod_max_rarity: int:
	get:
		return rod.max_rarity


func _ready() -> void:
	for r in ResLoader.load_dir("res://data/regions"):
		regions[(r as RegionData).id] = r
	for r in ResLoader.load_dir("res://data/rods"):
		rods.append(r as RodData)
	rods.sort_custom(func(a: RodData, b: RodData) -> bool: return a.tier < b.tier)
	for b in ResLoader.load_dir("res://data/boats"):
		boats.append(b as BoatData)
	boats.sort_custom(func(a: BoatData, b: BoatData) -> bool: return a.tier < b.tier)
	reset()


## Back to a brand-new game.
func reset() -> void:
	gold = STARTING_GOLD
	day = 1
	time_of_day = 0.35
	discovered_regions = [START_REGION]
	owned_shops = []
	reputation = 0.0
	modal_open = false
	demand = {}
	current_region = regions[START_REGION]
	rod = rods[0]
	boat = null
	shops_changed.emit()
	equipment_changed.emit()


func _process(delta: float) -> void:
	if modal_open:
		return
	advance_days(delta / DAY_LENGTH)


## Moves the clock forward; every midnight crossed re-rolls demand and ages fish.
func advance_days(days: float) -> void:
	var t := time_of_day + days
	while t >= 1.0:
		t -= 1.0
		_roll_demand()
		day += 1
	time_of_day = t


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


func hook_window_bonus() -> float:
	return rod.hook_bonus + power_hook_bonus


func carry_capacity() -> int:
	return BASE_CARRY + (boat.carry_bonus if boat != null else 0)


# --- Shops -------------------------------------------------------------------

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


# --- Gear --------------------------------------------------------------------

func next_rod() -> RodData:
	for r in rods:
		if r.tier == rod.tier + 1:
			return r
	return null


func next_boat() -> BoatData:
	var want := (boat.tier + 1) if boat != null else 1
	for b in boats:
		if b.tier == want:
			return b
	return null


func buy_next_rod() -> bool:
	var r := next_rod()
	if r == null:
		return false
	if gold < r.cost:
		notice.emit("You need %d gold for the %s." % [r.cost, r.display_name])
		return false
	gold -= r.cost
	rod = r
	equipment_changed.emit()
	notice.emit("You bought the %s!" % r.display_name)
	return true


func buy_next_boat() -> bool:
	var b := next_boat()
	if b == null:
		return false
	if gold < b.cost:
		notice.emit("You need %d gold for the %s." % [b.cost, b.display_name])
		return false
	gold -= b.cost
	boat = b
	equipment_changed.emit()
	notice.emit("You bought the %s! Find it at the end of the dock." % b.display_name)
	return true


# --- Travel ------------------------------------------------------------------

func boat_tier() -> int:
	return boat.tier if boat != null else 0


## Regions the current boat can sail to from here.
func destinations() -> Array[RegionData]:
	var out: Array[RegionData] = []
	if boat == null:
		return out
	for id: StringName in regions:
		var r: RegionData = regions[id]
		if r != current_region and r.unlock_boat_tier <= boat.tier:
			out.append(r)
	out.sort_custom(func(a: RegionData, b: RegionData) -> bool: return a.travel_fuel < b.travel_fuel)
	return out


func travel_to(region_id: StringName) -> bool:
	var r: RegionData = regions.get(region_id)
	if r == null or boat == null or r.unlock_boat_tier > boat.tier or r == current_region:
		return false
	if gold < r.travel_fuel:
		notice.emit("Not enough gold for fuel (%d)." % r.travel_fuel)
		return false
	gold -= r.travel_fuel
	advance_days(r.travel_days)
	current_region = r
	if region_id not in discovered_regions:
		discovered_regions.append(region_id)
	region_changed.emit(r)
	return true

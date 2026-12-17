extends Node
## Autoload: gold, day clock, regions, gear, shops, reputation and global signals.

signal gold_changed(gold: int)
signal day_changed(day: int)
signal fish_caught(fish: FishData)
signal notice(text: String)
signal shops_changed
signal equipment_changed
signal powers_changed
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
## Elements that can be active (and so power you up) at the same time.
const MAX_ACTIVE := 2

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

var powers: Dictionary = {}  # StringName -> PowerData
var fusions: Array[FusionData] = []
var unlocked_powers: Array[StringName] = []
## Up to MAX_ACTIVE elements whose unlocked powers are in effect (oldest first).
var active_elements: Array[int] = []
## Element chosen for the rod's attunement slot (only used by rods with a slot).
var rod_element: int = Element.NONE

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
	for p in ResLoader.load_dir("res://data/powers"):
		powers[(p as PowerData).id] = p
	for f in ResLoader.load_dir("res://data/fusions"):
		fusions.append(f as FusionData)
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
	unlocked_powers = []
	active_elements = []
	rod_element = Element.NONE
	shops_changed.emit()
	equipment_changed.emit()
	powers_changed.emit()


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


## Hook window added by the rod, Static Snap and the Plasma Line fusion.
func hook_window_bonus() -> float:
	var b := rod.hook_bonus
	if power_active(&"static_snap"):
		b += 0.3
	if fusion_active(&"plasma_line"):
		b += 0.15
	return b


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


## Surge Dash: a hop to a region where you already own a shop.
func _dashing_to(r: RegionData) -> bool:
	return power_active(&"surge_dash") and r.id in owned_shops


func travel_fuel(r: RegionData) -> int:
	return 0 if _dashing_to(r) else r.travel_fuel


## In-game days a trip takes (Current Rider: 30% faster; Surge Dash: a hop).
func travel_time(r: RegionData) -> float:
	if _dashing_to(r):
		return 0.1
	return r.travel_days / 1.3 if power_active(&"current_rider") else r.travel_days


func travel_to(region_id: StringName) -> bool:
	var r: RegionData = regions.get(region_id)
	if r == null or boat == null or r.unlock_boat_tier > boat.tier or r == current_region:
		return false
	var fuel := travel_fuel(r)
	if gold < fuel:
		notice.emit("Not enough gold for fuel (%d)." % fuel)
		return false
	gold -= fuel
	advance_days(travel_time(r))
	current_region = r
	if region_id not in discovered_regions:
		discovered_regions.append(region_id)
	region_changed.emit(r)
	return true


# --- Elements, powers and fusions -----------------------------------------------

## Elements that have an attunement tree, in element order.
func tree_elements() -> Array[int]:
	var out: Array[int] = []
	for id: StringName in powers:
		var e: int = (powers[id] as PowerData).element
		if e not in out:
			out.append(e)
	out.sort()
	return out


## The power at (element, tier), or null.
func power_for(element: int, tier: int) -> PowerData:
	for id: StringName in powers:
		var p: PowerData = powers[id]
		if p.element == element and p.tier == tier:
			return p
	return null


func is_unlocked(id: StringName) -> bool:
	return id in unlocked_powers


## Attuned = the tier 1 power of the element is unlocked.
func attuned(element: int) -> bool:
	var p := power_for(element, 1)
	return p != null and is_unlocked(p.id)


func can_unlock(p: PowerData) -> bool:
	if is_unlocked(p.id):
		return false
	if p.tier == 1:
		return true
	var prev := power_for(p.element, p.tier - 1)
	return prev != null and is_unlocked(prev.id)


## Spend essence on a power. Tiers unlock in order.
func unlock_power(id: StringName) -> bool:
	var p: PowerData = powers.get(id)
	if p == null or not can_unlock(p):
		return false
	if not Inventory.spend_essence(p.element, p.cost):
		notice.emit("Not enough %s essence (%d needed)." % [Element.name_of(p.element), p.cost])
		return false
	unlocked_powers.append(id)
	if p.tier == 1 and active_elements.size() < MAX_ACTIVE:
		active_elements.append(p.element)  # first attunements switch themselves on
	notice.emit("Unlocked %s!" % p.display_name)
	powers_changed.emit()
	return true


## Turn an attuned element on or off. A third element bumps the oldest one.
func set_active(element: int, on: bool) -> bool:
	if on:
		if not attuned(element):
			return false
		if element in active_elements:
			return true
		active_elements.append(element)
		while active_elements.size() > MAX_ACTIVE:
			active_elements.pop_front()
	else:
		active_elements.erase(element)
	powers_changed.emit()
	return true


## Pick the rod's element (Element.NONE clears it). Needs a rod with an
## attunement slot and an attuned element.
func set_rod_element(element: int) -> bool:
	if not rod.element_slot:
		return false
	if element != Element.NONE and not attuned(element):
		return false
	rod_element = element
	powers_changed.emit()
	equipment_changed.emit()
	return true


## The element the rod actually fishes with (NONE without an attunement slot).
func effective_rod_element() -> int:
	return rod_element if rod.element_slot else Element.NONE


func power_active(effect: StringName) -> bool:
	for id in unlocked_powers:
		var p: PowerData = powers[id]
		if p.effect == effect and p.element in active_elements:
			return true
	return false


## The fusion made by the two active elements, or null.
func active_fusion() -> FusionData:
	if active_elements.size() < 2:
		return null
	for f in fusions:
		if f.matches(active_elements[0], active_elements[1]):
			return f
	return null


func fusion_active(effect: StringName) -> bool:
	var f := active_fusion()
	return f != null and f.effect == effect


## Reel progress multiplier against a fish: rod/fish element chart, then powers.
func reel_multiplier(fish: FishData) -> float:
	var m := Element.matchup(effective_rod_element(), fish.element)
	if fish.element == Element.Type.ICE and power_active(&"searing_hook"):
		m *= 1.5
	return m

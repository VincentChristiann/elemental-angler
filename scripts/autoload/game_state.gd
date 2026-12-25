extends Node
## Autoload: gold, day clock, regions, gear, shops, reputation and global signals.

signal gold_changed(gold: int)
signal gems_changed(gems: int)
signal day_changed(day: int)
signal fish_caught(fish: FishData)
signal notice(text: String)
signal shops_changed
signal equipment_changed
signal powers_changed
signal region_changed(region: RegionData)
signal region_discovered(region: RegionData)
## A counter was used: `shop` is your building, or null on the market boat.
signal shop_opened(shop: Node, section: StringName)
signal travel_opened(boat: Node)
signal storehouse_opened(section: int)
signal npc_auction_opened(region_id: StringName)
signal camp_opened
signal kitchen_opened
signal home_opened(place: Node)
signal talk_opened(person: Node)
signal villager_opened(person: Node)
signal story_opened(pages: Array, choices: Array)
signal bell_rang
## Walk into a building: &"shop", &"storehouse" or &"market".
signal interior_requested(kind: StringName, place: Node)
## A sea event needs an answer: the UI shows it and calls resolve_sea_event.
signal sea_event_started(event: SeaEventData)
signal auction_finished(sale: AuctionSale)
signal collection_changed

## Enough for exactly one Shop 1, since shops are how you earn gold.
const STARTING_GOLD := 300
const START_REGION := &"coral_isles"
## Shop 1, 2, 3 (shop 4+ is previous cost x 2.5).
const SHOP_COSTS: Array[int] = [300, 800, 2000]
## Real seconds per in-game day: one real minute is one in-game hour (Addendum 1).
const DAY_LENGTH := 1440.0
const TOW_COST_PER_UNIT := 2   # coins per missing fuel unit when you run dry
const TOW_TIME_MULT := 1.5
const SEA_EVENT_SKIP_FEE := 25
const BOAT_UPGRADES := {
	&"speed": {"name": "Engine", "per_level": "+15% speed"},
	&"hull": {"name": "Fuel tank", "per_level": "+25% fuel capacity"},
	&"cargo": {"name": "Cargo hold", "per_level": "+3 cargo slots"},
	&"tanks": {"name": "Fish tanks", "per_level": "+2 fish slots"},
}
const BOAT_UPGRADE_COSTS := [600, 2400, 9600]
## Elements that can be active (and so power you up) at the same time.
const MAX_ACTIVE := 2

var gold := STARTING_GOLD:
	set(v):
		gold = v
		gold_changed.emit(gold)
## Gems: slow convenience currency (about 5 an hour), never sold for real money.
var gems := 0:
	set(v):
		gems = maxi(0, v)
		gems_changed.emit(gems)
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
var sea_events: Array[SeaEventData] = []
var baits: Array[BaitData] = []
## Crafting materials in the hold: id -> count (see Crafting). Each stack uses a cargo slot.
var materials: Dictionary = {}
var current_region: RegionData
var rod: RodData
## You always have a boat: the Rowboat until you buy the Skiff.
var boat: BoatData
var fuel := 20
## Boat upgrade levels (0-3): speed, hull, cargo, tanks.
var boat_upgrades: Dictionary = {}
## Tests turn this off so trips never stop on an event.
var sea_events_enabled := true
var pending_event: SeaEventData
var _pending_dest: StringName = &""
var _pending_extra_days := 0.0
var _pending_extra_fuel := 0

var powers: Dictionary = {}  # StringName -> PowerData
var fusions: Array[FusionData] = []
var unlocked_powers: Array[StringName] = []
## Up to MAX_ACTIVE elements whose unlocked powers are in effect (oldest first).
var active_elements: Array[int] = []
## Elements loaded into the rod's attunement slots (Elemental rod: 1, Relic and Prism: 2).
var rod_elements: Array[int] = []
## Element in the first slot (Element.NONE when empty); kept for convenience.
var rod_element: int:
	get:
		return rod_elements[0] if not rod_elements.is_empty() else Element.NONE
	set(v):
		rod_elements.clear()
		if v != Element.NONE:
			rod_elements.append(v)
## Rods you own (rank + style). Style only matters from Rank 2 up.
var owned_rods: Array[Dictionary] = []
## Variant of the fish being landed right now (read by Inventory when fish_caught fires).
var next_variant: StringName = &"standard"
var next_extra_element := -1
## Species id -> variant ids you have sold. A species with all 8 completes its page.
var collection: Dictionary = {}
## Gear that clears spot debuffs: id -> true once bought.
var gear: Dictionary = {}
## Crafted essence crystals: element -> count. Owning one lets any rank 4+ rod load that element.
var crystals: Dictionary = {}
## Crafted rod parts: rod key -> {line, reel, luck} counts (max 3 parts per rod, +5% each).
var rod_parts: Dictionary = {}
## Bait in the boat hold: id -> count (stacks up to 99; each stack uses one cargo slot).
var bait: Dictionary = {}
## Bait attached to the next cast ("" = none).
var attached_bait: StringName = &""
## Crafted lures: reusable bait with 20 casts, each {"bait": id, "casts": n}.
var lures: Array[Dictionary] = []
var attached_lure := -1
## The created character (see Character); empty until creation is done.
var character: Dictionary = {}
## Today's doings with the townsfolk (see Town); read through town_today().
var town: Dictionary = {}
## Food and sleep (see Needs), and how much each islander likes you.
var energy := 100.0
var meal_bonus: StringName = &""
var meal_until := 0.0
var friends: Dictionary = {}
## The named people and the Tide Bells (see Story).
var story: Dictionary = {}
## Your houses and lodges ("region:plot" -> state, see Housing) and ruins searched.
var homes: Dictionary = {}
var ruins_found: Array[String] = []
## Spot ids you have fished at least once.
var visited_spots: Dictionary = {}
## Species ids you have caught at least once (first catches pay Gems).
var species_caught: Dictionary = {}
## Species id -> how many you have landed (counted since the storehouse was added).
var catch_counts: Dictionary = {}
## Species whose aquarium-book entry is unlocked (you kept one for a day) and
## regions whose page reward was paid.
var aquarium_unlocked: Dictionary = {}
var aquarium_rewarded: Array[StringName] = []
var rod_family: StringName = &"balanced"
## Day of the last Rift Step (it works once per in-game day).
var rift_step_day := -1
## Onboarding progress: index of the current tip, or -1 when finished/hidden.
var tutorial_step := 0
## First-use tips already shown (ids), so each pops up once per save.
var tips_seen: Array[String] = []
## 0 Relaxed, 1 Standard, 2 Hard. Hard cannot be lowered once chosen.
var difficulty := 1
const DIFFICULTY_NAMES: Array[String] = ["Relaxed", "Standard", "Hard"]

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
	for bt in ResLoader.load_dir("res://data/baits"):
		baits.append(bt as BaitData)
	for b in ResLoader.load_dir("res://data/boats"):
		boats.append(b as BoatData)
	boats.sort_custom(func(a: BoatData, b: BoatData) -> bool: return a.tier < b.tier)
	for e in ResLoader.load_dir("res://data/sea_events"):
		sea_events.append(e as SeaEventData)
	sea_events.sort_custom(func(a: SeaEventData, b: SeaEventData) -> bool: return String(a.id) < String(b.id))
	for p in ResLoader.load_dir("res://data/powers"):
		powers[(p as PowerData).id] = p
	for f in ResLoader.load_dir("res://data/fusions"):
		fusions.append(f as FusionData)
	reset()


## Back to a brand-new game.
## Who was robbed, what was sold and where you are barred, wiped each day.
func town_today() -> Dictionary:
	if int(town.get("day", -1)) != day:
		town = {"day": day, "robbed": [], "sold": [], "banned": []}
	return town


func reset() -> void:
	town = {}
	energy = 100.0
	meal_bonus = &""
	meal_until = 0.0
	friends = {}
	story = {}
	homes = {}
	ruins_found = []
	gems = 0
	gold = STARTING_GOLD
	day = 1
	time_of_day = 0.35
	discovered_regions = [START_REGION]
	owned_shops = []
	shop_states.clear()
	reputation = 0.0
	var pg := get_node_or_null("/root/Progress")
	if pg != null:
		pg.reset()
	var cr := get_node_or_null("/root/Crafting")
	if cr != null:
		cr.reset()
	var qs := get_node_or_null("/root/Quests")
	if qs != null:
		qs.reset()
	modal_open = false
	demand = {}
	current_region = regions[START_REGION]
	rod = rods[0]
	var mk := get_node_or_null("/root/Market")
	if mk != null:
		mk.reset()
	boat = boats[0]
	boat_upgrades = {}
	fuel = fuel_capacity()
	pending_event = null
	unlocked_powers = []
	active_elements = []
	rod_elements.clear()
	owned_rods = [{"tier": 0, "family": &"balanced"}]
	rod_family = &"balanced"
	collection.clear()
	bait.clear()
	materials.clear()
	attached_bait = &""
	lures.clear()
	attached_lure = -1
	character = {}
	gear.clear()
	crystals.clear()
	rod_parts.clear()
	visited_spots.clear()
	species_caught.clear()
	catch_counts.clear()
	aquarium_unlocked.clear()
	aquarium_rewarded.clear()
	next_variant = &"standard"
	next_extra_element = -1
	rift_step_day = -1
	tutorial_step = 0
	tips_seen = []
	difficulty = 1
	shops_changed.emit()
	equipment_changed.emit()
	powers_changed.emit()


func _process(delta: float) -> void:
	if modal_open:
		return
	advance_days(delta / DAY_LENGTH)


## Moves the clock forward; every midnight crossed re-rolls demand and ages fish.
func advance_days(days: float) -> void:
	energy = maxf(0.0, energy - days * 24.0 * Needs.PER_HOUR)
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


## Regional demand (0.7 to 1.5), including any running event there.
func demand_for(region_id: StringName) -> float:
	var d := float(demand.get(region_id, 1.0)) * difficulty_price_mult()
	var sn := get_node_or_null("/root/Seasons")
	if sn != null:
		d *= sn.demand_mult()
	var ws := get_node_or_null("/root/WorldState")
	if ws != null:
		d *= ws.event_demand_mult(region_id)
	return d


## The drifting base demand without events.
func base_demand_for(region_id: StringName) -> float:
	return float(demand.get(region_id, 1.0))


func _roll_demand() -> void:
	for id in discovered_regions:
		demand[id] = clampf(base_demand_for(id) + randf_range(-0.2, 0.2), 0.7, 1.5)


## Hook window added by the rod, Static Snap and the Plasma Line fusion.
func hook_window_bonus() -> float:
	var b := rod.hook_bonus
	if power_active(&"static_snap"):
		b += 0.3
	if origin() == &"diver":
		b += 0.1
	if fusion_active(&"plasma_line"):
		b += 0.15
	return b + Progress.hook_bonus()


## Multiplier on tension spikes (heat pulses): Frost Line -30%, Plasma Line -50%.
func spike_mult() -> float:
	var m := 1.0
	if power_active(&"frost_line"):
		m *= 0.7
	if fusion_active(&"plasma_line"):
		m *= 0.5
	return m


func carry_capacity() -> int:
	return (boat.fish_slots if boat != null else 5) + 2 * boat_upgrade(&"tanks")


# --- Shops -------------------------------------------------------------------

const SHOP_SLOTS := 4
const SECOND_SHOP_MULT := 1.5
const GEM_SHOP_COSTS := [150, 300]
## Region id -> Array of ShopState for the shops built there (see owned_shops for the id list).
var shop_states: Dictionary = {}


## Regions that have at least one shop, counted once each.
func regions_with_shops() -> int:
	var seen := {}
	for id in owned_shops:
		seen[id] = true
	return seen.size()


## Fish Coin price ladder for the first shop in a new region.
func next_shop_cost() -> int:
	var n := regions_with_shops()
	if n < SHOP_COSTS.size():
		return SHOP_COSTS[n]
	return roundi(SHOP_COSTS[-1] * pow(2.5, n - SHOP_COSTS.size() + 1))


func shop_count(region_id: StringName) -> int:
	return owned_shops.count(region_id)


func has_shop(region_id: StringName, slot := 0) -> bool:
	return shop_count(region_id) > slot


## The state of a built shop, created on demand for shops added by older saves or tests.
func shop_state(region_id: StringName, slot := 0) -> ShopState:
	if not has_shop(region_id, slot):
		return null
	var list: Array = shop_states.get(region_id, [])
	for st: ShopState in list:
		if st.slot == slot:
			return st
	var st := ShopState.new(region_id, slot)
	list.append(st)
	shop_states[region_id] = list
	return st


func all_shop_states() -> Array[ShopState]:
	var out: Array[ShopState] = []
	for rid in shop_states:
		for st: ShopState in shop_states[rid]:
			if has_shop(rid, st.slot):
				out.append(st)
	return out


## {"coins": n, "gems": n} for the shop on a plot (slot 0-3).
func shop_price(region_id: StringName, slot: int) -> Dictionary:
	match slot:
		0:
			return {"coins": next_shop_cost(), "gems": 0}
		1:
			var first := shop_state(region_id, 0)
			return {"coins": roundi(float(first.paid if first != null and first.paid > 0 else next_shop_cost()) * SECOND_SHOP_MULT), "gems": 0}
	return {"coins": 0, "gems": int(GEM_SHOP_COSTS[clampi(slot - 2, 0, 1)])}


func shop_price_text(region_id: StringName, slot: int) -> String:
	var p := shop_price(region_id, slot)
	return "%d Gems" % p["gems"] if p["gems"] > 0 else "%d Fish Coins" % p["coins"]


func buy_shop(region_id: StringName, slot := 0) -> bool:
	if slot < 0 or slot >= SHOP_SLOTS or has_shop(region_id, slot):
		return false
	if slot > 0 and not has_shop(region_id, slot - 1):
		notice.emit("Build the earlier shop in this region first.")
		return false
	var price := shop_price(region_id, slot)
	if gold < int(price["coins"]) or gems < int(price["gems"]):
		notice.emit("You need %s to build this shop." % shop_price_text(region_id, slot))
		return false
	gold -= int(price["coins"])
	gems -= int(price["gems"])
	owned_shops.append(region_id)
	var st := shop_state(region_id, slot)
	st.paid = int(price["coins"])
	shops_changed.emit()
	notice.emit("Shop built! Press [F] at its door to go in.")
	return true


## Tank level 2-3 for Fish Coins; level 4 for Fish Coins or Gems.
func upgrade_tank(st: ShopState, with_gems := false) -> bool:
	if st.tank_level >= ShopState.TANK_SLOTS.size():
		return false
	var next := st.tank_level + 1
	if with_gems:
		if next != 4 or gems < ShopState.TANK_GEMS_LEVEL4:
			return false
		gems -= ShopState.TANK_GEMS_LEVEL4
	else:
		var cost := upgrade_cost(st, int(ShopState.TANK_COINS[next - 1]))
		if gold < cost:
			return false
		gold -= cost
	st.tank_level = next
	shops_changed.emit()
	return true


## Gems buy extra slots on top of tank level 4, up to 10 more.
func buy_bonus_slot(st: ShopState) -> bool:
	if st.tank_level < ShopState.TANK_SLOTS.size() or st.bonus_slots >= ShopState.MAX_BONUS_SLOTS or gems < ShopState.BONUS_SLOT_GEMS:
		return false
	gems -= ShopState.BONUS_SLOT_GEMS
	st.bonus_slots += 1
	shops_changed.emit()
	return true


## Building upgrade: more tank slots, bidder slots and vault space.
## A shop upgrade price after the regional reputation discount (Trusted: 10% off).
func upgrade_cost(st: ShopState, base: int) -> int:
	return roundi(float(base) * (1.0 - Progress.upgrade_discount(st.region_id)))


func upgrade_building(st: ShopState) -> bool:
	var cost := st.next_building_cost()
	if cost >= 0:
		cost = upgrade_cost(st, cost)
	if cost < 0 or gold < cost:
		return false
	gold -= cost
	st.building_level += 1
	shops_changed.emit()
	return true


# --- Gear --------------------------------------------------------------------

## Rod families (Addendum 1): Balanced as listed, Heavy +20% line / -10% reel,
## Light -15% line / +20% reel. Rank 1 only comes Balanced.
const FAMILIES := {
	&"balanced": {"name": "Balanced", "line": 1.0, "reel": 1.0},
	&"heavy": {"name": "Heavy", "line": 1.2, "reel": 0.9},
	&"light": {"name": "Light", "line": 0.85, "reel": 1.2},
}


func _family_mod(key: String) -> float:
	return float((FAMILIES.get(rod_family, FAMILIES[&"balanced"]) as Dictionary)[key])


## Line strength / reel speed / luck of the equipped rod, with its family.
func rod_key() -> String:
	return "%d_%s" % [rod.tier, rod_family]


func _part_mult(stat: String) -> float:
	return 1.0 + Crafting.PART_BONUS * float((rod_parts.get(rod_key(), {}) as Dictionary).get(stat, 0))


func line_strength() -> float:
	return rod.line_strength * _family_mod("line") * _part_mult("line")


func reel_speed() -> float:
	var snow := 0.9 if WorldState.weather == &"snow" else 1.0  # snow slows the reel 10%
	return rod.reel_speed * _family_mod("reel") * _part_mult("reel") * snow


func luck() -> float:
	return rod.luck * _part_mult("luck")


func rod_for_tier(tier: int) -> RodData:
	for r in rods:
		if r.tier == tier:
			return r
	return null


func highest_owned_rod_tier() -> int:
	var t := rod.tier
	for o in owned_rods:
		t = maxi(t, int(o["tier"]))
	return t


func owns_rod(tier: int, family: StringName) -> bool:
	for o in owned_rods:
		if int(o["tier"]) == tier and o["family"] == family:
			return true
	return false


## The next rank up (null when you own the last one that is sold).
func next_rod() -> RodData:
	var r := rod_for_tier(highest_owned_rod_tier() + 1)
	return r if r != null and r.sold else null


## Buy a rod of any rank up to the next one, in any style you don't own yet.
func buy_rod(tier: int, family: StringName) -> bool:
	var r := rod_for_tier(tier)
	if r == null or not r.sold or tier > highest_owned_rod_tier() + 1 or not FAMILIES.has(family):
		return false
	if tier == 0 and family != &"balanced":
		return false
	if owns_rod(tier, family):
		return false
	if gold < r.cost:
		notice.emit("You need %d Fish Coins for the %s." % [r.cost, r.display_name])
		return false
	gold -= r.cost
	owned_rods.append({"tier": tier, "family": family})
	equip_rod(tier, family)
	notice.emit("You bought the %s (%s)!" % [r.display_name, FAMILIES[family]["name"]])
	return true


func equip_rod(tier: int, family: StringName) -> bool:
	if not owns_rod(tier, family):
		return false
	rod = rod_for_tier(tier)
	rod_family = family
	while rod_elements.size() > rod.element_slots:
		rod_elements.pop_back()
	equipment_changed.emit()
	powers_changed.emit()
	return true


## Quest rewards and the like: add a rod without paying.
func grant_rod(tier: int, family: StringName = &"balanced") -> void:
	if not owns_rod(tier, family):
		owned_rods.append({"tier": tier, "family": family})
	equip_rod(tier, family)


func next_boat() -> BoatData:
	var want := (boat.tier + 1) if boat != null else 1
	for b in boats:
		if b.tier == want:
			return b
	return null


func buy_next_rod() -> bool:
	var r := next_rod()
	return r != null and buy_rod(r.tier, &"balanced")


func buy_next_boat() -> bool:
	var b := next_boat()
	if b == null:
		return false
	if gold < b.cost:
		notice.emit("You need %d Fish Coins for the %s." % [b.cost, b.display_name])
		return false
	gold -= b.cost
	boat = b
	boat_upgrades = {}
	fuel = fuel_capacity()
	if b.tier == 1:
		discover_region(&"ember_coast")  # the Skiff comes with a chart of the nearest coast
	equipment_changed.emit()
	notice.emit("You bought the %s! Find it at the end of the dock." % b.display_name)
	return true


# --- Boat upgrades and fuel ----------------------------------------------------

func boat_upgrade(kind: StringName) -> int:
	return int(boat_upgrades.get(kind, 0))


func boat_speed() -> float:
	var storm := 0.8 if WorldState.weather == &"storm" else 1.0  # storms slow the boat 20%
	return (boat.speed if boat != null else 1.0) * (1.0 + 0.15 * boat_upgrade(&"speed")) * Progress.speed_mult() * storm


func fuel_capacity() -> int:
	var base := boat.fuel_capacity if boat != null else 20
	return roundi(base * (1.0 + 0.25 * boat_upgrade(&"hull")))


func boat_upgrade_cost(kind: StringName) -> int:
	var lv := boat_upgrade(kind)
	return -1 if lv >= BOAT_UPGRADE_COSTS.size() else int(BOAT_UPGRADE_COSTS[lv])


func buy_boat_upgrade(kind: StringName) -> bool:
	var c := boat_upgrade_cost(kind)
	if c < 0 or gold < c:
		return false
	gold -= c
	boat_upgrades[kind] = boat_upgrade(kind) + 1
	equipment_changed.emit()
	notice.emit("%s upgraded to level %d." % [BOAT_UPGRADES[kind]["name"], boat_upgrade(kind)])
	return true


## Buy fuel at the dock (1 coin per unit); amount -1 = fill the tank. Returns units bought.
func buy_fuel(amount := -1) -> int:
	var want := fuel_capacity() - fuel if amount < 0 else mini(amount, fuel_capacity() - fuel)
	want = mini(want, gold)
	if want <= 0:
		return 0
	gold -= want
	fuel += want
	equipment_changed.emit()
	return want


# --- Travel ------------------------------------------------------------------

func boat_tier() -> int:
	return boat.tier if boat != null else 0


## Mark a region as found (fog of war lifts on the world map and boat menu).
func discover_region(region_id: StringName) -> bool:
	if region_id in discovered_regions or not regions.has(region_id):
		return false
	discovered_regions.append(region_id)
	region_discovered.emit(regions[region_id])
	return true


func undiscovered_regions() -> Array[RegionData]:
	var out: Array[RegionData] = []
	for id: StringName in regions:
		if id not in discovered_regions:
			out.append(regions[id])
	return out


## Why you can't sail to `r` yet ("" = you can). Checks boat, rod, power and
## how much of the map you have discovered.
func region_lock_reason(r: RegionData) -> String:
	var tier := boat.tier if boat != null else 0
	if tier < r.unlock_boat_tier:
		var b: BoatData = null
		for x in boats:
			if x.tier == r.unlock_boat_tier:
				b = x
		return "Needs the %s" % (b.display_name if b != null else "a better boat")
	if rod.tier < r.required_rod_tier:
		var need: RodData = null
		for x in rods:
			if x.tier == r.required_rod_tier:
				need = x
		return "Needs the %s" % (need.display_name if need != null else "a better rod")
	if r.required_power != &"" and not is_unlocked(r.required_power):
		var pw: PowerData = powers.get(r.required_power)
		return "Needs the %s power" % (pw.display_name if pw != null else String(r.required_power))
	if discovered_regions.size() < r.required_discovered:
		return "Discover %d regions first (%d found)" % [r.required_discovered, discovered_regions.size()]
	return ""


## Discovered regions other than the current one, nearest first.
func destinations() -> Array[RegionData]:
	var out: Array[RegionData] = []
	for id in discovered_regions:
		var r: RegionData = regions[id]
		if r != current_region:
			out.append(r)
	out.sort_custom(func(a: RegionData, b: RegionData) -> bool: return a.travel_fuel < b.travel_fuel)
	return out


## Surge Dash: a hop to a region where you already own a shop.
func _dashing_to(r: RegionData) -> bool:
	return power_active(&"surge_dash") and r.id in owned_shops


## Rift Step (Void): once per in-game day, teleport to any region you own a shop in.
func rift_step_ready(r: RegionData) -> bool:
	return power_active(&"rift_step") and r.id in owned_shops and rift_step_day != day


func travel_fuel(r: RegionData) -> int:
	if _dashing_to(r) or rift_step_ready(r):
		return 0
	var f := roundi(r.travel_fuel * 0.75) if power_active(&"anchor_haul") else r.travel_fuel
	return roundi(float(f) * Progress.fuel_mult())


## In-game days a trip takes (Current Rider: 30% faster; Surge Dash: a hop).
func travel_time(r: RegionData) -> float:
	if rift_step_ready(r):
		return 0.02
	if _dashing_to(r):
		return 0.1
	var t := r.travel_days / boat_speed()
	return t / 1.3 if power_active(&"current_rider") else t


## Starts a trip. Spends fuel (running dry means a costly tow and a slower trip).
## One sea event may interrupt it: with no UI listening it resolves by itself.
func travel_to(region_id: StringName) -> bool:
	var r: RegionData = regions.get(region_id)
	if r == null or boat == null or r == current_region or region_lock_reason(r) != "":
		return false
	if r.id not in discovered_regions or pending_event != null:
		return false
	_pending_dest = region_id
	_pending_extra_days = 0.0
	_pending_extra_fuel = 0
	var ev := _roll_sea_event(r)
	if ev != null:
		pending_event = ev
		if sea_event_started.get_connections().is_empty():
			resolve_sea_event(0)
		else:
			sea_event_started.emit(ev)
		return true
	_finish_trip()
	return true


func _roll_sea_event(dest: RegionData) -> SeaEventData:
	if not sea_events_enabled or rift_step_ready(dest) or _dashing_to(dest):
		return null
	var roll := randf()
	var acc := 0.0
	for e in sea_events:
		var c := e.chance
		if e.id in [&"storm", &"pirates", &"fog", &"rival"]:
			c *= Progress.bad_event_mult()
		if WorldState.weather in e.weather:
			c *= 2.0
		if dest.id in e.regions or current_region.id in e.regions:
			c *= 2.0
		acc += c
		if roll < acc:
			return e
	return null


## Answer the pending event: 0 = option A, 1 = option B, 2 = skip (costs a fee).
func resolve_sea_event(option: int) -> void:
	var e := pending_event
	if e == null:
		return
	pending_event = null
	if option == 2:
		var fee := mini(SEA_EVENT_SKIP_FEE, gold)
		gold -= fee
		notice.emit("You steer clear of the %s (%d coins)." % [e.display_name.to_lower(), fee])
	else:
		notice.emit(_apply_sea_event(e.id, option))
	_finish_trip()


func _apply_sea_event(id: StringName, option: int) -> String:
	match id:
		&"storm":
			if option == 0:
				_pending_extra_days += 0.5
				return "You ride out the squall. It costs half a day."
			_pending_extra_fuel += ceili(travel_fuel(regions[_pending_dest]) * 0.3)
			return "You go around the storm, burning extra fuel."
		&"pirates":
			if option == 0:
				var toll := maxi(20, ceili(gold * 0.05)) if gold > 0 else 0
				toll = mini(toll, gold)
				gold -= toll
				return "You pay the pirates %d coins." % toll
			_pending_extra_fuel += ceili(travel_fuel(regions[_pending_dest]) * 0.5)
			return "You outrun the pirates, burning extra fuel."
		&"crate":
			if option == 1:
				return "You leave the crate."
			var roll := randf()
			if randf() < 0.12 and Crafting.add_material(&"pearl", 1) > 0:
				return "The crate holds a pearl!"
			if roll < 0.35:
				var c := randi_range(30, 120)
				gold += c
				return "The crate holds %d coins!" % c
			if roll < 0.6 and add_bait(&"shrimp", 3):
				return "The crate holds 3 shrimp bait."
			if Crafting.add_material(&"driftwood", 2) > 0:
				Crafting.add_material(&"rope", 1)
				return "The crate holds driftwood and rope."
			return "The crate is empty."
		&"fish_run":
			if option == 1:
				return "You keep sailing."
			var pool := FishDatabase.for_region(current_region.id, Rarity.Type.UNCOMMON)
			if pool.is_empty() or not Inventory.can_carry_more():
				return "The fish run passes. You have no room for a catch."
			var f: FishData = pool[randi() % pool.size()]
			fish_caught.emit(f)
			return "You haul in a %s from the run!" % f.display_name
		&"fog":
			if option == 0:
				_pending_extra_days += 0.25
				return "You wait out the fog (a quarter day)."
			_pending_extra_fuel += ceili(travel_fuel(regions[_pending_dest]) * 0.2)
			return "You feel your way through the fog, burning extra fuel."
		&"rival":
			if option == 1:
				return "You wave the rival past."
			_pending_extra_fuel += ceili(travel_fuel(regions[_pending_dest]) * 0.2)
			if randf() < 0.6:
				var prize := randi_range(60, 200)
				gold += prize
				return "You win the race and a %d coin purse!" % prize
			return "You lose the race."
	return ""


func _finish_trip() -> void:
	var r: RegionData = regions[_pending_dest]
	var need := travel_fuel(r) + _pending_extra_fuel
	var days := travel_time(r) + _pending_extra_days
	if fuel >= need:
		fuel -= need
	else:
		var missing := need - fuel
		var fee := mini(missing * TOW_COST_PER_UNIT, gold)
		fuel = 0
		gold -= fee
		days *= TOW_TIME_MULT
		notice.emit("Out of fuel! You are towed in for %d coins." % fee)
	if rift_step_ready(r):
		rift_step_day = day
	advance_days(days)
	current_region = r
	if r.id not in discovered_regions:
		discovered_regions.append(r.id)
	region_changed.emit(r)


## True while region_changed is for rowing across the sea (no fade, no dock).
var sailing := false


## Rowing from one island's waters into the next.
func sail_across(r: RegionData) -> void:
	var new := r.id not in discovered_regions
	sailing = true
	current_region = r
	discover_region(r.id)
	region_changed.emit(r)
	sailing = false
	notice.emit("Land ho! You discovered %s." % r.display_name if new else "Entering the waters of %s." % r.display_name)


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
	var pay := p.cost_element_type()
	if not Inventory.spend_essence(pay, p.cost):
		notice.emit("Not enough %s essence (%d needed)." % [Element.name_of(pay), p.cost])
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


## An element can go in a rod slot when you are attuned to it, or own a crystal of it (rank 4+ rods).
func can_load_element(element: int) -> bool:
	return attuned(element) or (int(crystals.get(element, 0)) > 0 and rod.rank() >= 4)


## Load or unload one element from the rod's slots (the UI's Rod checkbox).
func set_rod_slot(element: int, on: bool) -> bool:
	if rod.element_slots <= 0 or (on and not can_load_element(element)):
		return false
	if on:
		if element in rod_elements:
			return true
		rod_elements.append(element)
		while rod_elements.size() > rod.element_slots:
			rod_elements.pop_front()  # a full rod swaps out its oldest element
	else:
		rod_elements.erase(element)
	powers_changed.emit()
	equipment_changed.emit()
	return true


## The elements the rod actually fishes with (empty without an attunement slot).
func effective_rod_elements() -> Array[int]:
	var out: Array[int] = []
	if rod.element_slots > 0:
		for e in rod_elements:
			if out.size() < rod.element_slots:
				out.append(e)
	return out


## The first slot's element (NONE without one).
func effective_rod_element() -> int:
	var l := effective_rod_elements()
	return l[0] if not l.is_empty() else Element.NONE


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
	var m := 0.0
	var rod_els := effective_rod_elements()
	if rod_els.is_empty():
		rod_els = [Element.NONE]
	for e in fish.elements():
		for r in rod_els:
			m += Element.matchup(r, e)
	m /= float(fish.elements().size() * rod_els.size())  # averages dual fish and two-slot rods
	if fish.has_element(Element.Type.ICE) and power_active(&"searing_hook"):
		m *= 1.5
	return m


# --- Collection pages ---------------------------------------------------------

const FIRST_CATCH_GEMS := [1, 1, 2, 3, 5, 10]
const COLLECTION_PAGE_GEMS := 10
const COLLECTION_PRICE_BONUS := 0.01


## +1% sale price on a species once every variant of it has been sold.
func collection_bonus(species_id: StringName) -> float:
	return COLLECTION_PRICE_BONUS if collection_complete(species_id) else 0.0


func collection_complete(species_id: StringName) -> bool:
	var sold: Array = collection.get(species_id, [])
	return sold.size() >= FishDatabase.variants.size()


func collection_progress(species_id: StringName) -> int:
	return (collection.get(species_id, []) as Array).size()


## Called when a catch lands: a species' first catch pays Gems.
func note_catch(fish: FishData) -> void:
	catch_counts[fish.id] = int(catch_counts.get(fish.id, 0)) + 1
	if species_caught.has(fish.id):
		return
	species_caught[fish.id] = true
	var gems_won: int = FIRST_CATCH_GEMS[clampi(fish.rarity, 0, FIRST_CATCH_GEMS.size() - 1)]
	gems += gems_won
	notice.emit("New species: %s! +%d Gems" % [fish.display_name, gems_won])


## Called when a fish is sold: files its variant on the species' collection page.
func note_sale(rec: CatchRecord) -> void:
	var sold: Array = collection.get(rec.fish.id, [])
	if rec.variant in sold:
		return
	sold.append(rec.variant)
	collection[rec.fish.id] = sold
	collection_changed.emit()
	if collection_complete(rec.fish.id):
		gems += COLLECTION_PAGE_GEMS
		notice.emit("%s collection complete! +1%% sale price, +%d Gems" % [rec.fish.display_name, COLLECTION_PAGE_GEMS])


# --- Aquarium book and fish care ---------------------------------------------------

const AQUARIUM_REGION_GEMS := 15


## Called once a day: a species kept alive for a whole day joins the aquarium book.
func aquarium_day_tick(kept: Array[FishData]) -> void:
	var changed := false
	for f in kept:
		if not aquarium_unlocked.has(f.id):
			aquarium_unlocked[f.id] = true
			changed = true
			notice.emit("Aquarium book: %s added." % f.display_name)
	if not changed:
		return
	for id: StringName in regions:
		if id in aquarium_rewarded:
			continue
		var all := FishDatabase.for_region(id, Rarity.Type.MYTHIC)
		var done := not all.is_empty()
		for f in all:
			if not aquarium_unlocked.has(f.id):
				done = false
		if done:
			aquarium_rewarded.append(id)
			gems += AQUARIUM_REGION_GEMS
			add_bait(&"rare_bait", 1)
			notice.emit("Aquarium page complete: %s! +%d Gems and a Rare Bait." % [regions[id].display_name, AQUARIUM_REGION_GEMS])
	collection_changed.emit()


func aquarium_progress(region_id: StringName) -> Vector2i:
	var all := FishDatabase.for_region(region_id, Rarity.Type.MYTHIC)
	var n := 0
	for f in all:
		if aquarium_unlocked.has(f.id):
			n += 1
	return Vector2i(n, all.size())


## Extra freshness lost per day everywhere (a heatwave adds 1%).
func extra_decay() -> float:
	var ws := get_node_or_null("/root/WorldState")
	var d := 0.01 if ws != null and ws.weather == &"heat" else 0.0
	return d + (0.02 if difficulty == 2 else 0.0)  # Hard: fish go stale faster


## Relaxed and Hard change the reel mini-game, freshness and prices.
func set_difficulty(i: int) -> bool:
	if i < 0 or i > 2 or (difficulty == 2 and i < 2):
		return false
	difficulty = i
	return true


func difficulty_zone_mult() -> float:
	return [1.3, 1.0, 0.8][difficulty]


## Progress lost per second outside the safe zone (Relaxed: slower decay).
func difficulty_drain_mult() -> float:
	return [0.6, 1.0, 1.25][difficulty]


func difficulty_price_mult() -> float:
	return 1.15 if difficulty == 2 else 1.0


## Tank upgrade: aerated -> temperature-controlled -> element (pick the element).
func upgrade_tank_type(st: ShopState, element := -1) -> bool:
	var next := st.tank_type + 1
	if next >= FishCare.TANK_COSTS.size() or gold < upgrade_cost(st, FishCare.TANK_COSTS[next]):
		return false
	if next == 3 and (element < 0 or element >= Element.NAMES.size()):
		return false
	gold -= upgrade_cost(st, FishCare.TANK_COSTS[next])
	st.tank_type = next
	if next == 3:
		st.tank_element = element
	shops_changed.emit()
	notice.emit("%s installed." % FishCare.TANK_NAMES[next])
	return true


## Feed every fish in a tank (2 coins each) unless already fed today: restores 2% and
## stops stress loss for the day. Returns coins spent.
func feed_tank(key: String) -> int:
	var spent := 0
	for r in Inventory.records_in(key):
		if r.fed_day == day or r.cooked or gold < FishCare.FEED_COST:
			continue
		gold -= FishCare.FEED_COST
		spent += FishCare.FEED_COST
		r.fed_day = day
		r.loss = maxf(0.0, r.loss - FishCare.FEED_RESTORE)
	if spent > 0:
		Inventory.tanks_changed.emit()
	return spent


## Fish food for the auctioneer to use (1 unit feeds one fish for a day).
func buy_food(st: ShopState, units: int) -> bool:
	var cost := units * FishCare.FEED_COST
	if gold < cost:
		return false
	gold -= cost
	st.food += units
	return true


# --- Spot debuffs and gear ---------------------------------------------------

const GEAR := {
	&"cooling_charm": {"name": "Cooling Charm", "cost": 300, "counters": "Scorching heat"},
	&"warm_coat": {"name": "Warm Coat", "cost": 300, "counters": "Frostbite"},
	&"lantern": {"name": "Lantern", "cost": 250, "counters": "Thick fog"},
	&"heavy_sinker": {"name": "Heavy Sinker", "cost": 200, "counters": "Heavy current"},
	&"mask": {"name": "Respirator Mask", "cost": 350, "counters": "Toxic air"},
	&"grounding_charm": {"name": "Grounding Charm", "cost": 400, "counters": "Static field"},
	&"glow_lure": {"name": "Glow Lure", "cost": 250, "counters": "Dark water"},
}


func buy_gear(id: StringName) -> bool:
	if gear.has(id) or not GEAR.has(id) or gold < int(GEAR[id]["cost"]):
		return false
	gold -= int(GEAR[id]["cost"])
	gear[id] = true
	equipment_changed.emit()
	notice.emit("Bought the %s." % GEAR[id]["name"])
	return true


## True when the right gear or an active, attuned element power clears the debuff.
func debuff_countered(debuff_id: StringName) -> bool:
	var d := SpotDatabase.get_debuff(debuff_id)
	if d == null:
		return true
	for g in d.counter_gear:
		if gear.has(g):
			return true
	return d.counter_element >= 0 and d.counter_element in active_elements and attuned(d.counter_element)


# --- Character -----------------------------------------------------------------

func has_character() -> bool:
	return not character.is_empty()


## The origin id (&"" before creation): dockhand, merchant, diver, storm_chaser or scholar.
func origin() -> StringName:
	return StringName(str(character.get("origin", "")))


func player_name() -> String:
	return str(character.get("name", "Angler"))


## Applies a finished character: look, name, origin bonus and the free tier 1 element.
func apply_character(c: Dictionary) -> void:
	character = Character.sanitize(c)
	if origin() == &"merchant":
		gold += 100
	var el: int = character["element"]
	var p := power_for(el, 1)
	if p != null and not is_unlocked(p.id):
		unlocked_powers.append(p.id)  # a free first attunement
		if active_elements.size() < MAX_ACTIVE and el not in active_elements:
			active_elements.append(el)
	powers_changed.emit()
	equipment_changed.emit()


# --- Bait, lures and the boat hold ---------------------------------------------

const LURE_CASTS := 20
const LURE_STRENGTH := 0.5  # a lure is a smaller, permanent version of the bait effect


func bait_data(id: StringName) -> BaitData:
	for b in baits:
		if b.id == id:
			return b
	return null


## Cargo slots the boat hold offers (bait stacks, lures and crafting materials share it).
func cargo_capacity() -> int:
	return (boat.cargo_slots if boat != null else 5) + 3 * boat_upgrade(&"cargo")


func cargo_used() -> int:
	var n := lures.size()
	for id in bait:
		if int(bait[id]) > 0:
			n += 1
	for id in materials:
		if int(materials[id]) > 0:
			n += 1
	return n


func cargo_free() -> int:
	return cargo_capacity() - cargo_used()


func bait_count(id: StringName) -> int:
	return int(bait.get(id, 0))


## Buys `n` of a bait: Fish Coins or Gems, stack limit 99, and a free cargo slot for a new stack.
## Rare bait is only sold on the winter Frost fair day.
func bait_for_sale(id: StringName) -> bool:
	return id != &"rare_bait" or Seasons.frost_fair()


func buy_bait(id: StringName, n := 1) -> bool:
	var b := bait_data(id)
	if b == null or not b.buyable or n <= 0:
		return false
	if not bait_for_sale(id):
		notice.emit("The %s is only sold at the winter Frost fair." % b.display_name.to_lower())
		return false
	if bait_count(id) + n > b.stack_max or (bait_count(id) == 0 and cargo_free() <= 0):
		notice.emit("No room in the hold for that bait.")
		return false
	if gold < b.cost * n or gems < b.cost_gems * n:
		return false
	gold -= b.cost * n
	gems -= b.cost_gems * n
	bait[id] = bait_count(id) + n
	equipment_changed.emit()
	return true


## Gives bait without charging (rewards, crates); false if the hold or the stack is full.
func add_bait(id: StringName, n := 1) -> bool:
	var b := bait_data(id)
	if b == null or bait_count(id) + n > b.stack_max or (bait_count(id) == 0 and cargo_free() <= 0):
		return false
	bait[id] = bait_count(id) + n
	equipment_changed.emit()
	return true


func add_lure(id: StringName) -> bool:
	if cargo_free() <= 0:
		return false
	lures.append({"bait": String(id), "casts": LURE_CASTS})
	equipment_changed.emit()
	return true


func attach_bait(id: StringName) -> void:
	if id == &"" or bait_count(id) > 0:
		attached_bait = id
		attached_lure = -1
		equipment_changed.emit()


func attach_lure(idx: int) -> void:
	if idx == -1 or (idx >= 0 and idx < lures.size()):
		attached_lure = idx
		if idx >= 0:
			attached_bait = &""
		equipment_changed.emit()


## Cycles none -> each owned bait -> each lure -> none.
func cycle_bait() -> void:
	var options: Array = [""]
	for b in baits:
		if bait_count(b.id) > 0:
			options.append("b:" + String(b.id))
	for i in lures.size():
		options.append("l:%d" % i)
	var cur := ""
	if attached_lure >= 0:
		cur = "l:%d" % attached_lure
	elif attached_bait != &"":
		cur = "b:" + String(attached_bait)
	var nxt: String = options[(options.find(cur) + 1) % options.size()]
	if nxt == "":
		attached_bait = &""
		attached_lure = -1
		equipment_changed.emit()
	elif nxt.begins_with("b:"):
		attach_bait(StringName(nxt.substr(2)))
	else:
		attach_lure(int(nxt.substr(2)))


## What the attached bait does on this cast: {} for none, else {"bait": BaitData, "strength": 1.0/0.5}.
## A bait above the rod's rank only applies half; a lure is half-strength to begin with.
func current_bait_effect() -> Dictionary:
	var b: BaitData = null
	var s := 1.0
	if attached_lure >= 0 and attached_lure < lures.size():
		b = bait_data(StringName(lures[attached_lure]["bait"]))
		s = LURE_STRENGTH
	elif attached_bait != &"" and bait_count(attached_bait) > 0:
		b = bait_data(attached_bait)
	if b == null:
		return {}
	if rod.rank() < b.rank_req:
		s *= 0.5
	return {"bait": b, "strength": s}


func bait_text() -> String:
	var e := current_bait_effect()
	if e.is_empty():
		return "no bait"
	var b: BaitData = e["bait"]
	if attached_lure >= 0:
		return "%s lure (%d casts)" % [b.display_name, int(lures[attached_lure]["casts"])]
	return "%s x%d" % [b.display_name, bait_count(b.id)]


## One bait per fish, landed or not: called when a fish takes the bait.
func consume_bait() -> void:
	if attached_lure >= 0 and attached_lure < lures.size():
		lures[attached_lure]["casts"] = int(lures[attached_lure]["casts"]) - 1
		if int(lures[attached_lure]["casts"]) <= 0:
			lures.remove_at(attached_lure)
			attached_lure = -1
			notice.emit("Your lure wore out.")
	elif attached_bait != &"":
		bait[attached_bait] = bait_count(attached_bait) - 1
		if bait_count(attached_bait) <= 0:
			bait.erase(attached_bait)
			attached_bait = &""
			notice.emit("Out of bait!")
	equipment_changed.emit()

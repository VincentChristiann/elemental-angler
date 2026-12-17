extends Node
## Autoload: the moving market (Addendum 2). Each region has a demand value for
## each species (0.7-1.5, the D in the auction formula). It falls when you flood
## the market and creeps back up while a species goes unsold. Also records the
## price history for the market board and ships fish between your shops.

const MIN_D := 0.7
const MAX_D := 1.5
## Selling more than this many of one species per region per day triggers the flood penalty.
const FLOOD_LIMIT := 5
const FLOOD_PENALTY := 0.05
const RECOVERY_PER_DAY := 0.04
## Without events, an unsold species recovers up to this much.
const RECOVERY_CAP := 1.3
const HISTORY_DAYS := 7
const SHIP_FEE_PER_SLOT := 8

signal market_changed

## "region/species" -> {"d": demand right after the last sale, "day": that day,
## "count_day": day of the count, "count": sales that day, "last": last price}
var _entries: Dictionary = {}
## "region/species" -> Array of [day, average price], newest last (7 days)
var history: Dictionary = {}
var _check_t := 0.0


func reset() -> void:
	_entries.clear()
	history.clear()
	market_changed.emit()


static func key(region_id: StringName, species_id: StringName) -> String:
	return "%s/%s" % [region_id, species_id]


## The species part of demand (1.0 until you sell one there).
func species_demand(region_id: StringName, species_id: StringName) -> float:
	var e: Dictionary = _entries.get(key(region_id, species_id), {})
	if e.is_empty():
		return 1.0
	var d := float(e["d"])
	var days := maxi(0, GameState.day - int(e["day"]))
	# An unsold species recovers toward the cap; a hot market never drops by itself.
	if d < RECOVERY_CAP:
		d = minf(RECOVERY_CAP, d + RECOVERY_PER_DAY * float(days))
	return clampf(d, MIN_D, MAX_D)


## D for the auction formula: species demand x the region's demand (events included).
func demand_for(region_id: StringName, species_id: StringName) -> float:
	return clampf(species_demand(region_id, species_id) * GameState.demand_for(region_id), MIN_D, MAX_D)


func sales_today(region_id: StringName, species_id: StringName) -> int:
	var e: Dictionary = _entries.get(key(region_id, species_id), {})
	return int(e.get("count", 0)) if not e.is_empty() and int(e["count_day"]) == GameState.day else 0


func last_price(region_id: StringName, species_id: StringName) -> int:
	return int((_entries.get(key(region_id, species_id), {}) as Dictionary).get("last", 0))


func record_sale(region_id: StringName, species_id: StringName, price: int) -> void:
	var k := key(region_id, species_id)
	var cur := species_demand(region_id, species_id)
	var count := sales_today(region_id, species_id) + 1
	if count > FLOOD_LIMIT:
		cur = maxf(MIN_D, cur - FLOOD_PENALTY)
	_entries[k] = {"d": cur, "day": GameState.day, "count_day": GameState.day, "count": count, "last": price}
	var h: Array = history.get(k, [])
	if not h.is_empty() and int(h[-1][0]) == GameState.day:
		var prev: Array = h[-1]
		h[-1] = [GameState.day, roundi((float(prev[1]) * float(count - 1) + float(price)) / float(count))]
	else:
		h.append([GameState.day, price])
	while h.size() > HISTORY_DAYS:
		h.pop_front()
	history[k] = h
	Progress.on_sale(region_id, price)
	Quests.on_sale(region_id, price)
	market_changed.emit()


## Species with a price history in this region (the market board rows).
func species_sold(region_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var prefix := "%s/" % region_id
	for k: String in history:
		if k.begins_with(prefix):
			out.append(StringName(k.substr(prefix.length())))
	return out


func history_of(region_id: StringName, species_id: StringName) -> Array:
	return history.get(key(region_id, species_id), [])


# --- Shipping ------------------------------------------------------------------

func ship_days(dest_region: StringName) -> float:
	var r: RegionData = GameState.regions[dest_region]
	return maxf(0.25, r.travel_days / GameState.boat_speed())


## Ship a fish from its shop tank to another of your shops. "" = OK, else why not.
func ship_fish(rec: CatchRecord, dest_key: String) -> String:
	if not rec.in_good_tank or rec.is_shipping():
		return "Only fish in a shop tank can be shipped."
	if dest_key == rec.shop_key:
		return "That is the same shop."
	var parts := dest_key.split("#")
	if parts.size() != 2 or GameState.shop_state(StringName(parts[0]), int(parts[1])) == null:
		return "You have no shop there."
	if Inventory.tank_free(dest_key) < rec.slots():
		return "The destination tank is full."
	var fee := SHIP_FEE_PER_SLOT * rec.slots()
	if GameState.gold < fee:
		return "Shipping costs %d coins." % fee
	GameState.gold -= fee
	var days := ship_days(StringName(parts[0])) if parts[0] != rec.shop_key.split("#")[0] else 0.1
	rec.shop_key = "ship:" + dest_key
	rec.arrive = float(GameState.day) + GameState.time_of_day + days
	if not rec.cooked:
		rec.days_outside += maxi(1, ceili(days))  # a shipment is rough on the fish
	Inventory.tanks_changed.emit()
	return ""


func _process(delta: float) -> void:
	_check_t += delta
	if _check_t < 0.5:
		return
	_check_t = 0.0
	deliver_due()


## Lands every shipment whose time has come.
func deliver_due() -> void:
	var now := float(GameState.day) + GameState.time_of_day
	for r in Inventory.catches:
		if r.is_shipping() and now >= r.arrive:
			r.shop_key = r.shop_key.trim_prefix("ship:")
			Inventory.tanks_changed.emit()
			GameState.notice.emit("A %s arrived at your shop." % r.fish.display_name)

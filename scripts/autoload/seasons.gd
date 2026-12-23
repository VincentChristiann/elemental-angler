extends Node
## Autoload: the 28-day year, seasonal fish and bidder bonuses, one seasonal event
## per season, and deterministic hourly weather with a 6-hour forecast
## (Addendum 2, "Seasons and weather").

signal season_changed(season: int)

enum Season { SPRING, SUMMER, AUTUMN, WINTER }
const NAMES: PackedStringArray = ["Spring", "Summer", "Autumn", "Winter"]
const DAYS_PER_SEASON := 7
const YEAR_DAYS := 28
## Day of each season on which its event happens.
const EVENT_DAY := 4
const EVENTS := {
	Season.SPRING: {"id": &"spawning_run", "name": "Spawning run", "text": "A free fish run: fish bite twice as fast today."},
	Season.SUMMER: {"id": &"summer_festival", "name": "Summer festival", "text": "Demand +20% everywhere today."},
	Season.AUTUMN: {"id": &"harvest_market", "name": "Harvest market", "text": "Two extra bidder slots at every auction today."},
	Season.WINTER: {"id": &"frost_fair", "name": "Frost fair", "text": "Rare bait is on sale on the market boats today."},
}
## Tropical regions swing less, polar and storm regions more.
const STRENGTH := {
	&"coral_isles": 0.5, &"mangrove_delta": 0.5, &"glacier_shelf": 1.5, &"storm_archipelago": 1.5,
}
const POLAR: Array[StringName] = [&"glacier_shelf", &"storm_archipelago", &"midnight_trench"]
const FESTIVAL_DEMAND := 1.2
const HARVEST_SLOTS := 2
const WEATHER_PERSIST := 0.5
const FORECAST_HOURS := 6

var _last_season := -1


func _ready() -> void:
	_last_season = season()
	GameState.day_changed.connect(_on_day_changed)


func _on_day_changed(_d: int) -> void:
	var s := season()
	if s != _last_season:
		_last_season = s
		season_changed.emit(s)
		GameState.notice.emit("%s begins!" % NAMES[s])


static func season_of_day(day: int) -> int:
	return ((maxi(day, 1) - 1) % YEAR_DAYS) / DAYS_PER_SEASON


func season() -> int:
	return season_of_day(GameState.day)


func season_name() -> String:
	return NAMES[season()]


func day_in_season(day := -1) -> int:
	var d := GameState.day if day < 0 else day
	return ((maxi(d, 1) - 1) % DAYS_PER_SEASON) + 1


func year() -> int:
	return (GameState.day - 1) / YEAR_DAYS + 1


func strength(region_id: StringName) -> float:
	return float(STRENGTH.get(region_id, 1.0))


# --- Fish and bidders ------------------------------------------------------------

## Seasonal fish weight multiplier (+15% for the season's elements, scaled by the region).
func fish_mult(fish: FishData, region_id: StringName, night := false) -> float:
	var k := strength(region_id)
	var m := 1.0
	match season():
		Season.SPRING:
			if fish.has_element(Element.Type.WATER) or fish.has_element(Element.Type.EARTH):
				m *= 1.0 + 0.15 * k
			if fish.rarity == Rarity.Type.UNCOMMON:
				m *= 1.0 + 0.2 * k  # more Uncommon in spring
		Season.SUMMER:
			if fish.has_element(Element.Type.FIRE) or fish.has_element(Element.Type.LIGHTNING):
				m *= 1.0 + 0.15 * k
			if fish.rarity == Rarity.Type.RARE:
				m *= 1.0 + 0.15 * k  # more Rare in summer
		Season.AUTUMN:
			if fish.has_element(Element.Type.TOXIC):
				m *= 1.0 + 0.15 * k
		Season.WINTER:
			if fish.has_element(Element.Type.ICE):
				m *= 1.0 + 0.15 * k
			if night and fish.has_element(Element.Type.VOID):
				m *= 1.0 + 0.10 * k
	return m


## Autumn: Giant variants are likelier.
func giant_mult(region_id: StringName) -> float:
	return 1.0 + 0.5 * strength(region_id) if season() == Season.AUTUMN else 1.0


## Bidder valuation multiplier by bidder kind (+10% scaled by the region's swing).
func bidder_mult(kind: BidderData.Kind, region_id: StringName) -> float:
	var up := 1.0 + 0.1 * strength(region_id)
	match season():
		Season.SPRING:
			return up if kind == BidderData.Kind.CHEF else 1.0
		Season.SUMMER:
			return up if kind == BidderData.Kind.COLLECTOR else 1.0
		Season.AUTUMN:
			return up if kind == BidderData.Kind.ALCHEMIST else 1.0
	return 1.0


## Winter: nobles visit more often.
func nobles_visit(region_id: StringName) -> bool:
	return season() == Season.WINTER and strength(region_id) >= 0.5


# --- Seasonal events -------------------------------------------------------------

func event_today() -> StringName:
	return StringName(EVENTS[season()]["id"]) if day_in_season() == EVENT_DAY else &""


func event_info() -> Dictionary:
	return EVENTS[season()] if day_in_season() == EVENT_DAY else {}


func spawning_run() -> bool:
	return event_today() == &"spawning_run"


func demand_mult() -> float:
	return FESTIVAL_DEMAND if event_today() == &"summer_festival" else 1.0


func extra_bidder_slots() -> int:
	return HARVEST_SLOTS if event_today() == &"harvest_market" else 0


func frost_fair() -> bool:
	return event_today() == &"frost_fair"


# --- Weather -----------------------------------------------------------------------

## Absolute in-game hour number (hour 0 = the first hour of day 1).
func abs_hour() -> int:
	return (GameState.day - 1) * 24 + int(GameState.hour())


func weather_table(region_id: StringName, s: int) -> Array[StringName]:
	var table: Array[StringName] = []
	var base: Array[StringName] = (GameState.regions[region_id] as RegionData).weather
	table.append_array(base)
	var k := strength(region_id)
	var extra: Array[StringName] = []
	var n := maxi(1, roundi(2.0 * k))
	match s:
		Season.SPRING:
			extra = _rep(&"rain", n)
		Season.SUMMER:
			if region_id != &"glacier_shelf":
				extra = _rep(&"heat", n)
			if region_id == &"storm_archipelago":
				extra.append_array(_rep(&"storm", 1))
		Season.AUTUMN:
			extra = _rep(&"fog", n)
		Season.WINTER:
			if region_id in POLAR:
				extra = _rep(&"snow", n + (1 if region_id == &"glacier_shelf" else 0))
	table.append_array(extra)
	return table


func _rep(id: StringName, n: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for i in n:
		out.append(id)
	return out


func _pick(region_id: StringName, h: int) -> StringName:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%d" % [region_id, h]) & 0x7fffffff
	var table := weather_table(region_id, season_of_day(h / 24 + 1))
	return table[rng.randi() % table.size()] if not table.is_empty() else &"clear"


## The weather in a region at an absolute hour. Deterministic, so the forecast is exact.
func weather_at(region_id: StringName, h: int) -> StringName:
	var anchor := (h / 6) * 6
	var w := _pick(region_id, anchor)
	for i in range(anchor + 1, h + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("keep/%s/%d" % [region_id, i]) & 0x7fffffff
		if rng.randf() >= WEATHER_PERSIST:
			w = _pick(region_id, i)
	return w


## The next hours' weather (starting with the current hour), accurate for 6 hours.
func forecast(region_id: StringName, hours := FORECAST_HOURS) -> Array[StringName]:
	var out: Array[StringName] = []
	var h := abs_hour()
	for i in hours:
		out.append(weather_at(region_id, h + i))
	return out


func forecast_text(region_id: StringName) -> String:
	var parts: PackedStringArray = []
	for w in forecast(region_id):
		parts.append(String(WorldState.WEATHER[w]["name"]).left(3))
	return ">".join(parts)

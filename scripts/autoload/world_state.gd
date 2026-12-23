extends Node
## Autoload: weather and regional events, plus the ways new regions get found
## (message in a bottle, rumors from bidders). Weather is rolled for the region
## you are in; events run in every discovered region and start at midnight.

signal weather_changed(id: StringName)
signal event_started(region_id: StringName, event: EventData)
signal event_ended(region_id: StringName, event: EventData)
signal prism_tide_started

## Weather types: display name, screen tint, and fish-odds multipliers by
## element (GDD: "storms raise Lightning fish odds by 2x").
const WEATHER := {
	&"clear": {"name": "Clear", "tint": Color(1.0, 1.0, 1.0), "odds": {}},
	&"rain": {"name": "Rain", "tint": Color(0.78, 0.83, 0.92),
			"odds": {Element.Type.WATER: 1.2}},
	&"storm": {"name": "Thunderstorm", "tint": Color(0.55, 0.6, 0.76),
			"odds": {Element.Type.LIGHTNING: 2.0}},
	&"fog": {"name": "Fog", "tint": Color(0.86, 0.88, 0.92),
			"odds": {}},
	&"snow": {"name": "Snowfall", "tint": Color(0.9, 0.95, 1.0),
			"odds": {Element.Type.ICE: 1.2}},
	&"heat": {"name": "Heatwave", "tint": Color(1.0, 0.9, 0.78),
			"odds": {Element.Type.FIRE: 1.2, Element.Type.ICE: 0.8}},
}
## In-game hours a weather spell lasts.
const WEATHER_HOURS_MIN := 4.0
const WEATHER_HOURS_MAX := 10.0
## Chance per midnight that a quiet discovered region gets an event.
const EVENT_CHANCE := 0.3
## Chance per landed fish of finding a message in a bottle, and per sale of a rumor.
const BOTTLE_CHANCE := 0.1
const RUMOR_CHANCE := 0.3

var weather: StringName = &"clear"
var weather_until := 0.0
## region id -> {"id": StringName, "until": float}
var events: Dictionary = {}
## The Prism Tide (GDD: the Mythic Prism Kraken appears only after all six
## regions are discovered and a rare event triggers). Absolute in-game time it ends.
const PRISM_TIDE_CHANCE := 0.04
const PRISM_TIDE_DAYS := 1.0
var prism_tide_until := 0.0
## Turn off in tests that count discovered regions.
var discovery_enabled := true

var _defs: Array[EventData] = []
var _last_day := 1


func _ready() -> void:
	for e in ResLoader.load_dir("res://data/events"):
		_defs.append(e as EventData)
	GameState.region_changed.connect(func(_r: RegionData) -> void:
		if not GameState.sailing:  # rowing across, the weather stays with you
			roll_weather())
	GameState.fish_caught.connect(_on_fish_caught)
	GameState.auction_finished.connect(_on_auction_finished)
	_last_day = GameState.day
	roll_weather()


## Absolute in-game time in days (monotonic).
func now() -> float:
	return float(GameState.day) + GameState.time_of_day


func reset() -> void:
	events = {}
	prism_tide_until = 0.0
	_last_day = GameState.day
	roll_weather()


func _process(_delta: float) -> void:
	if GameState.day < _last_day:  # a new game started
		reset()
	while _last_day < GameState.day:
		_last_day += 1
		_midnight()
	if now() >= weather_until:
		roll_weather()
	for rid in events.keys():
		if now() >= float(events[rid]["until"]):
			_end_event(rid)


# --- Weather -----------------------------------------------------------------

## Weather follows the region's seasonal hourly table (see Seasons), so the forecast is exact.
func roll_weather() -> void:
	var next := Seasons.weather_at(GameState.current_region.id, Seasons.abs_hour())
	var changed := next != weather
	weather = next
	weather_until = now() + (1.0 - fmod(GameState.hour(), 1.0)) / 24.0
	if changed:
		weather_changed.emit(weather)


func set_weather(id: StringName, hours := 6.0) -> void:
	weather = id
	weather_until = now() + hours / 24.0
	weather_changed.emit(weather)


func weather_name() -> String:
	return String(WEATHER[weather]["name"])


func weather_tint() -> Color:
	return WEATHER[weather]["tint"]


func weather_odds(element: int) -> float:
	return float((WEATHER[weather]["odds"] as Dictionary).get(element, 1.0))


# --- Events ------------------------------------------------------------------

func defs_for(region_id: StringName) -> Array[EventData]:
	var out: Array[EventData] = []
	for d in _defs:
		if d.region_id == region_id:
			out.append(d)
	return out


func active_event(region_id: StringName) -> EventData:
	if not events.has(region_id):
		return null
	for d in _defs:
		if d.id == events[region_id]["id"]:
			return d
	return null


func event_days_left(region_id: StringName) -> float:
	return maxf(0.0, float(events[region_id]["until"]) - now()) if events.has(region_id) else 0.0


func start_event(region_id: StringName, id: StringName) -> void:
	for d in _defs:
		if d.id == id and d.region_id == region_id:
			events[region_id] = {"id": id, "until": now() + d.days}
			event_started.emit(region_id, d)
			if region_id == GameState.current_region.id:
				GameState.notice.emit("Event: %s! %s" % [d.display_name, d.summary()])


func _end_event(region_id: StringName) -> void:
	var d := active_event(region_id)
	events.erase(region_id)
	if d != null:
		event_ended.emit(region_id, d)
		if region_id == GameState.current_region.id:
			GameState.notice.emit("%s is over." % d.display_name)


func prism_tide_active() -> bool:
	return now() < prism_tide_until


func start_prism_tide() -> void:
	prism_tide_until = now() + PRISM_TIDE_DAYS
	prism_tide_started.emit()
	GameState.notice.emit("The sea shimmers with every colour... a Prism Tide! Something legendary stirs.")


func _midnight() -> void:
	if GameState.undiscovered_regions().is_empty() and not prism_tide_active() and randf() < PRISM_TIDE_CHANCE:
		start_prism_tide()
	for rid in GameState.discovered_regions:
		if events.has(rid) or randf() >= EVENT_CHANCE:
			continue
		var defs := defs_for(rid)
		if not defs.is_empty():
			start_event(rid, (defs.pick_random() as EventData).id)


## Fish odds in the current region: weather, then a running fish run.
func fish_odds_mult(fish: FishData) -> float:
	var m := weather_odds(fish.element)
	if fish.element2 >= 0 and fish.element2 != fish.element:
		m = maxf(m, weather_odds(fish.element2))  # a dual-element fish takes the better of its two
	var ev := active_event(GameState.current_region.id)
	if ev != null and ev.element == fish.element:
		m *= ev.odds_mult
	return m


func event_demand_mult(region_id: StringName) -> float:
	var ev := active_event(region_id)
	return ev.demand_mult if ev != null else 1.0


# --- Finding new regions -----------------------------------------------------

func _on_fish_caught(_fish: FishData) -> void:
	if discovery_enabled and randf() < BOTTLE_CHANCE:
		_reveal("You fished up a message in a bottle: a map to %s!")


func _on_auction_finished(sale: AuctionSale) -> void:
	if discovery_enabled and sale.sold and randf() < RUMOR_CHANCE:
		_reveal("A bidder whispers a rumor about %s...")


## A fish migration was followed to its end.
func follow_migration() -> void:
	_reveal("You follow the migrating fish and spot %s on the horizon!")


func _reveal(text: String) -> void:
	var left := GameState.undiscovered_regions()
	if left.is_empty():
		return
	var r: RegionData = left.pick_random()
	GameState.discover_region(r.id)
	GameState.notice.emit(text % r.display_name)

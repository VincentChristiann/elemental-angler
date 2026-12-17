extends Node
## Autoload: the 24-hour clock's periods and what each one boosts (Addendum 1,
## "Time of day"). The clock itself lives in GameState (one real minute = one
## in-game hour); this watches it, emits `period_changed` and answers "how much
## does the time of day change this?".

signal period_changed(period: int)

enum Period { DAWN, DAY, DUSK, NIGHT }

const NAMES: PackedStringArray = ["Dawn", "Day", "Dusk", "Night"]
## First hour of each period.
const STARTS: Array[float] = [5.0, 8.0, 17.0, 20.0]
## Boosts stack with weather and spot effects, capped at +100% on any fish weight.
const WEIGHT_CAP := 2.0

var _last: int = -1


func _ready() -> void:
	_last = period()


func _process(_delta: float) -> void:
	var p := period()
	if p != _last:
		_last = p
		period_changed.emit(p)


static func period_at(hour: float) -> int:
	if hour >= 5.0 and hour < 8.0:
		return Period.DAWN
	if hour >= 8.0 and hour < 17.0:
		return Period.DAY
	if hour >= 17.0 and hour < 20.0:
		return Period.DUSK
	return Period.NIGHT


func period() -> int:
	return period_at(GameState.hour())


func period_name() -> String:
	return NAMES[period()]


## The 00:00-01:00 hour inside Night: void rifts open and Legendaries stir.
func is_midnight() -> bool:
	return GameState.hour() < 1.0


func is_night() -> bool:
	return period() == Period.NIGHT


## Fish weight multiplier for this time of day.
func fish_weight_mult(fish: FishData) -> float:
	var m := 1.0
	match period():
		Period.DAWN:
			if fish.rarity >= Rarity.Type.UNCOMMON:
				m *= 1.15
		Period.DAY:
			if fish.rarity == Rarity.Type.COMMON:
				m *= 1.2
			if fish.has_element(Element.Type.FIRE):
				m *= 1.1
		Period.DUSK:
			if fish.rarity == Rarity.Type.RARE:
				m *= 1.2
			if fish.has_element(Element.Type.LIGHTNING):
				m *= 1.15
		Period.NIGHT:
			if fish.has_element(Element.Type.TOXIC) or fish.has_element(Element.Type.VOID):
				m *= 1.25
	if is_midnight() and fish.rarity == Rarity.Type.LEGENDARY:
		m *= 2.0
	return m


## Extra seconds on the hook window (dawn +0.1; midnight +0.2 on Legendaries).
func hook_bonus(fish: FishData) -> float:
	var b := 0.1 if period() == Period.DAWN else 0.0
	if is_midnight() and fish != null and fish.rarity >= Rarity.Type.LEGENDARY:
		b += 0.2
	return b


## Dusk draws bigger auction crowds (+15%).
func crowd_bonus() -> float:
	return 0.15 if period() == Period.DUSK else 0.0


## Essence gain: +10% at night.
func essence_mult() -> float:
	return 1.1 if period() == Period.NIGHT else 1.0


## How likely a bidder type is to turn up now: Chefs at dawn and day, Collectors
## at dusk, Alchemists at night (others keep normal hours).
func bidder_weight(kind: int) -> float:
	var p := period()
	match kind:
		BidderData.Kind.CHEF:
			return 2.0 if p == Period.DAWN or p == Period.DAY else 0.5
		BidderData.Kind.COLLECTOR:
			return 2.0 if p == Period.DUSK else 0.7
		BidderData.Kind.ALCHEMIST:
			return 2.5 if p == Period.NIGHT else 0.4
	return 1.0


## In-game days until the next period begins.
func days_until_next_period() -> float:
	var h := GameState.hour()
	var best := 24.0
	for s in STARTS:
		var d := fposmod(s - h, 24.0)
		if d > 0.001:
			best = minf(best, d)
	return best / 24.0


func next_period_name() -> String:
	return NAMES[(period() + 1) % NAMES.size()]


## Sleep on the boat or at a shop: skips to the start of the next period.
func sleep_to_next_period() -> void:
	var days := days_until_next_period() + 0.0005  # land just inside the new period
	GameState.advance_days(days)
	GameState.notice.emit("You slept until %s." % period_name().to_lower())

class_name Needs
## Sleeping, resting and eating. Energy falls as the day goes by; running low
## only slows you a little, and on Relaxed difficulty not at all.

const MAX := 100.0
const PER_HOUR := 3.0
const TIRED := 20.0
const WAKE_HOUR := 7.0
const CAMP_ENERGY := 75.0  ## sleeping rough: a bed does better
const NAP_HOURS := 2.0
const NAP_ENERGY := 25.0
const MEAL_HOURS := 3.0  ## how long a meal's bonus lasts
## Energy in a fish by rarity, Common to Mythic.
const FOOD: Array[float] = [20.0, 30.0, 45.0, 65.0, 100.0, 100.0]
## Cooking -> [energy multiplier, bonus it gives, what the bonus does].
const COOK := {
	&"raw": [0.6, &"", ""],
	&"fry": [1.0, &"sharp", "wider reel zone"],
	&"roast": [1.3, &"warm", "faster walking and rowing"],
}


static func tired() -> bool:
	return GameState.energy < TIRED and GameState.difficulty > 0


static func has_bonus(bonus: StringName) -> bool:
	return GameState.meal_bonus == bonus and GameState.meal_until > _now()


static func move_mult() -> float:
	return (0.85 if tired() else 1.0) * (1.15 if has_bonus(&"warm") else 1.0)


static func zone_mult() -> float:
	return (0.9 if tired() else 1.0) * (1.1 if has_bonus(&"sharp") or has_bonus(&"rested") else 1.0)


static func _now() -> float:
	return GameState.day + GameState.time_of_day


## Sleeps until the next morning.
static func sleep(to_energy := MAX) -> void:
	var wake := WAKE_HOUR / 24.0
	GameState.advance_days(fposmod(wake - GameState.time_of_day, 1.0) if not is_equal_approx(wake, GameState.time_of_day) else 1.0)
	GameState.energy = maxf(GameState.energy, to_energy)


static func nap() -> void:
	GameState.advance_days(NAP_HOURS / 24.0)
	GameState.energy = minf(MAX, GameState.energy + NAP_ENERGY)


static func is_raw_poison(rec: CatchRecord, how: StringName) -> bool:
	return how == &"raw" and not rec.cooked and rec.has_element(Element.Type.TOXIC)


## Cooks (or not) and eats a carried fish. Returns what to tell the player.
static func eat(rec: CatchRecord, how: StringName) -> String:
	var name := rec.title()
	var poison := is_raw_poison(rec, how)
	var spec: Array = COOK[how]
	var food := FOOD[rec.fish.rarity] * float(spec[0]) * (0.5 + 0.5 * rec.freshness())
	Inventory.remove_catch(rec)
	if poison:
		GameState.energy = maxf(0.0, GameState.energy - 15.0)
		return "The raw %s turns your stomach. Cook toxic fish!" % name
	GameState.energy = minf(MAX, GameState.energy + food)
	var verb: String = {&"raw": "eat the %s raw", &"fry": "fry and eat the %s", &"roast": "roast and eat the %s"}[how] % name
	if spec[1] != &"":
		GameState.meal_bonus = spec[1]
		GameState.meal_until = _now() + MEAL_HOURS / 24.0
		return "You %s. +%d energy, %s for %d hours." % [verb, roundi(food), spec[2], int(MEAL_HOURS)]
	return "You %s. +%d energy." % [verb, roundi(food)]

class_name Housing
## Houses and lodges: the island inn, islanders' own building work, and your
## house or lodge. Building takes 2 or 3 days. A lodge of yours takes paying
## guests each night; fish in its pantry bring more of them and earn more.

const HOUSE := &"house"
const LODGE := &"lodge"
## Kind -> what it costs you, driftwood needed, days to build.
const BUILD := {
	HOUSE: {"name": "House", "cost": 600, "wood": 4, "days": 2},
	LODGE: {"name": "Lodge", "cost": 1500, "wood": 8, "days": 3},
}
const INN_PRICE := 25
## Your lodge: [price a night, chance each bed is taken].
const PRICES: Array = [[15, 0.8], [30, 0.55], [60, 0.3]]
const PRICE_NAMES: Array[String] = ["Cheap", "Fair", "Dear"]
const BEDS := 4
const SUPPER_BONUS := 10      ## extra a guest pays for a fish supper
const SUPPER_DRAW := 0.25     ## extra chance of a guest when there is supper
const TILL_MAX := 3000
const PLOTS := 2              ## building plots of yours on each island
const NEIGHBOURS := 3         ## plots the islanders build on
## Islanders' work: [day they start, days it takes].
const NEIGHBOUR_WORK: Array = [[1, 2], [2, 3], [5, 2]]


static func key(region_id: StringName, plot: int) -> String:
	return "%s:%d" % [region_id, plot]


## Your building on a plot ({} = nothing yet).
static func at(region_id: StringName, plot: int) -> Dictionary:
	return GameState.homes.get(key(region_id, plot), {})


## 0..1 of the way through being built (1 = finished).
static func progress(start: float, days: float) -> float:
	return clampf((GameState.day + GameState.time_of_day - start) / days, 0.0, 1.0)


static func built(home: Dictionary) -> bool:
	return not home.is_empty() and progress(home["start"], BUILD[StringName(home["kind"])]["days"]) >= 1.0


static func days_left(home: Dictionary) -> int:
	return ceili(float(home["start"]) + BUILD[StringName(home["kind"])]["days"] - GameState.day - GameState.time_of_day - 0.001)


## Why you can't build `kind` now ("" = you can).
static func blocker(kind: StringName) -> String:
	var spec: Dictionary = BUILD[kind]
	if GameState.gold < int(spec["cost"]):
		return "You need %d coins." % spec["cost"]
	if int(GameState.materials.get(&"driftwood", 0)) < int(spec["wood"]):
		return "You need %d driftwood (gather it, or buy it at the market boat)." % spec["wood"]
	return ""


static func start(region_id: StringName, plot: int, kind: StringName) -> bool:
	if not at(region_id, plot).is_empty() or blocker(kind) != "":
		return false
	var spec: Dictionary = BUILD[kind]
	GameState.gold -= int(spec["cost"])
	Crafting.spend("driftwood", spec["wood"])
	GameState.homes[key(region_id, plot)] = {"kind": String(kind), "start": GameState.day + GameState.time_of_day,
			"price": 1, "till": 0, "meals": 0, "settled": GameState.day, "guests": 0}
	return true


## Puts a carried fish in your lodge's pantry. Returns the suppers it makes.
static func stock(home: Dictionary, rec: CatchRecord) -> int:
	var suppers := 2 + int(rec.fish.rarity) * 3
	Inventory.remove_catch(rec)
	home["meals"] = int(home["meals"]) + suppers
	return suppers


## Plays out every night since the lodge was last looked at.
static func settle(region_id: StringName, plot: int) -> void:
	var home := at(region_id, plot)
	if home.is_empty() or StringName(home["kind"]) != LODGE:
		return
	var open_from := ceili(float(home["start"]) + BUILD[LODGE]["days"])
	var rng := RandomNumberGenerator.new()
	for night in range(maxi(int(home["settled"]), open_from), GameState.day):
		rng.seed = hash("guests/%s/%d" % [key(region_id, plot), night])
		var price: Array = PRICES[int(home["price"])]
		var guests := 0
		for bed in BEDS:
			if rng.randf() < float(price[1]) + (SUPPER_DRAW if int(home["meals"]) > 0 else 0.0):
				guests += 1
				var pay := int(price[0])
				if int(home["meals"]) > 0:
					home["meals"] = int(home["meals"]) - 1
					pay += SUPPER_BONUS
				home["till"] = mini(TILL_MAX, int(home["till"]) + pay)
		home["guests"] = guests
	home["settled"] = maxi(int(home["settled"]), GameState.day)


static func collect(home: Dictionary) -> int:
	var coins := int(home["till"])
	home["till"] = 0
	GameState.gold += coins
	return coins


## An islander's plot: progress 0..1, or -1 before they start.
static func neighbour_progress(n: int) -> float:
	var work: Array = NEIGHBOUR_WORK[n]
	if GameState.day < int(work[0]):
		return -1.0
	return progress(float(work[0]), float(work[1]))


## A night in a proper bed: full energy and a steady hand till mid-morning.
static func sleep_well() -> void:
	Needs.sleep()
	GameState.meal_bonus = &"rested"
	GameState.meal_until = GameState.day + GameState.time_of_day + 6.0 / 24.0

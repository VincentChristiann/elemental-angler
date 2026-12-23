class_name CatchRecord
extends RefCounted
## One landed fish sitting in a tank.

const FRESHNESS_LOSS_PER_DAY := 0.05

## Typical kilograms by rarity, Common to Mythic.
const WEIGHT_KG: Array[float] = [1.0, 2.2, 5.0, 12.0, 35.0, 200.0]

var fish: FishData
## This fish's size against its species' usual (1.0 = typical).
var size := 1.0
var day_caught: int
## Key of the shop tank the fish sits in ("" = carried). In a good tank there is no freshness decay.
var shop_key := ""
## True while the fish sits in any shop tank.
var in_good_tank: bool:
	get:
		return shop_key != ""
	set(v):
		if not v:
			shop_key = ""
		elif shop_key == "":
			shop_key = Inventory.default_shop_key()
## While shipping to another shop: the day (plus time of day) it arrives.
var arrive := 0.0
## Freshness lost so far (0 = perfect). Carried fish lose 5% a day, tanks less.
var loss := 0.0
## Whole days' worth of loss at the carried rate (kept for older code and saves).
var days_outside: int:
	get:
		return roundi(loss / FRESHNESS_LOSS_PER_DAY)
	set(v):
		loss = clampf(float(v) * FRESHNESS_LOSS_PER_DAY, 0.0, 1.0)
## The day this fish was last fed (-1 = never).
var fed_day := -1
## Flash-cooked with Steam Cast: Chefs love it, Aquarium Owners don't, and it
## never goes stale again.
var cooked := false
var variant: StringName = &"standard"
## Prismatic fish carry a second element (-1 = none).
var extra_element := -1


func _init(p_fish: FishData, p_day: int) -> void:
	fish = p_fish
	day_caught = p_day
	size = randf_range(0.7, 1.35)


func weight_kg() -> float:
	var giant := 2.5 if variant == &"giant" else 3.0 if variant == &"primal" else 1.0
	return snappedf(WEIGHT_KG[fish.rarity] * size * giant, 0.1)


## 1.0 at catch, minus 5% per in-game day outside a good tank.
func freshness() -> float:
	return clampf(1.0 - loss, 0.0, 1.0)


func has_element(e: int) -> bool:
	return e in elements()


func is_shipping() -> bool:
	return shop_key.begins_with("ship:")


func variant_data() -> VariantData:
	return FishDatabase.get_variant(variant)


## Species name with the variant in front ("Giant Reef Wrasse").
func title() -> String:
	return fish.display_name if variant == &"standard" else "%s %s" % [variant_data().display_name, fish.display_name]


## Coins this fish is worth before freshness and bidders: species price x variant
## multiplier x the species' collection-page bonus.
func base_value() -> int:
	return roundi(float(fish.base_price) * variant_data().price_mult * (1.0 + GameState.collection_bonus(fish.id)))


## All elements this fish counts as (Prismatic adds one).
func elements() -> Array[int]:
	var out := fish.elements()
	if extra_element >= 0 and extra_element not in out:
		out.append(extra_element)
	return out


## Tank slots: Common/Uncommon 1, Rare 2, Epic 3, Legendary+ 5; Giant and Primal +1.
func slots() -> int:
	var base := 1
	match fish.rarity:
		Rarity.Type.RARE: base = 2
		Rarity.Type.EPIC: base = 3
		Rarity.Type.LEGENDARY, Rarity.Type.MYTHIC: base = 5
	return base + variant_data().extra_slots

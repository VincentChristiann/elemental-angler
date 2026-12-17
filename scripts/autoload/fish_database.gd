extends Node
## Autoload: loads every FishData .tres found in res://data/fish at startup.

const FISH_DIR := "res://data/fish"

var _all: Array[FishData] = []
## Variants in display order (Runt ... Primal), filled from res://data/variants.
var variants: Array[VariantData] = []


func _ready() -> void:
	var dir := DirAccess.open(FISH_DIR)
	if dir == null:
		push_error("FishDatabase: cannot open %s" % FISH_DIR)
		return
	for file in dir.get_files():
		# Exported builds list resources as "name.tres.remap".
		var f := file.trim_suffix(".remap")
		if not f.ends_with(".tres"):
			continue
		var res := load("%s/%s" % [FISH_DIR, f])
		if res is FishData:
			_all.append(res)
	_all.sort_custom(func(a: FishData, b: FishData) -> bool: return a.base_price < b.base_price)
	for v in ResLoader.load_dir("res://data/variants"):
		variants.append(v as VariantData)
	variants.sort_custom(func(a: VariantData, b: VariantData) -> bool: return a.price_mult < b.price_mult)


func all() -> Array[FishData]:
	return _all


func get_by_id(id: StringName) -> FishData:
	for f in _all:
		if f.id == id:
			return f
	return null


## Fish that live in a region and that a rod of max_rarity can hook.
func for_region(region_id: StringName, max_rarity: int) -> Array[FishData]:
	var out: Array[FishData] = []
	for f in _all:
		if region_id in f.region_ids and f.rarity <= max_rarity:
			out.append(f)
	return out


func get_variant(id: StringName) -> VariantData:
	for v in variants:
		if v.id == id:
			return v
	return variants[0]


## Rolls a variant for a freshly hooked fish. `luck` (rod rank, bait) raises every
## non-Standard chance; `shadow_mult` is for dark-water spots; Shadow only shows at night.
## `roll` is a 0..1 random number (passed in so tests can pin it).
func roll_variant(fish: FishData, luck: float, night: bool, roll: float, shadow_mult := 1.0, variant_mult := 1.0, giant_mult := 1.0) -> VariantData:
	if not fish.variants_allowed:
		return get_variant(&"standard")
	var weights: Array[float] = []
	var total := 0.0
	for v in variants:
		var w := v.chance
		if v.id != &"standard":
			w *= (1.0 + 2.0 * luck) * variant_mult
		if v.id == &"giant":
			w *= giant_mult
		if v.id == &"shadow":
			w = w * shadow_mult if night else 0.0
		weights.append(w)
		total += w
	var r := roll * total
	for i in variants.size():
		r -= weights[i]
		if r <= 0.0:
			return variants[i]
	return get_variant(&"standard")

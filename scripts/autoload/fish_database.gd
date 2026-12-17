extends Node
## Autoload: loads every FishData .tres found in res://data/fish at startup.

const FISH_DIR := "res://data/fish"

var _all: Array[FishData] = []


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

extends Node
## Autoload: the 54 fishing spots and 8 debuffs. A spot is an angular slice of a
## region's waters around its island: you fish the slice your bobber lands in.

var spots: Array[SpotData] = []
var debuffs: Dictionary = {}  # id -> DebuffData
var _by_region: Dictionary = {}  # region id -> Array[SpotData] sorted by index


func _ready() -> void:
	for d in ResLoader.load_dir("res://data/debuffs"):
		debuffs[(d as DebuffData).id] = d
	for s in ResLoader.load_dir("res://data/spots"):
		spots.append(s as SpotData)
		if not _by_region.has((s as SpotData).region_id):
			_by_region[(s as SpotData).region_id] = []
		(_by_region[(s as SpotData).region_id] as Array).append(s)
	for k in _by_region:
		(_by_region[k] as Array).sort_custom(func(a: SpotData, b: SpotData) -> bool: return a.index < b.index)


func spots_in(region_id: StringName) -> Array:
	return _by_region.get(region_id, [])


func get_debuff(id: StringName) -> DebuffData:
	return debuffs.get(id) as DebuffData


## The spot at `offset` pixels from the island's centre (y points down). Slice 0 is
## centred on the dock side (south) and the rest follow clockwise.
func spot_at(region_id: StringName, offset: Vector2) -> SpotData:
	var list := spots_in(region_id)
	if list.is_empty():
		return null
	var slice := TAU / float(list.size())
	var rel := wrapf(offset.angle() - PI / 2.0 + slice / 2.0, 0.0, TAU)
	return list[int(rel / slice) % list.size()]

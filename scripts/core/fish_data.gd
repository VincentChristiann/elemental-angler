class_name FishData
extends Resource
## One fish species. Add content by dropping a new .tres into res://data/fish/.

@export var id: StringName
@export var display_name: String
@export var element: Element.Type
@export var rarity: int  # 0 = Common ... 5 = Mythic (see Rarity.Type)
@export var base_price: int
@export var region_ids: Array[StringName]
@export_range(0.0, 1.0) var stamina: float = 0.5
@export var pull_pattern: StringName = &"steady"
@export var sprite: Texture2D


func essence_value() -> int:
	return Rarity.ESSENCE[clampi(rarity, 0, Rarity.ESSENCE.size() - 1)]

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
## Dual-element fish (GDD: Epic and up) use both elements' behaviors; -1 = none.
@export var element2: int = -1
@export var pull_pattern2: StringName = &""
@export var sprite: Texture2D
## False for species that never roll a variant (the Mythic Kraken is already unique).
@export var variants_allowed := true


func is_dual() -> bool:
	return element2 >= 0


func elements() -> Array[int]:
	var out: Array[int] = [element]
	if element2 >= 0:
		out.append(element2)
	return out


func has_element(e: int) -> bool:
	return element == e or element2 == e


## "Fire / Ice" for dual-element fish.
func element_text() -> String:
	return Element.name_of(element) + (" / " + Element.name_of(element2) if is_dual() else "")


func has_pattern(p: StringName) -> bool:
	return pull_pattern == p or (pull_pattern2 != &"" and pull_pattern2 == p)


func essence_value() -> int:
	return Rarity.ESSENCE[clampi(rarity, 0, Rarity.ESSENCE.size() - 1)]

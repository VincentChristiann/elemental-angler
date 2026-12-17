class_name FusionData
extends Resource
## A fusion power: unlocked by having both of its elements active at once.

@export var id: StringName
@export var display_name: String
@export var element_a: Element.Type
@export var element_b: Element.Type
@export var effect: StringName
@export var description: String


func matches(a: int, b: int) -> bool:
	return (a == element_a and b == element_b) or (a == element_b and b == element_a)

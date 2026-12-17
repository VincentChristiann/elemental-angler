class_name SpotData
extends Resource
## A named fishing spot: one angular slice of a region's waters. Add content by
## dropping a .tres into res://data/spots/.

@export var id: StringName
@export var display_name: String
@export var region_id: StringName
## Position around the island, counting clockwise from the dock (index 0 = the dock's slice).
@export var index := 0
## DebuffData id, or empty for a safe spot.
@export var debuff: StringName = &""
## These species are three times as likely here.
@export var favored_fish: Array[StringName] = []
## Fish of these elements are 50% more likely here.
@export var favored_elements: Array[int] = []
@export var notes := ""

func has_debuff() -> bool:
	return debuff != &""

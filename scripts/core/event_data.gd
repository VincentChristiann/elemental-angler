class_name EventData
extends Resource
## A regional event (GDD: a fish run, a festival, a rival auction). Events start
## at random at midnight in regions you have discovered, last a few days and
## change fish odds and/or bidder demand there.

enum Kind { FISH_RUN, FESTIVAL, RIVAL }

@export var id: StringName
@export var region_id: StringName
@export var display_name: String
@export var kind: Kind
## Fish runs: which element's fish bite more (-1 = none).
@export var element := -1
@export var odds_mult := 1.0
## Multiplies regional demand while the event lasts.
@export var demand_mult := 1.0
@export var days := 1.0
@export var description: String


func summary() -> String:
	var parts: PackedStringArray = []
	if element >= 0 and odds_mult != 1.0:
		parts.append("%s fish x%.1f" % [Element.name_of(element), odds_mult])
	if demand_mult != 1.0:
		parts.append("demand x%.1f" % demand_mult)
	return ", ".join(parts)

class_name RodData
extends Resource
## A fishing rod tier. Rods are bought in order from the rod maker on the market boat.

@export var id: StringName
@export var display_name: String
@export var tier: int
@export var cost: int
## Highest rarity this rod can hook (Rarity.Type).
@export var max_rarity: int
## Extra seconds on every hook window.
@export var hook_bonus := 0.0
## Added to the half-width of the reel safe zone (0.16 base).
@export var zone_bonus := 0.0
## Extra cast distance in pixels.
@export var cast_bonus := 0.0
## Stats as multipliers of the Rank 1 rod (Addendum 1: shown as percentages).
@export var line_strength := 1.0
@export var reel_speed := 1.0
## Added weight for Rare and above, and to the chance of a non-Standard variant.
@export var luck := 0.0
## Essence-crystal slots: each makes the rod count as that element in the ring.
@export var element_slots := 0
## False for the Prism Rod, which is a quest reward.
@export var sold := true
@export var description: String


## Compatibility: true when the rod can be attuned at all.
var element_slot: bool:
	get:
		return element_slots > 0


func rank() -> int:
	return tier + 1

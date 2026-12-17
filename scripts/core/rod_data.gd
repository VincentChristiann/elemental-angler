class_name RodData
extends Resource
## A fishing rod tier. Rods are bought in order from the shop's Upgrades tab.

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
## Elemental rods get an attunement slot (used from milestone 4).
@export var element_slot := false
@export var description: String

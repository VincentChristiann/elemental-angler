class_name BaitData
extends Resource
## One kind of bait. Add one by dropping a .tres into res://data/baits/.

@export var id: StringName
@export var display_name: String
@export var cost := 0            # Fish Coins
@export var cost_gems := 0       # Gems (Golden bait)
## Which effect it has: none, shrimp, glow, element, rare, golden, titan.
@export var effect: StringName = &"none"
## For element bait: the element whose fish bite twice as often.
@export var element := -1
## Rod rank needed for the full effect; a weaker rod only gets half.
@export var rank_req := 1
@export var stack_max := 99
## False for rewards (the Titan lure).
@export var buyable := true
@export var description := ""

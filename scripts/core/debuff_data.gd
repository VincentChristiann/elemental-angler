class_name DebuffData
extends Resource
## An environmental debuff on a fishing spot: it hurts the player and buffs the fish
## that live there. Countered by the right gear or an active element power.

@export var id: StringName
@export var display_name: String
@export var player_effect := ""
@export var fish_buff := ""
@export var counter_text := ""
## Gear ids (GameState.GEAR) that clear it.
@export var counter_gear: Array[StringName] = []
## Element whose attunement (when active) clears it; -1 = none.
@export var counter_element := -1

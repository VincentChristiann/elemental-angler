extends Node
## Autoload: gold, day counter, discovered regions, owned shops, global signals.

signal gold_changed(gold: int)
signal day_changed(day: int)
signal fish_caught(fish: FishData)

var gold := 0:
	set(v):
		gold = v
		gold_changed.emit(gold)
var day := 1:
	set(v):
		day = v
		day_changed.emit(day)
var discovered_regions: Array[StringName] = [&"coral_isles"]
var owned_shops: Array[StringName] = []
var current_region: RegionData

## Element of the equipped rod (Element.NONE for the Wooden rod).
var rod_element: int = Element.NONE
## Highest rarity the rod can hook. Milestone 1 lets every rarity through so
## all three starter fish can be caught; milestone 3 enforces the rod tiers
## (Wooden = Common ... Relic = Legendary).
var rod_max_rarity: int = Rarity.Type.EPIC
## Seconds added to every hook window (Static Snap power etc.).
var hook_window_bonus := 0.0


func _ready() -> void:
	current_region = load("res://data/regions/coral_isles.tres") as RegionData

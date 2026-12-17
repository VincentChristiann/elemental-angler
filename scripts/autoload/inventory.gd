extends Node
## Autoload: tanks (catch list), freshness and essence.

signal catch_added(record: CatchRecord)
signal essence_changed(element: int, amount: int)

var catches: Array[CatchRecord] = []
## Element.Type -> banked essence.
var essence: Dictionary = {}


func _ready() -> void:
	GameState.fish_caught.connect(_on_fish_caught)


func essence_of(element: int) -> int:
	return int(essence.get(element, 0))


func _on_fish_caught(fish: FishData) -> void:
	var record := CatchRecord.new(fish, GameState.day)
	catches.append(record)
	essence[fish.element] = essence_of(fish.element) + fish.essence_value()
	catch_added.emit(record)
	essence_changed.emit(fish.element, essence_of(fish.element))

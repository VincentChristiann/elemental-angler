class_name SeaEventData
extends Resource
## Something that happens at sea. At most one per trip. The effects of each
## option are coded in GameState.resolve_sea_event by event id and option.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Chance per trip (before region/weather modifiers).
@export var chance := 0.1
## Weather ids that multiply the chance (x2), e.g. storm in stormy weather.
@export var weather: Array[StringName] = []
## Regions that multiply the chance (x2).
@export var regions: Array[StringName] = []
@export var option_a := ""
@export var option_b := ""

class_name RegionData
extends Resource
## One world region: identity, travel requirements, bidder pool and the
## palette/shape of its generated placeholder map.

@export var id: StringName
@export var display_name: String
@export var main_element: Element.Type
@export var description: String
## Boat tier needed to sail here (0 = start region, 1 = Skiff, 2 = Sloop).
@export var unlock_boat_tier := 0
## Gold of fuel and in-game days a trip here takes (GDD: 5-40 gold, 0.5-3 days).
@export var travel_fuel := 10
@export var travel_days := 0.5
## Bidders that show up at auctions here; repeat an id to make it more common.
@export var bidder_ids: Array[StringName]
## Weather this region can roll; repeat an id to make it more common.
@export var weather: Array[StringName] = [&"clear"]
@export_group("Access")
## Rod tier (RodData.tier) needed to fish and sail here (GDD: Midnight Trench needs the Relic rod).
@export var required_rod_tier := 0
## Power id that must be unlocked (GDD: Glacier Shelf needs Frost Line).
@export var required_power: StringName
## Regions you must already have discovered (GDD: Midnight Trench needs 3).
@export var required_discovered := 0
@export_group("World map")
## Where this region sits on the world map panel (456x190 area).
@export var map_pos := Vector2(200, 100)

@export_group("Map")
## Changes the island's outline.
@export var island_seed := 0
@export var deep := Color("#1f4fa3")
@export var deep_accent := Color("#2a63c4")
@export var deep_dark := Color("#1a438c")
@export var deep_wave := Color("#3a78e8")
@export var shallow := Color("#3a78e8")
@export var shallow_accent := Color("#5b97f2")
@export var shallow_dark := Color("#3068d0")
@export var shallow_wave := Color("#6aa3f5")
@export var sand := Color("#e8d08a")
@export var sand_accent := Color("#d4ba70")
@export var sand_light := Color("#f2e0a8")
@export var ground := Color("#4fa34a")
@export var ground_light := Color("#6cc060")
@export var ground_dark := Color("#3b8238")

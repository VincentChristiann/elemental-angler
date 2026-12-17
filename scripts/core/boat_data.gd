class_name BoatData
extends Resource
## A boat tier. The boat is moored at the end of the dock in every region.

@export var id: StringName
@export var display_name: String
## 0 = Rowboat (start), 1 = Skiff, 2 = Sloop, 3 = Galleon. Regions list the
## tier they need in RegionData.unlock_boat_tier.
@export var tier: int
@export var cost: int
## Trip speed multiplier (travel days are divided by it).
@export var speed := 1.0
## Fuel units the tank holds. One unit costs 1 coin at any dock.
@export var fuel_capacity := 20
## Slots in the boat hold for bait, lures and materials.
@export var cargo_slots := 5
## Carried-fish slots (the fish tank on deck).
@export var fish_slots := 5
@export var description: String

class_name BoatData
extends Resource
## A boat tier. The boat is moored at the end of the dock in every region.

@export var id: StringName
@export var display_name: String
## 1 = Skiff (nearby regions), 2 = Sloop (ocean travel). Regions list the
## tier they need in RegionData.unlock_boat_tier.
@export var tier: int
@export var cost: int
## Extra carried-fish slots.
@export var carry_bonus := 0
@export var description: String
## Slots in the boat hold for bait, lures and materials.
@export var cargo_slots := 5

class_name RegionData
extends Resource
## One world region. Later milestones add tileset, weather table and bidder pool.

@export var id: StringName
@export var display_name: String
@export var main_element: Element.Type
## Bidders that show up at auctions here; repeat an id to make it more common.
@export var bidder_ids: Array[StringName]

class_name BidderData
extends Resource
## One bidder archetype. Add a new bidder type by dropping a .tres into
## res://data/bidders/ and listing its id in a region's bidder_ids.

## Which taste rule (GDD "Auction system" table) this archetype uses.
enum Kind { COLLECTOR, CHEF, AQUARIUM_OWNER, ALCHEMIST, NOBLE }

@export var id: StringName
@export var display_name: String
@export var kind: Kind
@export var color: Color = Color.WHITE
@export var budget_min: int = 100
@export var budget_max: int = 500
## 0 = bids early in the auction, 1 = bids late (snipes at the end of rounds).
@export_range(0.0, 1.0) var lateness: float = 0.5
## 0 = small raises, 1 = big raises.
@export_range(0.0, 1.0) var aggression: float = 0.5
## Lowest rarity this bidder bothers to attend (Alchemists: Epic and higher).
@export var min_rarity := 0
@export var description: String

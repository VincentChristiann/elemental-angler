class_name AuctionBidder
extends RefCounted
## One bidder at one auction. Valuation follows the GDD:
##   V = P_base x F x T x D x M

var data: BidderData
var budget := 0
var mood := 1.0                  # M: 0.9..1.1, random per auction
var taste := 1.0                 # T
var collection: Array[int] = []  # Collector only: elements they collect
var valuation := 0.0             # V
var max_bid := 0                 # min(V, budget)
var active := true
var last_bid := 0


func setup(p_data: BidderData, fish: FishData, freshness: float, demand: float, live: bool, cooked := false, rec: CatchRecord = null) -> void:
	data = p_data
	budget = randi_range(data.budget_min, data.budget_max)
	mood = randf_range(0.9, 1.1)
	if data.kind == BidderData.Kind.COLLECTOR:
		# One in three collectors happens to collect this fish's element.
		if randf() < 0.35:
			collection.append(fish.elements().pick_random())
		while collection.size() < 2:
			var e := randi_range(0, Element.NAMES.size() - 1)
			if e not in collection:
				collection.append(e)
	taste = taste_for(data.kind, fish, collection, live, cooked)
	if rec != null and rec.variant == &"albino" and data.kind == BidderData.Kind.COLLECTOR:
		taste *= 1.4  # collectors pay a premium for albinos
	var base := float(rec.base_value()) if rec != null else float(fish.base_price)
	valuation = base * freshness * taste * demand * mood
	max_bid = mini(int(valuation), budget)


## `cooked` (Steam Cast): Chefs pay 60% more, Aquarium Owners want a live fish
## (-60%), Collectors barely care (-10%).
static func taste_for(kind: BidderData.Kind, fish: FishData, collection_elements: Array[int], live: bool, cooked := false) -> float:
	match kind:
		BidderData.Kind.COLLECTOR:
			return (1.6 if _any_in(fish, collection_elements) else 0.8) * (0.9 if cooked else 1.0)
		BidderData.Kind.CHEF:
			var t := 0.4 if _any_in(fish, [Element.Type.TOXIC, Element.Type.VOID]) else 1.0
			return t * (0.85 if live else 1.0) * (1.6 if cooked else 1.0)  # chefs would rather not pay for a live fish
		BidderData.Kind.AQUARIUM_OWNER:
			var t := 1.3 if fish.rarity >= Rarity.Type.RARE else 1.0
			return t * (1.15 if live else 1.0) * (0.4 if cooked else 1.0)
		BidderData.Kind.ALCHEMIST:
			return 1.4 if _any_in(fish, [Element.Type.TOXIC, Element.Type.VOID]) else 1.0
		BidderData.Kind.NOBLE:
			return 2.0 if fish.rarity >= Rarity.Type.LEGENDARY else 0.5
	return 1.0


static func _any_in(fish: FishData, list: Array) -> bool:
	for e in fish.elements():
		if e in list:
			return true
	return false


## Multiply valuation (hype), keeping the budget cap.
func apply_hype(factor: float) -> void:
	valuation *= factor
	max_bid = mini(int(valuation), budget)


## A hint the player can read before bidding starts.
func interest() -> String:
	if taste >= 1.25:
		return "Eager"
	if taste >= 0.9:
		return "Interested"
	return "Lukewarm"

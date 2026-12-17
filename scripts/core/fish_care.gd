class_name FishCare
extends RefCounted
## Freshness rules for fish in tanks (Addendum 2, "Fish care and tanks").

## Freshness lost per day in each tank type: basic, aerated, temperature-controlled, element.
const TANK_NAMES: PackedStringArray = ["Basic tank", "Aerated tank", "Temperature-controlled tank", "Element tank"]
const TANK_RATES: Array[float] = [0.05, 0.03, 0.015, 0.015]
const TANK_COSTS: Array[int] = [0, 1000, 5000, 15000]
## An element tank keeps fish of its element this fresh.
const ELEMENT_TANK_RATE := 0.005
const STRESS_LOSS := 0.02
const DRAIN_LOSS := 0.01
const FEED_COST := 2
const FEED_RESTORE := 0.02
const CARRIED_LOSS := 0.05


static func is_drainer(rec: CatchRecord) -> bool:
	for e in rec.elements():
		if e == Element.Type.TOXIC or e == Element.Type.VOID:
			return true
	return false


## Does any element of `attacker` beat any element of `target` in the ring?
static func beats(attacker: CatchRecord, target: CatchRecord) -> bool:
	if is_drainer(attacker) or is_drainer(target):
		return false  # Toxic and Void ignore the ring
	for a in attacker.elements():
		for t in target.elements():
			if t in (Element.BEATS.get(a, []) as Array):
				return true
	return false


## Base daily loss for a fish in a shop tank of this type.
static func base_rate(st: ShopState, rec: CatchRecord) -> float:
	var kind := clampi(st.tank_type, 0, TANK_RATES.size() - 1)
	if kind == 3 and rec.has_element(st.tank_element):
		return ELEMENT_TANK_RATE
	return TANK_RATES[kind]


## Extra loss from tank mates: +2% if one beats this fish, +1% for each Toxic/Void neighbor.
static func neighbor_loss(rec: CatchRecord, mates: Array[CatchRecord], fed: bool) -> float:
	var loss := 0.0
	var stressed := false
	for m in mates:
		if m == rec:
			continue
		if is_drainer(m):
			loss += DRAIN_LOSS
		elif not fed and not stressed and beats(m, rec):
			stressed = true
	return loss + (STRESS_LOSS if stressed else 0.0)

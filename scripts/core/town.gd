class_name Town
extends RefCounted
## Rules for the townsfolk: who they are, stealing from them, and the island
## auction house's lots. What happened today lives in GameState.town_today().

const NAMES: PackedStringArray = ["Nia", "Bram", "Tomo", "Isla", "Kofi", "Mira", "Jun", "Pell",
	"Sefa", "Arlo", "Dina", "Obi", "Wren", "Lio", "Hana", "Cato", "Yara", "Finn", "Ama", "Rook"]
const LOTS_PER_DAY := 4
const HOUSE_FEE := 0.15          # taken when you sell through an island's auction house
const OPENING := 0.4             # opening bid as a share of the fish's base value
const CAUGHT_FINE_MIN := 40
const CAUGHT_FINE_SHARE := 0.1


## A fresh, editable copy of the name list.
static func name_pool() -> Array[String]:
	var out: Array[String] = []
	for n in NAMES:
		out.append(n)
	return out


## A stable random look for one islander.
static func look(rng: RandomNumberGenerator) -> Dictionary:
	return {"skin": rng.randi_range(0, Character.SKIN_TONES.size() - 1),
			"hair_color": rng.randi_range(0, 7), "outfit": rng.randi_range(1, 5),
			"hat": rng.randi_range(0, 5), "hair": rng.randi_range(0, 9), "body": rng.randi_range(0, 2)}


static func rng_for(region_id: StringName, salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|%s" % [region_id, GameState.day, salt])
	return rng


## A fish an islander (or the auction house) has: mostly modest ones.
static func random_catch(region_id: StringName, rng: RandomNumberGenerator, max_rarity: int) -> CatchRecord:
	var pool := FishDatabase.for_region(region_id, max_rarity)
	if pool.is_empty():
		pool = FishDatabase.for_region(region_id, Rarity.Type.LEGENDARY)
	var total := 0.0
	var weights: Array[float] = []
	for f in pool:
		weights.append(1.0 / pow(3.0, f.rarity))
		total += weights[-1]
	var roll := rng.randf() * total
	var fish: FishData = pool[-1]
	for i in pool.size():
		roll -= weights[i]
		if roll <= 0.0:
			fish = pool[i]
			break
	var rec := CatchRecord.new(fish, GameState.day)
	rec.loss = rng.randf_range(0.0, 0.15)
	return rec


## Today's fish up for sale at this island's auction house.
static func lots(region_id: StringName) -> Array[CatchRecord]:
	var rng := rng_for(region_id, "lots")
	var max_rarity := clampi(GameState.rod.tier + 1, Rarity.Type.UNCOMMON, Rarity.Type.EPIC)
	var out: Array[CatchRecord] = []
	for i in LOTS_PER_DAY:
		out.append(random_catch(region_id, rng, max_rarity))
	return out


## The islanders bidding on `rec`, each with a secret limit.
static func rivals(region_id: StringName, rec: CatchRecord) -> Array[Dictionary]:
	var ids := (GameState.regions[region_id] as RegionData).bidder_ids
	var names := name_pool()
	names.shuffle()
	var out: Array[Dictionary] = []
	for i in 3:
		var data := BidderDatabase.get_by_id(ids.pick_random())
		var b := AuctionBidder.new()
		b.setup(data, rec.fish, rec.freshness(), GameState.demand_for(region_id), false, false, rec)
		out.append({"name": "%s the %s" % [names[i], data.display_name], "data": data, "limit": b.max_bid})
	return out


static func step_for(price: int) -> int:
	return maxi(5, roundi(price * 0.08 / 5.0) * 5)


# --- Theft -----------------------------------------------------------------------

## Odds of getting away with it: better while they are busy reeling.
static func steal_chance(distracted: bool) -> float:
	return 0.85 if distracted else 0.55


## Tries to rob islander `id`. Returns the line to show.
static func rob(id: String, who: String, region_id: StringName, distracted: bool, roll: float) -> String:
	var today := GameState.town_today()
	(today["robbed"] as Array).append(id)
	if roll >= steal_chance(distracted):
		var fine := mini(GameState.gold, maxi(CAUGHT_FINE_MIN, int(GameState.gold * CAUGHT_FINE_SHARE)))
		GameState.gold -= fine
		GameState.reputation = maxf(0.0, GameState.reputation - 0.05)
		Progress.add_reputation(region_id, -5)
		if region_id not in (today["banned"] as Array).map(func(s: Variant) -> StringName: return StringName(str(s))):
			(today["banned"] as Array).append(String(region_id))
		return "%s caught you! You pay %d coins, and the auction house here bars you until tomorrow." % [who, fine]
	var rng := rng_for(region_id, "loot" + id)
	var rec := random_catch(region_id, rng, Rarity.Type.UNCOMMON)
	if rng.randf() < 0.65 and Inventory.can_carry_more():
		Inventory.add_record(rec)
		return "You slip a %s out of %s's bucket." % [rec.title(), who]
	var coins := rng.randi_range(10, 40)
	GameState.gold += coins
	return "You lift %d coins from %s's purse." % [coins, who]


static func is_banned(region_id: StringName) -> bool:
	return (GameState.town_today()["banned"] as Array).has(String(region_id))

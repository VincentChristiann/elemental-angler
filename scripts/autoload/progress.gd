extends Node
## Autoload: fishing level, the five skill trees and regional reputation (Addendum 2,
## "Player progression"). Effects are read through the small accessors below.

signal progress_changed
signal leveled_up(level: int)

const MAX_LEVEL := 50
## Each tier needs a minimum level, which keeps any tree from being maxed before level 40.
const TIER_LEVELS: Array[int] = [1, 15, 40]
const TIER_COSTS: Array[int] = [2, 4, 6]
const RESPEC_COST := 2000
const TREES: Array[StringName] = [&"line", &"sense", &"haggling", &"showmanship", &"seamanship"]
const TREE_NAMES := {
	&"line": "Line control", &"sense": "Fish sense", &"haggling": "Haggling",
	&"showmanship": "Showmanship", &"seamanship": "Seamanship",
}
## id -> [name, description]. Ids are "<tree>_<tier>".
const SKILLS := {
	&"line_1": ["Wide zone", "Wider safe zone (+12%)"],
	&"line_2": ["Steady line", "Tension spikes are 15% weaker"],
	&"line_3": ["Spare line", "The line saves one snap per cast"],
	&"sense_1": ["Quick hands", "Longer hook window (+0.05 s)"],
	&"sense_2": ["Element sense", "You feel the fish's element when it bites"],
	&"sense_3": ["Keen eye", "You spot a fish's variant when it bites"],
	&"haggling_1": ["Sharp tongue", "Bidders raise 2% faster"],
	&"haggling_2": ["Hard bargain", "Final prices +5%"],
	&"haggling_3": ["Closer", "A top bid within 10% of your reserve still sells"],
	&"showmanship_1": ["Stage presence", "Hype actions are 25% stronger"],
	&"showmanship_2": ["Crowd pleaser", "Bigger crowds (+10% arrivals)"],
	&"showmanship_3": ["Headliner", "One extra bidder at every auction"],
	&"seamanship_1": ["Fair winds", "Boats are 10% faster"],
	&"seamanship_2": ["Thrifty", "15% less fuel used"],
	&"seamanship_3": ["Sea legs", "Bad sea events are half as likely"],
}
const RANK_NAMES: PackedStringArray = ["Stranger", "Known", "Trusted", "Famous", "Legend"]
## Reputation points needed for each rank.
const RANK_POINTS: Array[int] = [0, 100, 300, 800, 2000]

var level := 1
var xp := 0
var skill_points := 1
var skills: Array[StringName] = []
## region id -> reputation points
var reputation: Dictionary = {}


func _ready() -> void:
	reset()


func reset() -> void:
	level = 1
	xp = 0
	skill_points = 1
	skills.clear()
	reputation = {}
	progress_changed.emit()


# --- XP and levels ---------------------------------------------------------------

static func xp_for_level(l: int) -> int:
	return 50 + 25 * l


func xp_to_next() -> int:
	return xp_for_level(level)


func gain_xp(amount: int) -> void:
	if amount <= 0 or level >= MAX_LEVEL:
		return
	xp += amount
	while level < MAX_LEVEL and xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		skill_points += 1
		leveled_up.emit(level)
		GameState.notice.emit("Fishing level %d! You have %d skill point%s." % [level, skill_points, "" if skill_points == 1 else "s"])
	if level >= MAX_LEVEL:
		xp = 0
	progress_changed.emit()


const FISH_XP: Array[int] = [6, 14, 35, 90, 220, 600]


func on_catch(rec: CatchRecord) -> void:
	var v := sqrt(maxf(rec.variant_data().price_mult, 1.0))
	gain_xp(roundi(float(FISH_XP[clampi(rec.fish.rarity, 0, FISH_XP.size() - 1)]) * v))


func on_sale(region_id: StringName, price: int) -> void:
	gain_xp(maxi(1, price / 12))
	add_reputation(region_id, mini(60, 5 + price / 25))


func on_failed_auction(region_id: StringName) -> void:
	add_reputation(region_id, -3)


# --- Skills ----------------------------------------------------------------------

func has_skill(id: StringName) -> bool:
	return id in skills


static func skill_id(tree: StringName, tier: int) -> StringName:
	return StringName("%s_%d" % [tree, tier])


## "" if you can learn it now, else why not.
func why_locked(id: StringName) -> String:
	if has_skill(id):
		return "Learned"
	var parts := String(id).rsplit("_", true, 1)
	var tier := int(parts[1])
	if tier > 1 and not has_skill(skill_id(StringName(parts[0]), tier - 1)):
		return "Learn tier %d first" % (tier - 1)
	if level < TIER_LEVELS[tier - 1]:
		return "Needs level %d" % TIER_LEVELS[tier - 1]
	if skill_points < TIER_COSTS[tier - 1]:
		return "Needs %d points" % TIER_COSTS[tier - 1]
	return ""


func learn(id: StringName) -> bool:
	if not SKILLS.has(id) or why_locked(id) != "":
		return false
	var tier := int(String(id).rsplit("_", true, 1)[1])
	skill_points -= TIER_COSTS[tier - 1]
	skills.append(id)
	progress_changed.emit()
	GameState.notice.emit("Learned %s." % SKILLS[id][0])
	return true


## Refund every skill for a fee.
func respec() -> bool:
	if skills.is_empty() or GameState.gold < RESPEC_COST:
		return false
	GameState.gold -= RESPEC_COST
	for id in skills:
		var tier := int(String(id).rsplit("_", true, 1)[1])
		skill_points += TIER_COSTS[tier - 1]
	skills.clear()
	progress_changed.emit()
	return true


# --- Skill effects ---------------------------------------------------------------

func zone_mult() -> float:
	return 1.12 if has_skill(&"line_1") else 1.0


func spike_mult() -> float:
	return 0.85 if has_skill(&"line_2") else 1.0


func hook_bonus() -> float:
	return 0.05 if has_skill(&"sense_1") else 0.0


func raise_bonus() -> float:
	return 0.02 if has_skill(&"haggling_1") else 0.0


func price_mult() -> float:
	return 1.05 if has_skill(&"haggling_2") else 1.0


func hype_mult() -> float:
	return 1.25 if has_skill(&"showmanship_1") else 1.0


func crowd_bonus_skill() -> float:
	return 0.1 if has_skill(&"showmanship_2") else 0.0


func extra_bidders() -> int:
	return 1 if has_skill(&"showmanship_3") else 0


func speed_mult() -> float:
	return 1.1 if has_skill(&"seamanship_1") else 1.0


func fuel_mult() -> float:
	return 0.85 if has_skill(&"seamanship_2") else 1.0


func bad_event_mult() -> float:
	return 0.5 if has_skill(&"seamanship_3") else 1.0


# --- Regional reputation ---------------------------------------------------------

func rep_points(region_id: StringName) -> int:
	return int(reputation.get(region_id, 0))


func add_reputation(region_id: StringName, points: int) -> void:
	var before := rank(region_id)
	reputation[region_id] = maxi(0, rep_points(region_id) + points)
	var after := rank(region_id)
	if after > before and GameState.regions.has(region_id):
		GameState.notice.emit("You are now %s in %s!" % [RANK_NAMES[after], GameState.regions[region_id].display_name])
	progress_changed.emit()


func rank(region_id: StringName) -> int:
	var pts := rep_points(region_id)
	var r := 0
	for i in RANK_POINTS.size():
		if pts >= RANK_POINTS[i]:
			r = i
	return r


func rank_name(region_id: StringName) -> String:
	return RANK_NAMES[rank(region_id)]


## Known +10%, Trusted +20%, Famous +30%, Legend +40% crowd in that region.
func crowd_bonus(region_id: StringName) -> float:
	return 0.1 * float(rank(region_id))


## Trusted and above get 10% off shop upgrades there.
func upgrade_discount(region_id: StringName) -> float:
	return 0.1 if rank(region_id) >= 2 else 0.0


func famous_bidders(region_id: StringName) -> bool:
	return rank(region_id) >= 3


func title(region_id: StringName) -> String:
	if rank(region_id) >= 4 and GameState.regions.has(region_id):
		return "Legend of %s" % GameState.regions[region_id].display_name
	return ""

class_name Story
## The Coral Isles chapter: who lives there, how they warm to you, and what it
## takes to ring the Bell of Tides. State lives in GameState.story (saved).

const PER_HEART := 100
const MAX_HEARTS := 8
const TALK_POINTS := 25
const GIFT_POINTS := {"love": 80, "like": 45, "fine": 20, "no": -10}
const KNOT_PRICE := 150
const LOAN := 500
const FUND_GOAL := 600
## What the island asks you to give back to the sea.
const OFFERINGS := {&"ripple_guppy": 5, &"reef_wrasse": 2, &"tidecaller_turtle": 1}
const REGION := &"coral_isles"

const PEOPLE := {
	&"bram": {"name": "Old Bram", "look": {"skin": 1, "hair_color": 6, "outfit": 4, "hat": 2, "hair": 2, "body": 2},
		"love": [&"reef_wrasse"], "like": [&"ripple_guppy"], "no": [], "cooked": "love"},
	&"nerissa": {"name": "Nerissa", "look": {"skin": 1, "hair_color": 7, "outfit": 5, "hat": 3, "hair": 7, "body": 0},
		"love": [&"pearl_octopus"], "like": [&"reef_wrasse", &"tidecaller_turtle"], "no": [], "cooked": "fine"},
	&"sallow": {"name": "Mr. Sallow", "look": {"skin": 0, "hair_color": 6, "outfit": 4, "hat": 0, "hair": 4, "body": 0},
		"love": [], "like": [], "no": [], "cooked": "fine"},
}


static func state() -> Dictionary:
	var s := GameState.story
	for k: String in ["points", "seen", "talked", "gifted", "offered", "met"]:
		if not s.has(k):
			s[k] = {}
	return s


static func flag(k: String) -> bool:
	return bool(state().get(k, false))


static func raise(k: String) -> void:
	state()[k] = true
	SaveSystem.request_save()


static func points(id: StringName) -> int:
	return int((state()["points"] as Dictionary).get(String(id), 0))


static func hearts(id: StringName) -> int:
	return clampi(points(id) / PER_HEART, 0, MAX_HEARTS)


static func warm(id: StringName, by: int) -> void:
	state()["points"][String(id)] = clampi(points(id) + by, 0, MAX_HEARTS * PER_HEART)


static func seen(id: StringName) -> int:
	return int((state()["seen"] as Dictionary).get(String(id), 0))


## The next friendship scene is waiting when you have the hearts for it.
static func scene_ready(id: StringName) -> bool:
	return StoryText.SCENES.has(id) and seen(id) < (StoryText.SCENES[id] as Array).size() \
			and hearts(id) >= (seen(id) + 1) * 2


static func talked_today(id: StringName) -> bool:
	return int((state()["talked"] as Dictionary).get(String(id), -1)) == GameState.day


static func gifted_today(id: StringName) -> bool:
	return int((state()["gifted"] as Dictionary).get(String(id), -1)) == GameState.day


static func chat(id: StringName) -> void:
	if not talked_today(id):
		state()["talked"][String(id)] = GameState.day
		warm(id, TALK_POINTS)


static func taste(id: StringName, rec: CatchRecord) -> String:
	var who: Dictionary = PEOPLE[id]
	if rec.cooked:
		return who["cooked"]
	for kind: String in ["love", "like", "no"]:
		if rec.fish.id in who[kind]:
			return kind
	return "fine"


## One present a day. Returns what they say.
static func give(id: StringName, rec: CatchRecord) -> String:
	if gifted_today(id):
		return "One present a day is plenty. Keep it for tomorrow."
	var how := taste(id, rec)
	state()["gifted"][String(id)] = GameState.day
	Inventory.remove_catch(rec)
	warm(id, GIFT_POINTS[how])
	return StoryText.THANKS[id][how]


## Fish you are carrying, one of each kind (for gifts and offerings).
static func carried_kinds() -> Array[CatchRecord]:
	var out: Array[CatchRecord] = []
	var had := {}
	for r in Inventory.catches:
		var k := "%s%s" % [r.fish.id, "c" if r.cooked else ""]
		if r.shop_key == "" and not had.has(k):
			had[k] = true
			out.append(r)
	return out


# --- courting ---

static func can_court() -> bool:
	return hearts(&"nerissa") >= 6 and seen(&"nerissa") >= 2 and not flag("courting")


static func give_knot() -> bool:
	if not can_court() or GameState.gold < KNOT_PRICE:
		return false
	GameState.gold -= KNOT_PRICE
	raise("courting")
	return true


static func has_house() -> bool:
	return GameState.homes.values().any(func(h: Dictionary) -> bool:
		return str(h.get("kind", "")) == "house" and Housing.built(h))


## Why you can't propose yet ("" = you can).
static func propose_blocker() -> String:
	if not flag("courting"):
		return "You're not courting."
	if hearts(&"nerissa") < MAX_HEARTS or seen(&"nerissa") < 4:
		return "Not yet. Get to know each other (8 hearts)."
	if not flag("bell"):
		return "\"Ask me when the bell rings.\""
	if not has_house():
		return "\"And live where? Build a house first.\""
	return ""


# --- the bell ---

static func offered(fish_id: StringName) -> int:
	return int((state()["offered"] as Dictionary).get(String(fish_id), 0))


static func wants(rec: CatchRecord) -> bool:
	return offered(rec.fish.id) < int(OFFERINGS.get(rec.fish.id, 0))


static func offer(rec: CatchRecord) -> bool:
	if not wants(rec):
		return false
	state()["offered"][String(rec.fish.id)] = offered(rec.fish.id) + 1
	Inventory.remove_catch(rec)
	SaveSystem.request_save()
	return true


static func offerings_done() -> bool:
	return OFFERINGS.keys().all(func(k: StringName) -> bool: return offered(k) >= int(OFFERINGS[k]))


static func fund() -> int:
	return int(state().get("fund", 0))


## The islanders bid on your fish for the bell. Returns the bidding, line by line.
static func charity(rec: CatchRecord, rng: RandomNumberGenerator) -> Array:
	var price := maxi(10, roundi(rec.base_value() * rng.randf_range(1.5, 2.3)))
	var lines := [["", "Lot: one %s, for the Bell of Tides. Who'll start?" % rec.title()]]
	lines.append(["Nerissa", "%d! And not a coin more. ...Probably." % roundi(price * 0.5)])
	lines.append(["Fisher", "%d, and I'm not even hungry." % roundi(price * 0.75)])
	lines.append(["Old Bram", "%d. Going once. Going twice. Sold, to the island." % price])
	Inventory.remove_catch(rec)
	state()["fund"] = mini(FUND_GOAL, fund() + price)
	lines.append(["", "The bell fund stands at %d of %d coins." % [fund(), FUND_GOAL]])
	SaveSystem.request_save()
	return lines


static func bond_done() -> bool:
	return seen(&"bram") >= 4


static func can_ring() -> bool:
	return not flag("bell") and offerings_done() and fund() >= FUND_GOAL and bond_done()


## The next thing to do, for the bell panel and the journal.
static func hint() -> String:
	if flag("bell"):
		return "The Bell of Tides rings again."
	var parts := PackedStringArray()
	for k: StringName in OFFERINGS:
		parts.append("%s %d/%d" % [FishDatabase.get_by_id(k).display_name, offered(k), int(OFFERINGS[k])])
	return "Offerings: %s\nCharity auction: %d/%d coins\nBram's trust: %d of 8 hearts" % [", ".join(parts), fund(), FUND_GOAL, hearts(&"bram")]

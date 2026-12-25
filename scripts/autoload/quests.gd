extends Node
## Autoload: the six-chapter main story, Captain Marlow's five contests, and the
## generated side quests (Addendum 2, "Story and quests"). Quests give Fish Coins,
## XP, reputation and sometimes Gems. Everything is skippable except the main story,
## which no rival contest or side quest ever blocks.

signal quests_changed
## A story beat or contest offer that needs an answer: {"title", "text", "accept", "skip"}.
signal prompt_shown(prompt: Dictionary)

const REGION_ORDER: Array[StringName] = [&"coral_isles", &"ember_coast", &"mangrove_delta", &"storm_archipelago", &"glacier_shelf", &"midnight_trench"]
const MAX_ACTIVE_SIDE := 4
const SIDE_PER_REGION := 9
const CONTEST_HOURS := 12.0

## Chapters: id, region, title, the story beat, an objective and its reward.
const CHAPTERS: Array[Dictionary] = [
	{"region": &"coral_isles", "title": "A broken rod and a rumor",
		"text": "Old Bram, once an auctioneer, hands you a cracked rod. 'Sell a fish here, then follow the rumor: the Prism Kraken holds every element.'",
		"goal": {"kind": "sell", "count": 1}, "goal_text": "Sell a fish at auction in Coral Isles",
		"reward": {"coins": 300, "essence_start": 50}, "reward_text": "300 coins for your first shop, 50 essence of your starting element"},
	{"region": &"ember_coast", "title": "The fishers' guild",
		"text": "A fishers' guild offers a map fragment if you can prove yourself on the Ember Coast.",
		"goal": {"kind": "catch_element", "element": Element.Type.FIRE, "count": 3}, "goal_text": "Land 3 Fire fish at Ember Coast",
		"reward": {"crystal": Element.Type.FIRE, "discover": &"mangrove_delta"}, "reward_text": "A Fire essence crystal and a chart of Mangrove Delta"},
	{"region": &"mangrove_delta", "title": "A cure from the mud",
		"text": "A healer needs rare Toxic fish for a cure. Alchemists will pay well for whatever is left.",
		"goal": {"kind": "catch_element", "element": Element.Type.TOXIC, "count": 3}, "goal_text": "Land 3 Toxic fish at Mangrove Delta",
		"reward": {"rep": 150, "alchemists": true, "discover": &"storm_archipelago"}, "reward_text": "Reputation, Alchemist bidders in every region, a chart of the Storm Archipelago"},
	{"region": &"storm_archipelago", "title": "The storm barrier",
		"text": "A wall of lightning blocks the way north. The old sloop captains say the Lightning fish feed it.",
		"goal": {"kind": "catch_element", "element": Element.Type.LIGHTNING, "count": 3}, "goal_text": "Land 3 Lightning fish at Storm Archipelago",
		"reward": {"boat_upgrade": &"speed", "crystal": Element.Type.LIGHTNING, "discover": &"glacier_shelf"}, "reward_text": "A free engine upgrade, a Lightning crystal and a chart of Glacier Shelf"},
	{"region": &"glacier_shelf", "title": "The frozen ship",
		"text": "Somewhere in the ice lies the ship of the first angler. Its log points to the Midnight Trench.",
		"goal": {"kind": "catch_element", "element": Element.Type.ICE, "count": 3}, "goal_text": "Land 3 Ice fish at Glacier Shelf",
		"reward": {"crystal": Element.Type.ICE, "discover": &"midnight_trench"}, "reward_text": "An Ice crystal and the route to the Midnight Trench"},
	{"region": &"midnight_trench", "title": "The Kraken's last clue",
		"text": "In the lightless deep, one clue remains. Land a creature of the Void and the Prism Kraken will answer.",
		"goal": {"kind": "catch_element", "element": Element.Type.VOID, "count": 1}, "goal_text": "Land a Void fish at the Midnight Trench",
		"reward": {"prism_rod": true, "final_event": true}, "reward_text": "The Prism Rod and the final event: a Prism Tide"},
]

## Captain Marlow's contests (one per region after the first chapter's clue).
const RIVAL: Array[Dictionary] = [
	{"region": &"coral_isles", "title": "Captain Marlow: the price duel",
		"text": "Marlow sneers at your reserves. 'Sell any fish for 200 coins or more before tomorrow ends, and I'll eat my hat!'",
		"goal": {"kind": "sell_price", "price": 200}, "days": 2.0, "rep": 40, "bait": 3},
	{"region": &"ember_coast", "title": "Captain Marlow: the quick catch",
		"text": "Marlow has a shop on the same pier. 'Land four fish at this coast within half a day, if you can!'",
		"goal": {"kind": "catch", "count": 4}, "days": 0.5, "rep": 50, "bait": 3},
	{"region": &"mangrove_delta", "title": "Captain Marlow: the rare haul",
		"text": "'Anyone can sell a guppy. Show me an Uncommon-or-better fish before two days are out.'",
		"goal": {"kind": "catch_rarity", "rarity": Rarity.Type.UNCOMMON}, "days": 2.0, "rep": 60, "bait": 4},
	{"region": &"storm_archipelago", "title": "Captain Marlow: the storm sale",
		"text": "'I undercut every reserve in the archipelago. Beat me: sell for 600 coins before the week is out.'",
		"goal": {"kind": "sell_price", "price": 600}, "days": 3.0, "rep": 70, "bait": 4},
	{"region": &"glacier_shelf", "title": "Captain Marlow: the last contest",
		"text": "'One last duel, angler. A Rare catch on the ice within two days, and the Kraken's trail is yours.'",
		"goal": {"kind": "catch_rarity", "rarity": Rarity.Type.RARE}, "days": 2.0, "rep": 90, "bait": 5},
]

## Story progress: chapters completed (0-6) and the current chapter's counter.
var chapter := 0
var chapter_progress := 0
var ended := false
## The last chapter whose story beat was shown (-1 = none yet).
var announced := -1
var ng_plus := 0
var alchemists_unlocked := false
## Rival states by encounter index: "" (not offered) / "offered" / "active" / "won" / "lost" / "skipped".
var rival_state: Array[String] = ["", "", "", "", ""]
var rival_deadline := 0.0
var rival_progress := 0
## Side quests by id: {"state": "active"/"done"/"failed", "progress", "deadline", "score"...}.
var side: Dictionary = {}
var _side_defs: Dictionary = {}


func _ready() -> void:
	Inventory.catch_added.connect(on_catch)
	GameState.region_changed.connect(func(_r: RegionData) -> void: check_offers())
	GameState.day_changed.connect(func(_d: int) -> void:
		check_deadlines()
		check_offers())
	reset()


func reset() -> void:
	chapter = 0
	chapter_progress = 0
	ended = false
	announced = -1
	ng_plus = 0
	alchemists_unlocked = false
	rival_state = ["", "", "", "", ""]
	rival_deadline = 0.0
	rival_progress = 0
	side = {}
	_side_defs = {}
	for r in REGION_ORDER:
		for q in _gen_side(r):
			_side_defs[q["id"]] = q
	quests_changed.emit()


func _now() -> float:
	return float(GameState.day) + GameState.time_of_day


# --- Rewards ----------------------------------------------------------------------

## coins, gems, xp, rep {region: n} or rep (current region), bait {id: n}, hint, plus story extras.
func give(r: Dictionary, region_id: StringName = &"") -> String:
	var parts: PackedStringArray = []
	var rid: StringName = region_id if region_id != &"" else GameState.current_region.id
	if r.has("coins"):
		GameState.gold += int(r["coins"])
		parts.append("%d coins" % int(r["coins"]))
	if r.has("gems"):
		GameState.gems += int(r["gems"])
		parts.append("%d Gems" % int(r["gems"]))
	if r.has("xp"):
		Progress.gain_xp(int(r["xp"]))
		parts.append("%d XP" % int(r["xp"]))
	if r.has("rep"):
		Progress.add_reputation(rid, int(r["rep"]))
		parts.append("%d reputation" % int(r["rep"]))
	if r.has("bait"):
		var bid: StringName = r["bait_id"] if r.has("bait_id") else &"marlow_bait"
		GameState.add_bait(bid, int(r["bait"]))
		parts.append("%d %s" % [int(r["bait"]), GameState.bait_data(bid).display_name.to_lower()])
	if r.has("essence_start"):
		var el: int = int(GameState.character.get("element", Element.Type.WATER))
		Inventory._add_essence(el, float(r["essence_start"]))
	if r.has("crystal"):
		GameState.crystals[int(r["crystal"])] = int(GameState.crystals.get(int(r["crystal"]), 0)) + 1
	if r.has("discover"):
		GameState.discover_region(r["discover"])
	if r.has("boat_upgrade"):
		GameState.boat_upgrades[r["boat_upgrade"]] = mini(3, GameState.boat_upgrade(r["boat_upgrade"]) + 1)
	if r.get("alchemists", false):
		alchemists_unlocked = true
	if r.get("prism_rod", false):
		GameState.grant_rod(5)
	if r.get("final_event", false):
		WorldState.prism_tide_until = WorldState.now() + WorldState.PRISM_TIDE_DAYS
		ended = true
	if r.get("hint", false):
		Crafting.give_hint()
	GameState.equipment_changed.emit()
	return ", ".join(parts)


# --- Main story ---------------------------------------------------------------------

func current_chapter() -> Dictionary:
	return CHAPTERS[chapter] if chapter < CHAPTERS.size() else {}


## The chapter's goal only counts while you are in its region.
func _in_chapter_region() -> bool:
	var c := current_chapter()
	return not c.is_empty() and GameState.current_region.id == c["region"]


func on_catch(rec: CatchRecord) -> void:
	if _in_chapter_region():
		var g: Dictionary = current_chapter()["goal"]
		match g["kind"]:
			"catch_element":
				if rec.has_element(int(g["element"])):
					_story_step()
	_rival_catch(rec)
	_side_catch(rec)


func on_sale(region_id: StringName, price: int, rec: CatchRecord = null) -> void:
	var c := current_chapter()
	if not c.is_empty() and region_id == c["region"] and c["goal"]["kind"] == "sell":
		_story_step()
	_rival_sale(region_id, price)
	_side_sale(region_id, price, rec)


func _story_step() -> void:
	chapter_progress += 1
	var g: Dictionary = current_chapter()["goal"]
	if chapter_progress >= int(g["count"]):
		complete_chapter()
	else:
		quests_changed.emit()


func complete_chapter() -> void:
	var c := current_chapter()
	if c.is_empty():
		return
	var got := give(c["reward"], c["region"])
	GameState.notice.emit("Chapter %d complete: %s. %s" % [chapter + 1, c["title"], got if got != "" else c["reward_text"]])
	chapter += 1
	chapter_progress = 0
	if chapter < CHAPTERS.size():
		var nxt: Dictionary = CHAPTERS[chapter]
		if GameState.regions.has(nxt["region"]):
			GameState.discover_region(nxt["region"])
	else:
		ended = true
		prompt_shown.emit({"title": "The Prism Kraken", "text": "You hold the Prism Rod. The Kraken stirs in a rising Prism Tide. After the ending you can begin New Game Plus with harder fish.", "accept": "Onward", "skip": ""})
	quests_changed.emit()
	check_offers()


# --- Captain Marlow -----------------------------------------------------------------

func rival_active_in(region_id: StringName) -> bool:
	for i in RIVAL.size():
		if rival_state[i] == "active" and RIVAL[i]["region"] == region_id:
			return true
	return false


func _active_rival() -> int:
	for i in RIVAL.size():
		if rival_state[i] == "active":
			return i
	return -1


## Shows the current chapter's story beat once, when you are in its region.
func announce_chapter() -> void:
	var c := current_chapter()
	if c.is_empty() or announced >= chapter or not _in_chapter_region():
		return
	announced = chapter
	prompt_shown.emit({"title": "Chapter %d: %s" % [chapter + 1, c["title"]], "text": "%s\n\nGoal: %s.\nReward: %s." % [c["text"], c["goal_text"], c["reward_text"]], "accept": "Onward", "skip": ""})
	quests_changed.emit()


## Offers the contest for this region once its chapter has been reached.
func check_offers() -> void:
	announce_chapter()
	if _active_rival() >= 0:
		return
	for i in RIVAL.size():
		if rival_state[i] == "" and RIVAL[i]["region"] == GameState.current_region.id and chapter >= maxi(i, 1):
			rival_state[i] = "offered"
			prompt_shown.emit({"title": RIVAL[i]["title"], "text": RIVAL[i]["text"], "accept": "Accept the contest", "skip": "Skip (forfeit the prize)", "rival": i})
			quests_changed.emit()
			return


func answer_rival(i: int, accept: bool) -> void:
	if i < 0 or i >= RIVAL.size() or rival_state[i] != "offered":
		return
	if accept and _active_rival() < 0:
		rival_state[i] = "active"
		rival_deadline = _now() + float(RIVAL[i]["days"])
		rival_progress = 0
		GameState.notice.emit("Contest started! %d days to win." % int(ceili(float(RIVAL[i]["days"]))) if float(RIVAL[i]["days"]) >= 1.0 else "Contest started! Half a day to win.")
	else:
		rival_state[i] = "skipped"
		GameState.notice.emit("You skip Marlow's challenge. The main story is unaffected.")
	quests_changed.emit()


func _rival_win(i: int) -> void:
	rival_state[i] = "won"
	var got := give({"rep": RIVAL[i]["rep"], "bait": RIVAL[i]["bait"]}, RIVAL[i]["region"])
	GameState.notice.emit("You beat Captain Marlow! %s" % got)
	quests_changed.emit()


func _rival_catch(rec: CatchRecord) -> void:
	var i := _active_rival()
	if i < 0 or GameState.current_region.id != RIVAL[i]["region"]:
		return
	var g: Dictionary = RIVAL[i]["goal"]
	if g["kind"] == "catch":
		rival_progress += 1
		if rival_progress >= int(g["count"]):
			_rival_win(i)
	elif g["kind"] == "catch_rarity" and rec.fish.rarity >= int(g["rarity"]):
		_rival_win(i)


func _rival_sale(region_id: StringName, price: int) -> void:
	var i := _active_rival()
	if i < 0 or region_id != RIVAL[i]["region"]:
		return
	var g: Dictionary = RIVAL[i]["goal"]
	if g["kind"] == "sell_price" and price >= int(g["price"]):
		_rival_win(i)


## Losing only costs a day.
func check_deadlines() -> void:
	var i := _active_rival()
	if i >= 0 and _now() >= rival_deadline:
		rival_state[i] = "lost"
		GameState.notice.emit("Marlow wins this round. You lose a day licking your wounds.")
		quests_changed.emit()
		GameState.advance_days(1.0)
	for id: String in side.keys():
		var s: Dictionary = side[id]
		if s["state"] == "active" and s.has("deadline") and _now() >= float(s["deadline"]):
			s["state"] = "failed"
			GameState.notice.emit("Quest failed: %s." % _side_defs[StringName(id)]["title"])
			quests_changed.emit()


# --- Side quests --------------------------------------------------------------------

func _gen_side(region_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fish := FishDatabase.for_region(region_id, Rarity.Type.MYTHIC)
	if fish.is_empty():
		return out
	var tier := REGION_ORDER.find(region_id)
	var variants: Array[StringName] = [&"giant", &"albino", &"golden"]
	var next_region: StringName = REGION_ORDER[(tier + 1) % REGION_ORDER.size()]
	var coin_base := 80 + 70 * tier
	for i in 3:  # fetch: a named variant for an NPC
		var f: FishData = fish[(i * 2) % fish.size()]
		var v: StringName = variants[i]
		out.append({"id": StringName("%s_fetch_%d" % [region_id, i]), "region": region_id, "kind": "fetch", "fish": f.id, "variant": v,
			"title": "A %s %s for the dockhand" % [v, f.display_name] if i == 0 else "%s %s wanted" % [String(v).capitalize(), f.display_name],
			"text": "Catch a %s %s and bring it in." % [v, f.display_name],
			"reward": {"coins": coin_base * (2 + i), "xp": 30 + 20 * i, "rep": 20 + 10 * i, "gems": 5 + i * 2 if i > 0 else 0}})
	for i in 3:  # delivery: bring fish to another region before it spoils
		var f: FishData = fish[(i * 3 + 1) % fish.size()]
		out.append({"id": StringName("%s_delivery_%d" % [region_id, i]), "region": region_id, "kind": "delivery", "fish": f.id, "to": next_region,
			"min_fresh": 0.7 - 0.05 * i, "days": 3.0 + i,
			"title": "Deliver a %s to %s" % [f.display_name, GameState.regions[next_region].display_name],
			"text": "Carry a %s (freshness %d%%+) to %s within %d days, then hand it over in the quest journal." % [f.display_name, roundi((0.7 - 0.05 * i) * 100.0), GameState.regions[next_region].display_name, 3 + i],
			"reward": {"coins": coin_base * (2 + i), "xp": 40 + 20 * i, "rep": 25 + 10 * i, "gems": 6 if i == 2 else 0}})
	var kinds: Array[String] = ["variety", "rarity", "weight"]
	var targets: Array[int] = [3, 5, 8]
	for i in 3:  # contest: score over 12 in-game hours
		out.append({"id": StringName("%s_contest_%d" % [region_id, i]), "region": region_id, "kind": "contest", "score_kind": kinds[i], "target": targets[i],
			"title": "%s tournament" % kinds[i].capitalize(),
			"text": {"variety": "Catch %d different species within 12 hours.", "rarity": "Score %d rarity points within 12 hours (Common 1, Uncommon 2, ... Mythic 6).", "weight": "Land %d kg of fish within 12 hours (each fish counts to the nearest kilogram)."}[kinds[i]] % targets[i],
			"reward": {"coins": coin_base * 3, "xp": 60, "rep": 40, "gems": 8 if i == 1 else 0}})
	return out


func side_defs_for(region_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in _side_defs:
		if _side_defs[id]["region"] == region_id:
			out.append(_side_defs[id])
	return out


func side_state(id: StringName) -> String:
	return str((side.get(String(id), {}) as Dictionary).get("state", ""))


func active_side_count() -> int:
	var n := 0
	for id: String in side:
		if side[id]["state"] == "active":
			n += 1
	return n


func accept_side(id: StringName) -> bool:
	var d: Dictionary = _side_defs.get(id, {})
	if d.is_empty() or side_state(id) in ["active", "done"] or active_side_count() >= MAX_ACTIVE_SIDE:
		return false
	if d["region"] != GameState.current_region.id:
		return false
	var s := {"state": "active", "progress": 0, "start": _now()}
	if d["kind"] == "delivery":
		s["deadline"] = _now() + float(d["days"])
	elif d["kind"] == "contest":
		s["deadline"] = _now() + CONTEST_HOURS / 24.0
		s["species"] = []
		s["score"] = 0
	side[String(id)] = s
	quests_changed.emit()
	return true


func abandon_side(id: StringName) -> void:
	side.erase(String(id))
	quests_changed.emit()


func _finish_side(id: StringName) -> void:
	var d: Dictionary = _side_defs[id]
	side[String(id)]["state"] = "done"
	var got := give(d["reward"], d["region"])
	GameState.notice.emit("Quest complete: %s. %s" % [d["title"], got])
	quests_changed.emit()


func _side_catch(rec: CatchRecord) -> void:
	for id: String in side.keys():
		var s: Dictionary = side[id]
		if s["state"] != "active":
			continue
		var d: Dictionary = _side_defs[StringName(id)]
		if d["region"] != GameState.current_region.id:
			continue
		if d["kind"] == "fetch" and rec.fish.id == d["fish"] and rec.variant == d["variant"]:
			_finish_side(StringName(id))
		elif d["kind"] == "contest":
			if _now() >= float(s["deadline"]):
				continue
			var sp: Array = s["species"]
			if rec.fish.id not in sp:
				sp.append(rec.fish.id)
			match d["score_kind"]:
				"variety":
					s["score"] = sp.size()
				"rarity":
					s["score"] = int(s["score"]) + rec.fish.rarity + 1
				"weight":
					s["score"] = int(s["score"]) + maxi(1, roundi(rec.weight_kg()))
			if int(s["score"]) >= int(d["target"]):
				_finish_side(StringName(id))
			else:
				quests_changed.emit()


func _side_sale(_region_id: StringName, _price: int, _rec: CatchRecord) -> void:
	pass


## Hand a fish over for a delivery quest (you must be in the destination region).
func deliver(id: StringName) -> String:
	var d: Dictionary = _side_defs.get(id, {})
	if d.is_empty() or side_state(id) != "active" or d["kind"] != "delivery":
		return "Not an active delivery."
	if GameState.current_region.id != d["to"]:
		return "Bring it to %s first." % GameState.regions[d["to"]].display_name
	for r in Inventory.catches:
		if r.fish.id == d["fish"] and r.freshness() >= float(d["min_fresh"]) and not r.is_shipping():
			Inventory.remove_catch(r)
			_finish_side(id)
			return "Delivered!"
	return "You need a %s that is still at least %d%% fresh." % [FishDatabase.get_by_id(d["fish"]).display_name, roundi(float(d["min_fresh"]) * 100.0)]


# --- New Game Plus --------------------------------------------------------------------

func can_start_ng_plus() -> bool:
	return ended and chapter >= CHAPTERS.size()


## Restart the story with harder fish. You keep your gear, gold and levels.
func start_ng_plus() -> bool:
	if not can_start_ng_plus():
		return false
	ng_plus += 1
	chapter = 0
	chapter_progress = 0
	ended = false
	announced = -1
	rival_state = ["", "", "", "", ""]
	rival_deadline = 0.0
	side.clear()
	GameState.notice.emit("New Game Plus %d: the fish are tougher. The story begins again." % ng_plus)
	quests_changed.emit()
	check_offers()
	return true


## Fish take longer to reel in during New Game Plus (+20% per run).
func reel_difficulty() -> float:
	return 1.0 + 0.2 * float(ng_plus)

extends Node
## Autoload: JSON save/load. Autosaves shortly after anything meaningful
## changes (catches, sales, purchases, travel), every 30 s, and on quit.

const SAVE_VERSION := 1

## Tests switch this off so they never read or write the player's save.
var enabled := true
var save_path := "user://save.json"
## Where the player stood when the loaded save was written (Vector2.INF = none).
var loaded_player_pos := Vector2.INF
## Real seconds since the loaded save was written (hired auctioneers sell for up to 8 hours of it).
var offline_seconds := 0.0

var _debounce: Timer


func _ready() -> void:
	_debounce = Timer.new()
	_debounce.one_shot = true
	_debounce.wait_time = 0.5
	_debounce.timeout.connect(save_game)
	add_child(_debounce)
	var periodic := Timer.new()
	periodic.wait_time = 30.0
	periodic.autostart = true
	periodic.timeout.connect(request_save)
	add_child(periodic)

	GameState.fish_caught.connect(func(_f: FishData) -> void: request_save())
	GameState.auction_finished.connect(func(_s: AuctionSale) -> void: request_save())
	GameState.shops_changed.connect(request_save)
	GameState.equipment_changed.connect(request_save)
	GameState.powers_changed.connect(request_save)
	GameState.region_changed.connect(func(_r: RegionData) -> void: request_save())
	Inventory.tanks_changed.connect(request_save)


func _notification(what: int) -> void:
	# A phone may kill the app in the background without ever asking it to close.
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and enabled:
		save_game()


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(save_path)


func request_save() -> void:
	if enabled and _debounce.is_stopped():
		_debounce.start()


func save_game() -> bool:
	var catches: Array = []
	for r in Inventory.catches:
		catches.append({
			"fish": String(r.fish.id),
			"day_caught": r.day_caught,
			"loss": r.loss,
			"size": r.size,
			"fed_day": r.fed_day,
			"shop_key": r.shop_key,
			"cooked": r.cooked,
			"arrive": r.arrive,
			"variant": String(r.variant),
			"extra_element": r.extra_element,
		})
	var essence: Dictionary = {}
	for e in Inventory.essence:
		essence[str(e)] = Inventory.essence[e]
	var demand: Dictionary = {}
	for id in GameState.demand:
		demand[String(id)] = GameState.demand[id]
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"gold": GameState.gold,
		"gems": GameState.gems,
		"day": GameState.day,
		"time_of_day": GameState.time_of_day,
		"reputation": GameState.reputation,
		"demand": demand,
		"owned_shops": GameState.owned_shops.map(func(s: StringName) -> String: return String(s)),
		"shop_states": GameState.all_shop_states().map(func(st: ShopState) -> Dictionary: return {
			"region": String(st.region_id), "slot": st.slot, "tank_level": st.tank_level, "bonus_slots": st.bonus_slots,
			"building_level": st.building_level, "tank_type": st.tank_type, "tank_element": st.tank_element, "food": st.food, "module_slots": st.module_slots, "paid": st.paid, "vault": st.vault, "auctioneer": st.auctioneer}),
		"discovered_regions": GameState.discovered_regions.map(func(s: StringName) -> String: return String(s)),
		"region": String(GameState.current_region.id),
		"progress": {"level": Progress.level, "xp": Progress.xp, "points": Progress.skill_points,
				"skills": Progress.skills.map(func(k: StringName) -> String: return String(k)), "rep": Progress.reputation},
		"crafting": {"known": Crafting.known.map(func(k: StringName) -> String: return String(k)),
				"hinted": Crafting.hinted.map(func(k: StringName) -> String: return String(k)), "job": Crafting.job},
		"crystals": GameState.crystals, "rod_parts": GameState.rod_parts,
		"quests": {"chapter": Quests.chapter, "progress": Quests.chapter_progress, "ended": Quests.ended, "announced": Quests.announced, "ng": Quests.ng_plus,
				"alch": Quests.alchemists_unlocked, "rival": Quests.rival_state, "deadline": Quests.rival_deadline, "rprog": Quests.rival_progress, "side": Quests.side},
		"market": {"entries": Market._entries, "history": Market.history},
		"rod": String(GameState.rod.id),
		"boat": String(GameState.boat.id),
		"fuel": GameState.fuel,
		"boat_upgrades": GameState.boat_upgrades.duplicate(),
		"unlocked_powers": GameState.unlocked_powers.map(func(s: StringName) -> String: return String(s)),
		"active_elements": GameState.active_elements,
		"rod_elements": GameState.rod_elements,
		"owned_rods": GameState.owned_rods.map(func(o: Dictionary) -> Array: return [o["tier"], String(o["family"])]),
		"rod_family": String(GameState.rod_family),
		"rift_step_day": GameState.rift_step_day,
		"tutorial_step": GameState.tutorial_step,
		"difficulty": GameState.difficulty,
		"tips_seen": GameState.tips_seen,
		"character": GameState.character,
		"town": GameState.town,
		"energy": GameState.energy,
		"meal": [String(GameState.meal_bonus), GameState.meal_until],
		"friends": GameState.friends,
		"story": GameState.story,
		"homes": GameState.homes,
		"ruins_found": GameState.ruins_found,
		"prism_tide_until": WorldState.prism_tide_until,
		"weather": String(WorldState.weather),
		"weather_until": WorldState.weather_until,
		"events": WorldState.events.keys().reduce(func(acc: Dictionary, k: StringName) -> Dictionary:
			acc[String(k)] = {"id": String(WorldState.events[k]["id"]), "until": WorldState.events[k]["until"]}
			return acc, {}),
		"catches": catches,
		"bait": GameState.bait.keys().reduce(func(acc: Dictionary, k: StringName) -> Dictionary:
			acc[String(k)] = GameState.bait[k]
			return acc, {}),
		"attached_bait": String(GameState.attached_bait),
		"lures": GameState.lures,
		"attached_lure": GameState.attached_lure,
		"materials": GameState.materials.keys().reduce(func(acc: Dictionary, k: StringName) -> Dictionary:
			acc[String(k)] = GameState.materials[k]
			return acc, {}),
		"gear": GameState.gear.keys().map(func(k: StringName) -> String: return String(k)),
		"visited_spots": GameState.visited_spots.keys().map(func(k: StringName) -> String: return String(k)),
		"collection": GameState.collection.keys().reduce(func(acc: Dictionary, k: StringName) -> Dictionary:
			acc[String(k)] = (GameState.collection[k] as Array).map(func(v: StringName) -> String: return String(v))
			return acc, {}),
		"aquarium_unlocked": GameState.aquarium_unlocked.keys().map(func(k: StringName) -> String: return String(k)),
		"aquarium_rewarded": GameState.aquarium_rewarded.map(func(k: StringName) -> String: return String(k)),
		"species_caught": GameState.species_caught.keys().map(func(k: StringName) -> String: return String(k)),
		"catch_counts": GameState.catch_counts,
		"essence": essence,
	}
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null:
		var at := player.save_position()
		data["player_pos"] = [at.x, at.y]
		data["map_width"] = IslandMap.MAP_SIZE.x

	# Write to a temp file then rename, so a crash can't leave a half-written save.
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("SaveSystem: cannot write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return DirAccess.rename_absolute(tmp, save_path) == OK


## Applies the save to GameState/Inventory. Returns false (changing nothing
## permanent) if there is no usable save; a corrupt file is kept as *.corrupt.
func load_game() -> bool:
	if not has_save():
		return false
	var text := FileAccess.get_file_as_string(save_path)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		_quarantine()
		return false
	var d: Dictionary = parsed
	if int(d.get("version", 0)) != SAVE_VERSION:
		_quarantine()
		return false

	GameState.reset()
	Inventory.reset()
	GameState.gold = int(d.get("gold", GameState.STARTING_GOLD))
	GameState.gems = int(d.get("gems", 0))
	GameState.day = int(d.get("day", 1))
	GameState.time_of_day = clampf(float(d.get("time_of_day", 0.35)), 0.0, 0.999)
	GameState.reputation = float(d.get("reputation", 0.0))
	for id in d.get("demand", {}):
		GameState.demand[StringName(id)] = float(d["demand"][id])
	GameState.owned_shops.clear()
	for id in d.get("owned_shops", []):
		GameState.owned_shops.append(StringName(id))
	GameState.shop_states.clear()
	for sd: Dictionary in d.get("shop_states", []):
		var st := GameState.shop_state(StringName(str(sd.get("region", ""))), int(sd.get("slot", 0)))
		if st == null:
			continue
		st.tank_level = clampi(int(sd.get("tank_level", 1)), 1, ShopState.TANK_SLOTS.size())
		st.bonus_slots = int(sd.get("bonus_slots", 0))
		st.building_level = int(sd.get("building_level", 0))
		st.tank_type = clampi(int(sd.get("tank_type", 0)), 0, FishCare.TANK_COSTS.size() - 1)
		st.tank_element = int(sd.get("tank_element", -1))
		st.food = int(sd.get("food", 0))
		st.module_slots = int(sd.get("module_slots", 0))
		st.paid = int(sd.get("paid", 0))
		st.vault = int(sd.get("vault", 0))
		st.auctioneer = sd.get("auctioneer", {})
	GameState.discovered_regions.clear()
	for id in d.get("discovered_regions", [String(GameState.START_REGION)]):
		GameState.discovered_regions.append(StringName(id))
	GameState.current_region = GameState.regions.get(StringName(d.get("region", "")), GameState.current_region)
	for r in GameState.rods:
		if String(r.id) == str(d.get("rod", "")):
			GameState.rod = r
	for b in GameState.boats:
		if String(b.id) == str(d.get("boat", "")):
			GameState.boat = b

	for id in d.get("unlocked_powers", []):
		if GameState.powers.has(StringName(id)):
			GameState.unlocked_powers.append(StringName(id))
	GameState.active_elements.clear()
	for e in d.get("active_elements", []):
		if GameState.attuned(int(e)) and GameState.active_elements.size() < GameState.MAX_ACTIVE:
			GameState.active_elements.append(int(e))
	GameState.rod_elements.clear()
	for e in d.get("rod_elements", [d.get("rod_element", Element.NONE)]):
		if int(e) != Element.NONE:
			GameState.rod_elements.append(int(e))
	GameState.owned_rods.clear()
	for o in d.get("owned_rods", []):
		GameState.owned_rods.append({"tier": int(o[0]), "family": StringName(str(o[1]))})
	GameState.rod_family = StringName(str(d.get("rod_family", "balanced")))
	if not GameState.owns_rod(GameState.rod.tier, GameState.rod_family):
		GameState.owned_rods.append({"tier": GameState.rod.tier, "family": GameState.rod_family})

	var town: Variant = d.get("town", {})
	GameState.town = town if town is Dictionary and (town as Dictionary).has_all(["day", "robbed", "sold", "banned"]) else {}

	Progress.reset()
	var pg: Dictionary = d.get("progress", {})
	Progress.level = clampi(int(pg.get("level", 1)), 1, Progress.MAX_LEVEL)
	Progress.xp = int(pg.get("xp", 0))
	Progress.skill_points = int(pg.get("points", 1))
	for k in pg.get("skills", []):
		if Progress.SKILLS.has(StringName(str(k))):
			Progress.skills.append(StringName(str(k)))
	for k in pg.get("rep", {}):
		Progress.reputation[StringName(str(k))] = int(pg["rep"][k])
	Crafting.reset()
	var cf: Dictionary = d.get("crafting", {})
	for k in cf.get("known", []):
		Crafting.known.append(StringName(str(k)))
	for k in cf.get("hinted", []):
		Crafting.hinted.append(StringName(str(k)))
	Crafting.job = cf.get("job", {})
	GameState.crystals.clear()
	for k in d.get("crystals", {}):
		GameState.crystals[int(k)] = int(d["crystals"][k])
	GameState.rod_parts = d.get("rod_parts", {})
	Quests.reset()
	var qd: Dictionary = d.get("quests", {})
	Quests.chapter = clampi(int(qd.get("chapter", 0)), 0, Quests.CHAPTERS.size())
	Quests.chapter_progress = int(qd.get("progress", 0))
	Quests.ended = bool(qd.get("ended", false))
	Quests.announced = int(qd.get("announced", -1 if not qd.has("chapter") else Quests.chapter))
	Quests.ng_plus = int(qd.get("ng", 0))
	Quests.alchemists_unlocked = bool(qd.get("alch", false))
	for i in mini((qd.get("rival", []) as Array).size(), 5):
		Quests.rival_state[i] = str(qd["rival"][i])
	Quests.rival_deadline = float(qd.get("deadline", 0.0))
	Quests.rival_progress = int(qd.get("rprog", 0))
	Quests.side = qd.get("side", {})
	Market.reset()
	var mk: Dictionary = d.get("market", {})
	for k in mk.get("entries", {}):
		Market._entries[str(k)] = mk["entries"][k]
	for k in mk.get("history", {}):
		Market.history[str(k)] = mk["history"][k]
	GameState.rift_step_day = int(d.get("rift_step_day", -1))
	GameState.character = Character.sanitize(d["character"]) if d.has("character") else {}
	GameState.energy = clampf(float(d.get("energy", 100.0)), 0.0, Needs.MAX)
	var meal: Variant = d.get("meal", [])
	if meal is Array and (meal as Array).size() == 2:
		GameState.meal_bonus = StringName(str(meal[0]))
		GameState.meal_until = float(meal[1])
	var liked: Variant = d.get("friends", {})
	GameState.friends = liked if liked is Dictionary else {}
	var told: Variant = d.get("story", {})
	GameState.story = told if told is Dictionary else {}
	var homes: Variant = d.get("homes", {})
	GameState.homes = {}
	if homes is Dictionary:
		for k: Variant in homes:
			var h: Variant = homes[k]
			if h is Dictionary and (h as Dictionary).has_all(["kind", "start", "price", "till", "meals", "settled", "guests"]) \
					and Housing.BUILD.has(StringName(str(h["kind"]))):
				h["price"] = clampi(int(h["price"]), 0, Housing.PRICES.size() - 1)
				GameState.homes[str(k)] = h
	GameState.ruins_found = []
	for r: Variant in d.get("ruins_found", []):
		GameState.ruins_found.append(str(r))
	GameState.difficulty = clampi(int(d.get("difficulty", 1)), 0, 2)
	GameState.tips_seen = []
	for t in d.get("tips_seen", []):
		GameState.tips_seen.append(str(t))
	GameState.tutorial_step = int(d.get("tutorial_step", -1))  # saves from before the tutorial: no tips
	GameState.boat_upgrades = {}
	for k in d.get("boat_upgrades", {}):
		GameState.boat_upgrades[StringName(k)] = int(d["boat_upgrades"][k])
	GameState.fuel = clampi(int(d.get("fuel", GameState.fuel_capacity())), 0, GameState.fuel_capacity())
	if GameState.boat.tier >= 1:
		GameState.discover_region(&"ember_coast")  # saves from before the world map existed
	WorldState.reset()
	WorldState.prism_tide_until = float(d.get("prism_tide_until", 0.0))
	var w := StringName(str(d.get("weather", "")))
	if WorldState.WEATHER.has(w):
		WorldState.weather = w
		WorldState.weather_until = float(d.get("weather_until", WorldState.weather_until))
	var evs: Dictionary = d.get("events", {})
	for rid in evs:
		var e: Dictionary = evs[rid]
		if GameState.regions.has(StringName(rid)):
			WorldState.events[StringName(rid)] = {"id": StringName(str(e.get("id", ""))), "until": float(e.get("until", 0.0))}

	GameState.bait.clear()
	for k in d.get("bait", {}):
		GameState.bait[StringName(k)] = int(d["bait"][k])
	GameState.attached_bait = StringName(str(d.get("attached_bait", "")))
	GameState.lures.clear()
	for l: Dictionary in d.get("lures", []):
		GameState.lures.append({"bait": str(l.get("bait", "worm")), "casts": int(l.get("casts", 1))})
	GameState.attached_lure = int(d.get("attached_lure", -1))
	GameState.materials.clear()
	for k in d.get("materials", {}):
		GameState.materials[StringName(k)] = int(d["materials"][k])
	GameState.gear.clear()
	for k in d.get("gear", []):
		GameState.gear[StringName(str(k))] = true
	GameState.visited_spots.clear()
	for k in d.get("visited_spots", []):
		GameState.visited_spots[StringName(str(k))] = true
	GameState.collection.clear()
	var col: Dictionary = d.get("collection", {})
	for k in col:
		var arr: Array = []
		for v in col[k]:
			arr.append(StringName(str(v)))
		GameState.collection[StringName(k)] = arr
	GameState.aquarium_unlocked.clear()
	for k in d.get("aquarium_unlocked", d.get("species_caught", [])):  # older saves: everything you caught
		GameState.aquarium_unlocked[StringName(str(k))] = true
	GameState.aquarium_rewarded.clear()
	for k in d.get("aquarium_rewarded", []):
		GameState.aquarium_rewarded.append(StringName(str(k)))
	GameState.catch_counts.clear()
	for k in d.get("catch_counts", {}):
		GameState.catch_counts[StringName(str(k))] = int(d["catch_counts"][k])
	GameState.species_caught.clear()
	for k in d.get("species_caught", []):
		GameState.species_caught[StringName(str(k))] = true
	Inventory._last_day = GameState.day
	for c: Dictionary in d.get("catches", []):
		var fish := FishDatabase.get_by_id(StringName(c.get("fish", "")))
		if fish == null:
			continue  # content removed since this save
		var rec := CatchRecord.new(fish, int(c.get("day_caught", GameState.day)))
		rec.loss = float(c["loss"]) if c.has("loss") else float(c.get("days_outside", 0)) * CatchRecord.FRESHNESS_LOSS_PER_DAY
		rec.fed_day = int(c.get("fed_day", -1))
		rec.shop_key = str(c.get("shop_key", ""))
		if rec.shop_key == "" and bool(c.get("in_good_tank", false)):  # older saves
			rec.in_good_tank = true
		rec.cooked = bool(c.get("cooked", false))
		rec.size = clampf(float(c.get("size", 1.0)), 0.5, 1.5)
		rec.arrive = float(c.get("arrive", 0.0))
		rec.variant = StringName(str(c.get("variant", "standard")))
		rec.extra_element = int(c.get("extra_element", -1))
		Inventory.catches.append(rec)
	for e in d.get("essence", {}):
		Inventory.essence[int(e)] = int(d["essence"][e])

	var pos: Array = d.get("player_pos", [])
	if int(d.get("map_width", 0)) != IslandMap.MAP_SIZE.x:
		pos = []  # the islands have grown since: start at the dock
	offline_seconds = maxf(0.0, Time.get_unix_time_from_system() - float(d.get("saved_at", Time.get_unix_time_from_system())))
	Auctioneers.resync()
	loaded_player_pos = Vector2(float(pos[0]), float(pos[1])) if pos.size() == 2 else Vector2.INF
	GameState.shops_changed.emit()
	GameState.equipment_changed.emit()
	GameState.powers_changed.emit()
	Inventory.tanks_changed.emit()
	return true


func _quarantine() -> void:
	push_warning("SaveSystem: unreadable save, keeping a copy as save.json.corrupt")
	DirAccess.rename_absolute(save_path, save_path + ".corrupt")

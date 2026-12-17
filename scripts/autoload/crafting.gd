extends Node
## Autoload: materials, recipe discovery by experiment, and timed crafting at the
## shop workbench (Addendum 2, "Crafting"). Recipes are developer reference data
## here; the player finds each one by experimenting.

signal recipes_changed
signal craft_finished(recipe_id: StringName)

const STACK_MAX := 99
const MATERIALS := {
	&"scales": "Scales", &"shells": "Shells", &"driftwood": "Driftwood", &"rope": "Rope",
	&"pearl": "Pearl", &"void_shard": "Void shard", &"core": "Elemental core",
}
const SHOP_PRICES := {&"driftwood": 10, &"rope": 15}
const SECONDS_PER_GEM := 30.0
const MAX_PARTS_PER_ROD := 3
const PART_BONUS := 0.05
const MODULE_SLOTS := 2
const GEAR_ELEMENTS := {
	&"cooling_charm": &"fire", &"warm_coat": &"ice", &"lantern": &"ice", &"heavy_sinker": &"water",
	&"mask": &"toxic", &"grounding_charm": &"lightning", &"glow_lure": &"void",
}
const PART_ELEMENTS := {&"line": &"earth", &"reel": &"lightning", &"luck": &"water"}
const CATEGORY_NAMES := {&"crystal": "Essence crystal", &"lure": "Lure", &"charm": "Charm", &"part": "Rod part", &"module": "Tank module"}

## Ingredient keys: a material id, or "essence:<element>".
var recipes: Array[Dictionary] = []
var known: Array[StringName] = []
## Recipe ids you have a partial hint for.
var hinted: Array[StringName] = []
## The running job: {"id", "finish" (unix seconds), "target"}. Empty = idle.
var job: Dictionary = {}
var _t := 0.0


func _ready() -> void:
	_build_recipes()
	reset()


func reset() -> void:
	known.clear()
	hinted.clear()
	job = {}
	recipes_changed.emit()


func _build_recipes() -> void:
	recipes.clear()
	for e in Element.NAMES:
		var el := e.to_lower()
		recipes.append(_r("crystal_" + el, "%s crystal" % e, &"crystal", {"essence:" + el: 20, "pearl": 1}, 90.0, Element.NAMES.find(e)))
		recipes.append(_r("lure_" + el, "%s lure" % e, &"lure", {"scales": 5, "essence:" + el: 1}, 30.0, "element_" + el))
	for g: StringName in GEAR_ELEMENTS:
		recipes.append(_r("charm_" + g, "%s" % GameState.GEAR[g]["name"], &"charm", {"scales": 8, "essence:" + GEAR_ELEMENTS[g]: 10}, 60.0, g))
	for stat: StringName in PART_ELEMENTS:
		recipes.append(_r("part_" + stat, "%s rod part" % String(stat).capitalize(), &"part", {"shells": 4, "rope": 2, "essence:" + PART_ELEMENTS[stat]: 10}, 120.0, stat))
	recipes.append(_r("module", "Tank module", &"module", {"driftwood": 6, "rope": 4, "pearl": 1}, 180.0, null))


func _r(id: String, name: String, cat: StringName, ingr: Dictionary, secs: float, arg: Variant) -> Dictionary:
	return {"id": StringName(id), "name": name, "category": cat, "ingredients": ingr, "secs": secs, "arg": arg}


func recipe(id: StringName) -> Dictionary:
	for r in recipes:
		if r["id"] == id:
			return r
	return {}


# --- Materials ---------------------------------------------------------------------

func count_of(key: String) -> int:
	if key.begins_with("essence:"):
		return Inventory.essence_of(Element.NAMES.find(key.trim_prefix("essence:").capitalize()))
	return int(GameState.materials.get(StringName(key), 0))


func name_of(key: String) -> String:
	if key.begins_with("essence:"):
		return "%s essence" % key.trim_prefix("essence:").capitalize()
	return String(MATERIALS.get(StringName(key), key))


## Adds to the boat hold (a new stack needs a free cargo slot). Returns how many fit.
func add_material(id: StringName, n := 1) -> int:
	var have := int(GameState.materials.get(id, 0))
	if have == 0 and GameState.cargo_free() <= 0:
		return 0
	var put := mini(n, STACK_MAX - have)
	if put <= 0:
		return 0
	GameState.materials[id] = have + put
	GameState.equipment_changed.emit()
	return put


func spend(key: String, n: int) -> bool:
	if count_of(key) < n:
		return false
	if key.begins_with("essence:"):
		return Inventory.spend_essence(Element.NAMES.find(key.trim_prefix("essence:").capitalize()), n)
	var id := StringName(key)
	GameState.materials[id] = int(GameState.materials[id]) - n
	if int(GameState.materials[id]) <= 0:
		GameState.materials.erase(id)
	GameState.equipment_changed.emit()
	return true


func buy_material(id: StringName, n := 1) -> bool:
	var cost: int = int(SHOP_PRICES.get(id, 0)) * n
	if cost <= 0 or GameState.gold < cost or add_material(id, n) < n:
		return false
	GameState.gold -= cost
	return true


## Break a fish down for materials instead of selling it.
func break_down(rec: CatchRecord) -> String:
	var got: Dictionary = {}
	var r := rec.fish.rarity
	got[&"scales"] = 1 + r + randi() % 2
	if r >= Rarity.Type.UNCOMMON:
		got[&"shells"] = r
	if r >= Rarity.Type.EPIC:
		got[&"core"] = 1 if r == Rarity.Type.EPIC else 2
	if rec.has_element(Element.Type.WATER) and r >= Rarity.Type.RARE and randf() < 0.25:
		got[&"pearl"] = 1
	if rec.has_element(Element.Type.VOID):
		got[&"void_shard"] = 1 + r / 2
	Inventory.remove_catch(rec)
	var lines: PackedStringArray = []
	for id: StringName in got:
		var put := add_material(id, int(got[id]))
		if put > 0:
			lines.append("%d %s" % [put, MATERIALS[id].to_lower()])
	return "Broke down the %s: %s." % [rec.fish.display_name, ", ".join(lines) if not lines.is_empty() else "nothing fit in the hold"]


## Called for every landed fish: small chances of scales, pearls, shards and scrolls.
func on_catch(rec: CatchRecord) -> void:
	if randf() < 0.08:
		add_material(&"scales", 1)
	if rec.has_element(Element.Type.WATER) and randf() < 0.04:
		add_material(&"pearl", 1)
	if rec.has_element(Element.Type.VOID) and randf() < 0.25:
		add_material(&"void_shard", 1)
	elif GameState.current_region.id == &"midnight_trench" and randf() < 0.1:
		add_material(&"void_shard", 1)
	if randf() < 0.03:
		give_hint()


# --- Discovery -----------------------------------------------------------------------

## A scroll, quest or rumor: reveals a partial ingredient list for an unknown recipe.
func give_hint() -> StringName:
	var pool: Array[StringName] = []
	for r in recipes:
		if r["id"] not in known and r["id"] not in hinted:
			pool.append(r["id"])
	if pool.is_empty():
		return &""
	var id: StringName = pool.pick_random()
	hinted.append(id)
	recipes_changed.emit()
	GameState.notice.emit("You find a scroll with a recipe hint (see the workbench).")
	return id


## "5 Scales + ?" for hinted recipes: one ingredient is hidden.
func hint_text(id: StringName) -> String:
	var r := recipe(id)
	var keys: Array = (r["ingredients"] as Dictionary).keys()
	keys.sort()
	var parts: PackedStringArray = []
	for i in keys.size():
		parts.append("?" if i == keys.size() - 1 else "%d %s" % [r["ingredients"][keys[i]], name_of(keys[i])])
	return " + ".join(parts)


func ingredient_text(id: StringName) -> String:
	var r := recipe(id)
	var parts: PackedStringArray = []
	for k: String in r["ingredients"]:
		parts.append("%d %s" % [r["ingredients"][k], name_of(k)])
	return " + ".join(parts)


func can_afford(id: StringName) -> bool:
	for k: String in recipe(id)["ingredients"]:
		if count_of(k) < int(recipe(id)["ingredients"][k]):
			return false
	return true


## Experiment: slots is an Array of [key, amount] (2-4 entries). A real recipe is
## crafted and learned; anything else wastes half the materials (rounded up).
## Returns {"ok", "recipe", "text"}. Never costs Fish Coins.
func experiment(slots: Array, target := "") -> Dictionary:
	var combo: Dictionary = {}
	for s in slots:
		if int(s[1]) > 0:
			combo[str(s[0])] = int(combo.get(str(s[0]), 0)) + int(s[1])
	if combo.size() < 2 or combo.size() > 4:
		return {"ok": false, "recipe": &"", "text": "Use 2 to 4 different materials."}
	for k: String in combo:
		if count_of(k) < int(combo[k]):
			return {"ok": false, "recipe": &"", "text": "You don't have enough %s." % name_of(k)}
	for r in recipes:
		if (r["ingredients"] as Dictionary) == combo:
			if not job.is_empty():
				return {"ok": false, "recipe": &"", "text": "The workbench is busy."}
			var rid: StringName = r["id"]
			if rid not in known:
				known.append(rid)
				recipes_changed.emit()
			var res := start_craft(rid, target)
			res["text"] = "It works! %s" % res["text"]
			return res
	for k: String in combo:
		spend(k, ceili(float(combo[k]) / 2.0))
	return {"ok": false, "recipe": &"", "text": "Nothing happens... half the materials are lost."}


# --- Crafting jobs -------------------------------------------------------------------

func _now() -> float:
	return Time.get_unix_time_from_system()


func start_craft(id: StringName, target := "") -> Dictionary:
	var r := recipe(id)
	if r.is_empty() or id not in known:
		return {"ok": false, "recipe": id, "text": "You don't know that recipe yet."}
	if not job.is_empty():
		return {"ok": false, "recipe": id, "text": "The workbench is busy."}
	if not can_afford(id):
		return {"ok": false, "recipe": id, "text": "Missing materials."}
	if r["category"] == &"part" and parts_on_rod() >= MAX_PARTS_PER_ROD:
		return {"ok": false, "recipe": id, "text": "This rod already has %d parts." % MAX_PARTS_PER_ROD}
	for k: String in r["ingredients"]:
		spend(k, int(r["ingredients"][k]))
	job = {"id": String(id), "finish": _now() + float(r["secs"]), "target": target}
	recipes_changed.emit()
	return {"ok": true, "recipe": id, "text": "Crafting the %s (%d s)." % [String(r["name"]).to_lower(), int(r["secs"])]}


func seconds_left() -> float:
	return maxf(0.0, float(job["finish"]) - _now()) if not job.is_empty() else 0.0


func gem_cost() -> int:
	return maxi(1, ceili(seconds_left() / SECONDS_PER_GEM)) if not job.is_empty() else 0


## Gems speed a craft up (they never create materials).
func speed_up() -> bool:
	if job.is_empty() or GameState.gems < gem_cost():
		return false
	GameState.gems -= gem_cost()
	job["finish"] = _now()
	_deliver()
	return true


func _process(delta: float) -> void:
	_t += delta
	if _t >= 1.0:
		_t = 0.0
		if not job.is_empty() and _now() >= float(job["finish"]):
			_deliver()


## Hands over a finished job. Lures and materials wait for cargo space.
func _deliver() -> bool:
	if job.is_empty():
		return false
	var rid := StringName(job["id"])
	var r := recipe(rid)
	match r["category"]:
		&"crystal":
			GameState.crystals[r["arg"]] = int(GameState.crystals.get(r["arg"], 0)) + 1
		&"lure":
			if not GameState.add_lure(StringName(r["arg"])):
				return false  # no cargo space yet: keep it at the workbench
		&"charm":
			GameState.gear[r["arg"]] = true
		&"part":
			var key := GameState.rod_key()
			var d: Dictionary = GameState.rod_parts.get(key, {})
			d[String(r["arg"])] = int(d.get(String(r["arg"]), 0)) + 1
			GameState.rod_parts[key] = d
		&"module":
			var parts := str(job.get("target", "")).split("#")
			var st := GameState.shop_state(StringName(parts[0]), int(parts[1])) if parts.size() == 2 else null
			if st != null:
				st.module_slots += MODULE_SLOTS
	job = {}
	GameState.equipment_changed.emit()
	GameState.shops_changed.emit()
	GameState.notice.emit("Crafted: %s." % r["name"])
	recipes_changed.emit()
	craft_finished.emit(rid)
	return true


func parts_on_rod() -> int:
	var n := 0
	for v in (GameState.rod_parts.get(GameState.rod_key(), {}) as Dictionary).values():
		n += int(v)
	return n

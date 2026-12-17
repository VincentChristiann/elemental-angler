extends Node
## Addendum 2: bait, boats, markets, fish care, progression, crafting, seasons, quests, options, audio.
##   godot --headless res://tests/addendum2_test.tscn

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _reset() -> void:
	GameState.reset()
	Inventory.reset()
	WorldState.reset()
	WorldState.discovery_enabled = false


func _ready() -> void:
	SaveSystem.enabled = false
	SaveSystem.save_path = "user://test_save2.json"
	seed(2002)
	var E := Element.Type
	_bait_tests(E)
	_finish()


func _finish() -> void:
	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)


# --- A2.1 Bait and lures ------------------------------------------------------
func _bait_tests(E: Dictionary) -> void:
	_reset()
	var names := {}
	for b in GameState.baits:
		names[b.id] = b
	_check(GameState.baits.size() == 13 and names.has(&"worm") and names.has(&"element_void") and names.has(&"titan_lure"), "13 bait kinds: worm, shrimp, glow bug, 7 element baits, rare, golden, titan lure")
	_check(names[&"worm"].cost == 2 and names[&"shrimp"].cost == 10 and names[&"glow_bug"].cost == 25 and names[&"element_fire"].cost == 60 \
			and names[&"rare_bait"].cost == 150 and names[&"golden_bait"].cost_gems == 12, "prices match the table")
	_check(not names[&"titan_lure"].buyable, "the Titan lure is an event reward, not for sale")
	GameState.gold = 5000
	GameState.gems = 100
	_check(GameState.buy_bait(&"shrimp", 5) and GameState.bait_count(&"shrimp") == 5 and GameState.gold == 4950, "buy shrimp")
	_check(not GameState.buy_bait(&"titan_lure", 1), "can't buy the Titan lure")
	_check(not GameState.buy_bait(&"shrimp", 95), "a stack holds at most 99")
	_check(GameState.buy_bait(&"shrimp", 94) and GameState.bait_count(&"shrimp") == 99, "...exactly 99 is fine")
	_check(GameState.buy_bait(&"golden_bait", 1) and GameState.gems == 88, "golden bait costs Gems")
	# Cargo: five slots in the starting hold, one per stack
	_check(GameState.cargo_capacity() == 5 and GameState.cargo_used() == 2, "two stacks use two of five cargo slots")
	GameState.buy_bait(&"worm", 1)
	GameState.buy_bait(&"glow_bug", 1)
	GameState.buy_bait(&"element_fire", 1)
	_check(GameState.cargo_free() == 0 and not GameState.buy_bait(&"rare_bait", 1), "a full hold refuses a new stack")
	_check(GameState.buy_bait(&"worm", 1), "...but an existing stack can still grow")
	# Effects and rank matching
	var fc := FishingController.new()
	fc.forced_variant = &"standard"
	GameState.rod = GameState.rods[0]
	GameState.attach_bait(&"shrimp")
	var eff := GameState.current_bait_effect()
	_check(eff["strength"] == 1.0, "Rank 1 rod handles shrimp fully")
	fc._cast_bait = eff
	var guppy := FishDatabase.get_by_id(&"ripple_guppy")
	var octo := FishDatabase.get_by_id(&"pearl_octopus")
	_check(is_equal_approx(fc.bait_weight_mult(guppy), 1.2) and fc.bait_weight_mult(octo) == 1.0, "shrimp: Common and Uncommon bite 20%% more often")
	GameState.attach_bait(&"element_fire")
	fc._cast_bait = GameState.current_bait_effect()
	_check(fc._cast_bait["strength"] == 0.5, "a bait above the rod's rank only applies half")
	_check(is_equal_approx(fc.bait_weight_mult(FishDatabase.get_by_id(&"cinder_minnow")), 1.5) and fc.bait_weight_mult(guppy) == 1.0, "half-strength element bait: Fire fish x1.5")
	GameState.rod = GameState.rods[2]
	fc._cast_bait = GameState.current_bait_effect()
	_check(is_equal_approx(fc.bait_weight_mult(FishDatabase.get_by_id(&"cinder_minnow")), 2.0), "full-strength element bait: Fire fish twice as likely")
	GameState.rod = GameState.rods[3]
	GameState.bait[&"rare_bait"] = 1
	GameState.attach_bait(&"rare_bait")
	fc._cast_bait = GameState.current_bait_effect()
	_check(is_equal_approx(fc.bait_weight_mult(octo), 1.3) and fc.bait_weight_mult(guppy) == 1.0, "rare bait: Rare and above +30%%")
	# Glow bug cancels dark water
	GameState.rod = GameState.rods[1]
	GameState.attach_bait(&"glow_bug")
	fc._cast_bait = GameState.current_bait_effect()
	fc.debuff_id = &"dark_water"
	_check(fc.bait_effect() == &"glow" and fc.hook_penalty() == 0.0, "full glow bug: no hook window penalty")
	GameState.rod = GameState.rods[0]
	fc._cast_bait = GameState.current_bait_effect()
	_check(fc.hook_penalty() > 0.0 and fc.hook_penalty() < 0.1, "half glow bug halves the dark water penalty")
	fc.debuff_id = &""
	# Consumption: one per fish
	var worms := GameState.bait_count(&"worm")
	GameState.attach_bait(&"worm")
	GameState.consume_bait()
	_check(GameState.bait_count(&"worm") == worms - 1, "each cast that draws a fish uses one bait")
	GameState.bait[&"worm"] = 1
	var used_before := GameState.cargo_used()
	GameState.consume_bait()
	_check(GameState.bait_count(&"worm") == 0 and GameState.attached_bait == &"" and GameState.cargo_used() == used_before - 1, "the last bait empties the stack and frees the slot")
	GameState.bait.clear()
	# Lures
	_check(GameState.add_lure(&"element_fire") and GameState.lures.size() == 1 and GameState.lures[0]["casts"] == 20, "a lure has 20 casts")
	GameState.rod = GameState.rods[3]
	GameState.attach_lure(0)
	_check(is_equal_approx(GameState.current_bait_effect()["strength"], 0.5) and GameState.attached_bait == &"", "a lure is a half-strength version, and replaces the bait")
	for i in 20:
		GameState.consume_bait()
	_check(GameState.lures.is_empty() and GameState.attached_lure == -1, "a lure wears out after 20 casts")
	# Golden bait multiplies variant chances
	GameState.attach_bait(&"golden_bait")
	GameState.rod = GameState.rods[4]
	fc._cast_bait = GameState.current_bait_effect()
	var lo := 0
	var hi := 0
	for i in 4000:
		var rr := float(i) / 4000.0
		if FishDatabase.roll_variant(guppy, 0.0, false, rr).id not in [&"standard", &"runt", &"giant"]:
			lo += 1
		if FishDatabase.roll_variant(guppy, 0.0, false, rr, 1.0, 3.0).id not in [&"standard", &"runt", &"giant"]:
			hi += 1
	_check(hi > lo * 1.7, "golden bait multiplies the special-variant chance (%d -> %d)" % [lo, hi])
	# Save keeps bait
	SaveSystem.enabled = true
	SaveSystem.save_path = "user://a2_test_save.json"
	GameState.gold = 1000
	GameState.buy_bait(&"shrimp", 7)
	GameState.add_lure(&"shrimp")
	GameState.attach_bait(&"shrimp")
	SaveSystem.save_game()
	var shrimp := GameState.bait_count(&"shrimp")
	GameState.reset()
	SaveSystem.load_game()
	_check(GameState.bait_count(&"shrimp") == shrimp and GameState.attached_bait == &"shrimp" and GameState.lures.size() == 1, "bait, lures and the attached bait survive a save")
	SaveSystem.enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://a2_test_save.json"))

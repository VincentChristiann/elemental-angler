extends Node
## The Coral Isles chapter, start to finish.

var _fails := 0
var main: Node
var box: StoryBox


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _villager(id: StringName) -> Villager:
	for n in get_tree().get_nodes_in_group("villager"):
		if not n.is_queued_for_deletion() and (n as Villager).id == id:
			return n
	return null


func _hour(h: float) -> void:
	GameState.time_of_day = h / 24.0


func _fish(id: StringName) -> CatchRecord:
	var rec := CatchRecord.new(FishDatabase.get_by_id(id), GameState.day)
	Inventory.catches.append(rec)
	return rec


## Reads every page, leaving the choices up.
func _read() -> String:
	var all := box.text()
	while box.labels() == ["Next"]:
		box.press("Next")
		await _frames(1)
		all += " " + box.text()
	return all


func _ready() -> void:
	SaveSystem.enabled = false
	Settings.enabled = false
	Townsfolk.thieves_enabled = false
	GameState.sea_events_enabled = false
	GameState.tutorial_step = -1
	GameState.reset()
	Inventory.reset()
	Quests.reset()
	seed(6)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	for popup in main.find_children("*", "QuestDialog", true, false):
		popup.visible = false
	GameState.modal_open = false
	box = main.find_children("*", "StoryBox", true, false)[0]
	var map := get_tree().get_first_node_in_group("island_map") as IslandMap
	_hour(8.0)
	await _frames(3)

	var bram := _villager(&"bram")
	var nerissa := _villager(&"nerissa")
	_check(bram != null and nerissa != null and _villager(&"sallow") == null, "Bram and Nerissa live here; no patron yet")
	for v: Villager in [bram, nerissa]:
		_check(v.present() and map.depth_at(v.position) == -1, "%s stands on dry land in the morning" % v.id)
	var morning := bram.position
	_hour(12.0)
	await _frames(3)
	_check(bram.position != morning and bram.activity() == "napping", "he has somewhere else to be at noon")
	_hour(23.5)
	await _frames(3)
	_check(not bram.present() and not bram.is_in_group("interactable"), "and goes home at night")
	_hour(8.0)
	await _frames(3)

	# meeting, chatting, gifts
	_check(bram.waiting(), "a ! marks someone with something to say")
	bram.interact(null)
	await _frames(2)
	_check(box.visible and GameState.modal_open, "talking opens the box")
	_check(Art.texture("npc_bram") != null, "with his portrait")
	var said := await _read()
	_check("Tide" in said, "Bram tells you about the bell")
	box.press("Close")
	_check(not GameState.modal_open, "and you can walk away")
	_check(Story.points(&"bram") == Story.TALK_POINTS, "a chat counts once a day")
	StoryTalk.villager(&"bram")
	_check(box.press("Give a fish") , "you can give him a fish")
	_check("empty" in box.text(), "unless you have none")
	box.press("Close")
	_fish(&"reef_wrasse")
	StoryTalk.villager(&"bram")
	box.press("Give a fish")
	box.press("Reef")
	_check(Story.points(&"bram") == Story.TALK_POINTS + 80 and Inventory.catches.is_empty(), "he loves a wrasse")
	box.press("Close")

	# scenes at 2 hearts and on
	Story.warm(&"bram", 800)
	for n in 4:
		StoryTalk.villager(&"bram")
		await _read()
		box.press("Close")
	_check(Story.seen(&"bram") == 4 and Story.bond_done(), "four scenes, one visit each, and he trusts you")

	# Sallow
	Quests.chapter = 1
	Quests.quests_changed.emit()
	_hour(11.0)
	await _frames(3)
	_check(_villager(&"sallow") != null and _villager(&"sallow").present(), "after a sale, a patron appears")
	var gold := GameState.gold
	StoryTalk.villager(&"sallow")
	await _read()
	box.press("Take")
	_check(GameState.gold == gold + Story.LOAN and Story.state()["owed"] == Story.LOAN, "he lends you 500")
	box.press("Close")
	GameState.gold = 1000
	StoryTalk.villager(&"sallow")
	box.press("Repay")
	_check(GameState.gold == 500 and Story.state()["owed"] == 0, "and you can pay it back")
	box.press("Close")

	# the bell
	var bell := get_tree().get_first_node_in_group("tide_bell") as TideBell
	_check(bell != null and map.depth_at(bell.position) == -1, "the bell frame stands on land")
	bell.interact(null)
	_check("ribbon" in await _read(), "a grey ribbon is tied to it")
	box.press("Look")
	await _frames(1)
	_check(not Story.can_ring() and "Offerings" in box.text(), "the frame says what it needs")
	box.press("Leave")
	for id: StringName in Story.OFFERINGS:
		for i in int(Story.OFFERINGS[id]):
			var rec := _fish(id)
			_check(Story.offer(rec), "offered %s" % id)
	_check(not Story.offer(_fish(&"reef_wrasse")), "it takes no more than it asks")
	_check(Story.offerings_done(), "offerings made")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 20:
		if Story.fund() >= Story.FUND_GOAL:
			break
		Story.charity(_fish(&"tidecaller_turtle"), rng)
	_check(Story.fund() == Story.FUND_GOAL and Story.can_ring(), "the charity auction fills the fund")

	# courting
	StoryTalk.villager(&"nerissa")
	await _read()
	box.press("Close")
	Story.warm(&"nerissa", 600)
	for n in 3:
		StoryTalk.villager(&"nerissa")
		await _read()
		box.press("Close")
	_check(Story.can_court(), "six hearts and you may ask")
	GameState.gold = 500
	StoryTalk.villager(&"nerissa")
	box.press("Give a tide knot")
	await _read()
	box.press("Close")
	_check(Story.flag("courting") and GameState.gold == 350, "the tide knot starts a courtship")
	Story.warm(&"nerissa", 800)
	StoryTalk.villager(&"nerissa")
	await _read()
	box.press("Close")
	_check(Story.propose_blocker() != "", "not before the bell")

	# ringing it
	main.player.global_position = bell.position + Vector2(0, 14)
	StoryTalk.bell()
	_check(box.press("Ring"), "the rope is yours to pull")
	await _read()
	box.press("Close")
	await _frames(10)
	_check(Story.flag("bell"), "the bell rings")
	_check(get_tree().get_nodes_in_group("tide_bell").size() == 1, "the island is rebuilt once")
	_check(main.find_children("*", "School", false, false).size() == 1, "the school reopens")

	# a life together
	_check("house" in Story.propose_blocker(), "she asks where you'd live")
	GameState.homes[Housing.key(Story.REGION, 0)] = {"kind": "house", "start": -10.0, "days": 2.0}
	_check(Story.propose_blocker() == "", "with a house built, you can propose")
	StoryTalk.villager(&"nerissa")
	box.press("Propose")
	await _read()
	box.press("Close")
	_check(Story.flag("promised"), "she says yes")
	_hour(19.0)
	await _frames(3)
	_check(Villager.slot(&"nerissa", 19.0)[1] == "beach" and _villager(&"nerissa").present(), "and comes home in the evenings")
	GameState.energy = 20.0
	StoryTalk.villager(&"nerissa")
	box.press("Ask for a packed meal")
	_check(GameState.energy == Needs.MAX, "with something for you to eat")
	box.press("Close")

	# kept in the save
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.story))
	GameState.story = saved
	_check(Story.flag("bell") and Story.hearts(&"bram") == 8 and Story.seen(&"nerissa") == 4, "the story survives saving")

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

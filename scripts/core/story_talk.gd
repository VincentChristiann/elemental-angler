class_name StoryTalk
## What happens when you talk to someone, or to the bell.


static func say(pages: Array, choices: Array = []) -> void:
	GameState.story_opened.emit(pages, choices)


static func villager(id: StringName) -> void:
	var name_: String = Story.PEOPLE[id]["name"]
	if id == &"sallow":
		_sallow()
		return
	var met: Dictionary = Story.state()["met"]
	if not met.has(String(id)):
		met[String(id)] = true
		Story.chat(id)
		say(StoryText.MEET[id])
		return
	Story.chat(id)
	if Story.scene_ready(id):
		var n := Story.seen(id)
		Story.state()["seen"][String(id)] = n + 1
		say(StoryText.SCENES[id][n])
		SaveSystem.request_save()
		return
	var lines: Array = StoryText.CHAT[id]
	_menu(id, [name_, lines[(GameState.day + int(GameState.hour())) % lines.size()]])


static func _menu(id: StringName, page: Array) -> void:
	var choices: Array = [["Give a fish", func() -> void: _gifts(id)]]
	if id == &"nerissa":
		if Story.can_court():
			choices.append(["Give a tide knot (%dg)" % Story.KNOT_PRICE, _court])
		if Story.flag("courting") and not Story.flag("promised"):
			choices.append(["Propose", _propose])
		if Story.flag("promised"):
			choices.append(["Ask for a packed meal", _meal])
	choices.append(["Bye", Callable()])
	say([page], choices)


static func _gifts(id: StringName) -> void:
	var name_: String = Story.PEOPLE[id]["name"]
	var carried := Story.carried_kinds()
	if carried.is_empty():
		say([[name_, "A present? Your bag's empty."]])
		return
	var choices: Array = []
	for rec in carried.slice(0, 5):
		choices.append([("Cooked " if rec.cooked else "") + rec.title(), func() -> void:
			say([[name_, Story.give(id, rec)]])])
	choices.append(["Never mind", Callable()])
	say([[name_, "For me? What is it?"]], choices)


static func _court() -> void:
	if Story.give_knot():
		say(StoryText.COURT)
	else:
		say([["", "A tide knot costs %d coins." % Story.KNOT_PRICE]])


static func _propose() -> void:
	var why := Story.propose_blocker()
	if why != "":
		say([["Nerissa", why]])
		return
	Story.raise("promised")
	say(StoryText.PROPOSE)


static func _meal() -> void:
	if int(Story.state().get("meal_day", -1)) == GameState.day:
		say([["Nerissa", "You had it already. I watched you."]])
		return
	Story.state()["meal_day"] = GameState.day
	GameState.energy = Needs.MAX
	say([["Nerissa", "Bread, smoked fish, and no arguing. Eat."]])


static func _sallow() -> void:
	if not Story.flag("sallow_met"):
		say(StoryText.SALLOW_MEET, [["Take the 500 coins", func() -> void:
			Story.raise("sallow_met")
			Story.state()["owed"] = Story.LOAN
			GameState.gold += Story.LOAN
			say([["Mr. Sallow", "Splendid. I do so like to be owed."]])],
			["Refuse", func() -> void:
				Story.raise("sallow_met")
				say([["Mr. Sallow", "How principled. Principles are expensive; you'll see me again."]])]])
		return
	say([["Mr. Sallow", "Five hundred, whenever you like. I'm very patient."]], [["Repay 500", func() -> void:
		if GameState.gold < Story.LOAN:
			say([["Mr. Sallow", "Not quite, is it? No hurry. None at all."]])
			return
		GameState.gold -= Story.LOAN
		Story.state()["owed"] = 0
		SaveSystem.request_save()
		say([["Mr. Sallow", "Paid. How disappointing."]])], ["Leave", Callable()]])


static func bell() -> void:
	if not Story.flag("bell_seen"):
		Story.raise("bell_seen")
		say(StoryText.RIBBON, [["Look at the frame", bell]])
		return
	var page := ["The Bell of Tides", Story.hint()]
	if Story.flag("bell"):
		say([page])
		return
	var choices: Array = []
	if Story.can_ring():
		choices.append(["Ring the bell", ring])
	if not Story.offerings_done():
		choices.append(["Offer a fish", _offerings])
	if Story.fund() < Story.FUND_GOAL:
		choices.append(["Charity auction", _charity])
	choices.append(["Leave", Callable()])
	say([page], choices)


static func _offerings() -> void:
	var choices: Array = []
	for rec in Story.carried_kinds():
		if Story.wants(rec):
			choices.append([rec.title(), func() -> void:
				Story.offer(rec)
				bell()])
	if choices.is_empty():
		say([["The Bell of Tides", "Nothing you're carrying is asked for."]], [["Back", bell]])
		return
	choices.append(["Back", bell])
	say([["The Bell of Tides", "Give which back to the sea? It will not be yours again."]], choices)


static func _charity() -> void:
	var choices: Array = []
	for rec in Story.carried_kinds().slice(0, 5):
		choices.append([rec.title(), func() -> void:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			say(Story.charity(rec, rng), [["Back to the bell", bell]])])
	if choices.is_empty():
		say([["The Bell of Tides", "Bring a fish for the islanders to bid on."]], [["Back", bell]])
		return
	choices.append(["Back", bell])
	say([["The Bell of Tides", "Which fish shall the island bid on?"]], choices)


static func ring() -> void:
	if not Story.can_ring():
		return
	Story.raise("bell")
	Audio.play(&"coin")
	GameState.bell_rang.emit()
	say(StoryText.RING)

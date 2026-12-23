extends Node
## The title screen: Continue only with a save, New game asks before erasing,
## nothing ticks or saves while it is up, and both buttons reach the game.

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_failed += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _open_title() -> Title:
	get_tree().change_scene_to_file("res://scenes/title.tscn")
	await _frames(10)
	return get_tree().current_scene as Title


func _ready() -> void:
	Settings.enabled = false
	Townsfolk.thieves_enabled = false
	GameState.sea_events_enabled = false
	WorldState.discovery_enabled = false
	SaveSystem.save_path = "user://title_test_save.json"
	SaveSystem.enabled = true
	SaveSystem.delete_save()
	# Move out of the current scene so changing scenes keeps the test alive.
	await get_tree().process_frame
	var root := get_tree().root
	get_tree().current_scene = null
	reparent.call_deferred(root)
	await root.get_tree().process_frame
	await _frames(2)

	var title: Title = await _open_title()
	_check(title != null and not title.continue_btn.visible, "no save: no Continue button")
	_check(not SaveSystem.enabled and GameState.modal_open, "nothing saves or ticks on the title screen")
	title.options.open()
	await _frames(2)
	title.options.close()
	await _frames(2)
	_check(GameState.modal_open, "closing Options keeps the clock stopped")
	title.credits.open()
	await _frames(2)
	var credits := CreditsMenu.text()
	_check("Ghost Lupin" in credits and "Claude" not in credits, "the maker is named")
	_check(title.credits.visible and "Godot Engine" in credits and "SIL OPEN FONT LICENSE" in credits.to_upper()
			and "PERMISSION" in credits.to_upper(), "credits show, with the engine and font licences")
	title.credits.close()
	title.new_game()
	await _frames(20)
	_check(get_tree().current_scene.scene_file_path == "res://scenes/main.tscn", "New game opens the game")
	_check(SaveSystem.enabled and not get_tree().current_scene.find_children("*", "CharacterCreator", true, false).is_empty(),
			"...with saving on and the character creator")

	GameState.apply_character(Character.default_character())
	GameState.gold = 777
	_check(SaveSystem.save_game(), "a game can be saved")
	title = await _open_title()
	_check(title.continue_btn.visible and GameState.gold != 777, "a save shows Continue and the title holds a clean state")
	title.new_game()
	_check(SaveSystem.has_save() and title.new_btn.text == "Erase your save?", "New game asks before erasing")
	title.start_game()
	await _frames(20)
	_check(GameState.gold == 777, "Continue loads the save")

	title = await _open_title()
	title.new_game()
	title.new_game()
	await _frames(20)
	_check(GameState.gold != 777, "a second press starts over")

	SaveSystem.enabled = false
	SaveSystem.delete_save()
	print("RESULT: %s" % ("OK" if _failed == 0 else "%d FAILED" % _failed))
	get_tree().quit(_failed)

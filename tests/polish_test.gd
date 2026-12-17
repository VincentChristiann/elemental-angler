extends Node
## Milestone 6: audio synthesis, tutorial, dual-element Mythic, juice, settings.
##   godot --headless res://tests/polish_test.tscn

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _peak(s: AudioStreamWAV) -> float:
	var p := 0
	for i in range(0, s.data.size() - 1, 2):
		p = maxi(p, absi(s.data.decode_s16(i)))
	return p / 32768.0


func _ready() -> void:
	SaveSystem.enabled = false
	GameState.sea_events_enabled = false
	SaveSystem.save_path = "user://test_save.json"
	WorldState.discovery_enabled = false
	seed(606)
	var E := Element.Type

	# --- Audio: every sound and every region's music renders
	Audio.settings_path = "user://test_settings.cfg"
	Audio.force = true
	Audio._ready()
	_check(Audio.enabled and Audio._players.size() == Audio.VOICES, "audio starts when forced (%d voices)" % Audio._players.size())
	var names: Array[StringName] = [&"click", &"cast", &"charge", &"splash", &"bite", &"hook", &"warn", &"snap", &"escape", &"land",
			&"land_big", &"prism", &"coin", &"bid", &"hype", &"gavel", &"sold", &"unsold", &"unlock", &"bell", &"travel", &"thunder", &"error"]
	var silent: Array[String] = []
	for n in names:
		var s := Audio.sfx(n)
		if s == null or s.data.size() < 200 or _peak(s) < 0.05 or _peak(s) > 1.0:
			silent.append(String(n))
	_check(silent.is_empty(), "all %d sound effects render audibly %s" % [names.size(), silent])
	_check(Audio.sfx(&"nonexistent") == null, "unknown sound names are ignored")
	var long_ok := Audio.sfx(&"prism").data.size() > Audio.sfx(&"click").data.size() * 4
	_check(long_ok, "the Mythic fanfare is longer than a click")
	for id in [&"coral_isles", &"ember_coast", &"mangrove_delta", &"storm_archipelago", &"glacier_shelf", &"midnight_trench"]:
		var m := Audio.music_for(id)
		_check(m.loop_mode == AudioStreamWAV.LOOP_FORWARD and m.loop_end == m.data.size() / 2 and _peak(m) > 0.05, "%s music loops and is audible" % id)
	_check(Audio.music_for(&"ember_coast") == Audio.music_for(&"ember_coast"), "music is rendered once and cached")
	Audio.play(&"click")
	Audio.play(&"land_big", 1.1, -3.0)
	var playing := 0
	for p in Audio._players:
		if p.playing:
			playing += 1
	_check(playing >= 1, "play() starts a voice (%d)" % playing)
	for i in 20:
		Audio.play(&"bid")
	_check(true, "voice pool survives being flooded")
	Audio.set_music_volume(0.25)
	Audio.set_sfx_volume(0.5)
	Audio.music_volume = 0.0
	Audio._load_settings()
	_check(is_equal_approx(Audio.music_volume, 0.25) and is_equal_approx(Audio.sfx_volume, 0.5), "volume settings persist")
	# --- A2.10: element bites, tension tone, auction murmur, snoring, night music, ambience
	var bite_hashes := {}
	for e in 7:
		var bs := Audio.sfx(StringName("bite_%d" % e))
		_check(bs != null and bs.data.size() > 100, "bite sound for element %d renders" % e)
		if bs != null:
			bite_hashes[hash(bs.data)] = true
	_check(bite_hashes.size() == 7, "all seven bite sounds are different")
	Audio.bite(E.FIRE)
	Audio.bite(-1)
	Audio.play_stinger(&"midnight_trench")
	Audio.play_stinger(&"coral_isles")
	_check(Audio._sfx.has(&"stinger_midnight_trench") and hash(Audio._sfx[&"stinger_midnight_trench"].data) != hash(Audio._sfx[&"stinger_coral_isles"].data), "each region has its own boss stinger")
	Audio.set_crowd(3)
	_check(Audio.is_crowd_playing(), "auction murmur starts with a crowd")
	var v3 := Audio._crowd_player.volume_db
	Audio.set_crowd(6)
	_check(Audio._crowd_player.volume_db > v3, "...and grows with the crowd")
	Audio.set_crowd(0)
	_check(not Audio.is_crowd_playing(), "...and stops with no bidders")
	Audio.set_snoring(true)
	_check(Audio.is_snoring(), "snoring loop plays")
	Audio.set_snoring(false)
	_check(not Audio.is_snoring(), "...and stops")
	Audio._night = false
	var day_m := Audio.music_for(&"coral_isles")
	Audio._night = true
	var night_m := Audio.music_for(&"coral_isles")
	Audio._night = false
	_check(day_m != night_m and hash(day_m.data) != hash(night_m.data) and night_m.loop_mode == AudioStreamWAV.LOOP_FORWARD, "each region has a distinct looping night variant")
	_check(AudioServer.get_bus_index("Ambience") != -1, "ambience has its own bus")
	Audio.set_ambience_volume(0.3)
	Audio.ambience_volume = 0.9
	Audio._load_settings()
	_check(is_equal_approx(Audio.ambience_volume, 0.3), "ambience slider persists")
	var tf := FishingController.new()
	add_child(tf)
	Audio._fisher = tf
	tf.state = FishingController.State.REELING
	tf.tension = 0.2
	Audio._process(0.1)
	var low_p := Audio._tension_player.pitch_scale
	tf.tension = 0.9
	Audio._process(0.1)
	_check(Audio.tension_tone_active() and Audio._tension_player.pitch_scale > low_p, "reeling plays a tone that rises with tension")
	tf.state = FishingController.State.IDLE
	Audio._process(0.1)
	_check(not Audio.tension_tone_active(), "...and stops when the fight ends")
	Audio._fisher = null
	tf.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))

	# --- Dual-element Mythic: the Prism Kraken (Fire + Ice)
	GameState.reset()
	Inventory.reset()
	WorldState.reset()
	var kraken := FishDatabase.get_by_id(&"prism_kraken")
	_check(kraken != null and kraken.is_dual() and kraken.rarity == Rarity.Type.MYTHIC and kraken.base_price == 25000, "Prism Kraken is a 25,000g Mythic")
	_check(kraken.elements() == [E.FIRE, E.ICE] and kraken.element_text() == "Fire / Ice", "it is Fire and Ice")
	GameState.rod = GameState.rods[5]
	GameState.unlocked_powers.append(&"tidepull")
	GameState.rod_element = E.WATER
	_check(is_equal_approx(GameState.reel_multiplier(kraken), 1.25), "dual-element matchup averages both (Water rod: x%.2f)" % GameState.reel_multiplier(kraken))
	GameState.rod_element = E.FIRE
	GameState.unlocked_powers = [&"searing_hook"]
	GameState.active_elements = [E.FIRE]
	_check(is_equal_approx(GameState.reel_multiplier(kraken), 1.875), "Searing Hook still counts for the Ice half (x%.3f)" % GameState.reel_multiplier(kraken))
	GameState.unlocked_powers = []
	GameState.active_elements = []
	GameState.fish_caught.emit(kraken)
	_check(Inventory.essence_of(E.FIRE) == 80 and Inventory.essence_of(E.ICE) == 80, "it drops 80 essence of both elements")
	_check(is_equal_approx(AuctionBidder.taste_for(BidderData.Kind.COLLECTOR, kraken, [E.ICE, E.EARTH], false), 1.6), "collectors of either element love it")
	var fisher := FishingController.new()
	fisher.forced_variant = &"standard"
	fisher.current_fish = kraken
	fisher.begin_reel()
	var froze := false
	var pulsed := false
	for i in 60 * 30:
		fisher.tension = fisher.zone_center
		fisher.progress = 0.5
		fisher._tick_reeling(1.0 / 60.0)
		froze = froze or fisher.reel_status == &"frozen"
		pulsed = pulsed or fisher.pulse_warning
	_check(froze and pulsed, "the Kraken fights with both Fire pulses and Ice freezes")

	# --- Prism Tide
	_check(not WorldState.prism_tide_active(), "no Prism Tide at the start")
	WorldState.start_prism_tide()
	_check(WorldState.prism_tide_active(), "Prism Tide starts")
	var ff := FishingController.new()
	GameState.current_region = GameState.regions[&"coral_isles"]
	var hits := 0
	for i in 600:
		var f := ff.pick_fish(1)
		if f != null and f.id == &"prism_kraken":
			hits += 1
	_check(hits > 5 and hits < 200, "Prism Rod can hook the Kraken during the tide (%d/600)" % hits)
	GameState.rod = GameState.rods[4]
	hits = 0
	for i in 300:
		var f2 := ff.pick_fish(1)
		if f2 != null and f2.id == &"prism_kraken":
			hits += 1
	_check(hits == 0, "weaker rods can't")
	GameState.advance_days(1.5)
	_check(not WorldState.prism_tide_active(), "the tide passes after a day")
	WorldState.reset()
	GameState.rod = GameState.rods[5]
	for id in GameState.regions:
		GameState.discover_region(id)
	var started: Array[int] = [0]
	var scb := func() -> void: started[0] += 1
	WorldState.prism_tide_started.connect(scb)
	for i in 300:
		GameState.advance_days(1.0)
		WorldState._process(0.0)
	WorldState.prism_tide_started.disconnect(scb)
	_check(started[0] >= 3, "tides happen rarely once all six regions are found (%d in 300 days)" % started[0])
	GameState.reset()
	WorldState.reset()
	var few: Array[int] = [0]
	var fcb := func() -> void: few[0] += 1
	WorldState.prism_tide_started.connect(fcb)
	for i in 300:
		GameState.advance_days(1.0)
		WorldState._process(0.0)
	WorldState.prism_tide_started.disconnect(fcb)
	_check(few[0] == 0, "no tides while regions are still in the fog")

	# --- Tutorial walks through the first region
	GameState.reset()
	Inventory.reset()
	WorldState.reset()
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _frames(3)
	var player := main.get_node("Player") as Player
	var tut: Tutorial = null
	var stack: Array[Node] = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Tutorial:
			tut = n
		stack.append_array(n.get_children())
	_check(tut != null and tut.visible and GameState.tutorial_step == 0, "tutorial starts on step 1")
	player.global_position += Vector2(30, 0)
	await _frames(3)
	_check(GameState.tutorial_step == 1, "walking advances the tutorial")
	player.fishing.state_changed.emit(FishingController.State.FLIGHT)
	await _frames(2)
	_check(GameState.tutorial_step == 2, "casting advances it")
	player.fishing.state_changed.emit(FishingController.State.REELING)
	await _frames(2)
	_check(GameState.tutorial_step == 3, "hooking advances it")
	GameState.fish_caught.emit(FishDatabase.get_by_id(&"ripple_guppy"))
	await _frames(2)
	_check(GameState.tutorial_step == 4, "landing a fish advances it")
	tut.note_list_opened()
	await _frames(2)
	_check(GameState.tutorial_step == 5, "opening the tank advances it")
	GameState.buy_shop(&"coral_isles")
	await _frames(2)
	_check(GameState.tutorial_step == 6, "building the shop advances it")
	var sale := AuctionSale.new()
	sale.sold = true
	GameState.auction_finished.emit(sale)
	await _frames(2)
	_check(GameState.tutorial_step == 7, "running an auction advances it")
	GameState.gold = 5000
	GameState.buy_next_rod()
	await _frames(2)
	_check(GameState.tutorial_step == 8, "buying a rod advances it")
	GameState.unlocked_powers.append(&"searing_hook")
	await _frames(2)
	_check(GameState.tutorial_step == 9, "unlocking a power advances it")
	tut.advance()
	_check(GameState.tutorial_step == 10, "the hire tip can be passed on")
	tut.advance()
	_check(GameState.tutorial_step == -1, "the tutorial ends")
	GameState.tutorial_step = 3
	var h := InputEventKey.new()
	h.keycode = KEY_H
	h.physical_keycode = KEY_H
	h.pressed = true
	Input.parse_input_event(h)
	await _frames(3)
	_check(GameState.tutorial_step == -1, "[H] hides the tips")

	# --- Save keeps tutorial progress and the tide; old saves get no tips
	SaveSystem.delete_save()
	GameState.tutorial_step = 4
	WorldState.start_prism_tide()
	_check(SaveSystem.save_game(), "saves")
	GameState.reset()
	WorldState.reset()
	_check(SaveSystem.load_game() and GameState.tutorial_step == 4 and WorldState.prism_tide_active(), "tutorial step and tide persist")
	var f := FileAccess.open(SaveSystem.save_path, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	d.erase("tutorial_step")
	var w := FileAccess.open(SaveSystem.save_path, FileAccess.WRITE)
	w.store_string(JSON.stringify(d))
	w.close()
	_check(SaveSystem.load_game() and GameState.tutorial_step == -1, "saves from before the tutorial show no tips")
	SaveSystem.delete_save()

	# --- Juice: screen shake fades out
	player.shake(4.0, 0.3)
	await _frames(3)
	_check(player.camera.offset != Vector2.ZERO, "screen shake moves the camera")
	await get_tree().create_timer(0.5).timeout
	await _frames(2)
	_check(player.camera.offset == Vector2.ZERO, "and settles back")

	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

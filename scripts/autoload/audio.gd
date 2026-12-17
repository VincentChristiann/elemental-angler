extends Node
## Autoload: all sound, synthesized in code (placeholder audio; no asset files).
## Sound effects are small additive/noise recipes rendered once on first use.
## Each region gets a looping ambient pad, and rain/snow/storms get a noise bed.
## Silent in headless runs unless `force` is set (the audio test does that).

const RATE := 22050
const MUSIC_RATE := 11025
const VOICES := 8

var enabled := true
var force := false
var music_volume := 0.7
var sfx_volume := 0.8
var settings_path := "user://settings.cfg"

var _sfx: Dictionary = {}     # name -> AudioStreamWAV
var _music: Dictionary = {}   # region id -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _rain_stream: AudioStreamWAV
var _rng := RandomNumberGenerator.new()  # own RNG: never disturbs seeded gameplay/tests
var _music_region: StringName = &""
var _last_coin := 0.0
var _unlocked_count := 0
var _tween: Tween


func _ready() -> void:
	_rng.seed = 12345
	enabled = force or DisplayServer.get_name() != "headless"
	_load_settings()
	if not enabled:
		return
	_setup_buses()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	_rain_player = AudioStreamPlayer.new()
	_rain_player.bus = "SFX"
	add_child(_rain_player)
	_hook_up()
	get_tree().node_added.connect(_on_node_added)


func _hook_up() -> void:
	GameState.fish_caught.connect(func(f: FishData) -> void:
		play(&"prism" if f.rarity >= Rarity.Type.MYTHIC else (&"land_big" if f.rarity >= Rarity.Type.EPIC else &"land")))
	GameState.region_changed.connect(func(r: RegionData) -> void:
		play(&"travel")
		play_music(r.id))
	GameState.powers_changed.connect(func() -> void:
		if GameState.unlocked_powers.size() > _unlocked_count:
			play(&"unlock")
		_unlocked_count = GameState.unlocked_powers.size())
	WorldState.event_started.connect(func(rid: StringName, _e: EventData) -> void:
		if rid == GameState.current_region.id:
			play(&"bell"))
	WorldState.prism_tide_started.connect(func() -> void: play(&"prism"))
	WorldState.weather_changed.connect(_on_weather_changed)
	_unlocked_count = GameState.unlocked_powers.size()
	play_music(GameState.current_region.id)
	_on_weather_changed(WorldState.weather)


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(func() -> void: play(&"click"))


## Called when a sale pays out (the shop menu knows the amount).
func coin() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_coin > 0.15:
		_last_coin = now
		play(&"coin")


# --- Playback ------------------------------------------------------------------

func play(sound: StringName, pitch := 1.0, volume_db := 0.0) -> void:
	if not enabled or _players.is_empty():
		return
	var stream := sfx(sound)
	if stream == null:
		return
	var voice: AudioStreamPlayer = null
	for p in _players:
		if not p.playing:
			voice = p
			break
	if voice == null:
		voice = _players[0]
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.volume_db = volume_db
	voice.play()


func sfx(sound: StringName) -> AudioStreamWAV:
	if not _sfx.has(sound):
		var notes: Array = _recipe(sound)
		if notes.is_empty():
			return null
		_sfx[sound] = _render(notes, _length(notes), RATE)
	return _sfx[sound]


func play_music(region_id: StringName) -> void:
	if not enabled or _music_player == null or region_id == _music_region:
		return
	_music_region = region_id
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if _music_player.playing:
		_tween.tween_property(_music_player, "volume_db", -40.0, 0.6)
	_tween.tween_callback(func() -> void:
		_music_player.stream = music_for(region_id)
		_music_player.volume_db = -40.0
		_music_player.play())
	_tween.tween_property(_music_player, "volume_db", -6.0, 1.2)


func music_for(region_id: StringName) -> AudioStreamWAV:
	if not _music.has(region_id):
		_music[region_id] = _render_music(region_id)
	return _music[region_id]


func _on_weather_changed(id: StringName) -> void:
	if not enabled or _rain_player == null:
		return
	if id in [&"rain", &"storm", &"snow", &"fog"]:
		if _rain_stream == null:
			_rain_stream = _render_noise_bed()
		_rain_player.stream = _rain_stream
		_rain_player.volume_db = {&"rain": -20.0, &"storm": -14.0, &"snow": -30.0, &"fog": -34.0}[id]
		if not _rain_player.playing:
			_rain_player.play()
	else:
		_rain_player.stop()
	if id == &"storm":
		play(&"thunder")


# --- Settings ------------------------------------------------------------------

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func _apply_volumes() -> void:
	if not enabled:
		return
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(music_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(sfx_volume, 0.0001)))


func _setup_buses() -> void:
	for b in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")
	_apply_volumes()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(settings_path)


# --- Sound recipes -----------------------------------------------------------------

func _n(t: float, dur: float, f0: float, f1 := -1.0, wave := "sine", vol := 0.5, decay := 2.0, lp := 1.0) -> Dictionary:
	return {"t": t, "dur": dur, "f0": f0, "f1": f0 if f1 < 0.0 else f1, "wave": wave, "vol": vol, "decay": decay, "lp": lp}


func _recipe(sound: StringName) -> Array:
	match sound:
		&"click":
			return [_n(0.0, 0.05, 880.0, 660.0, "square", 0.18, 1.5)]
		&"cast":
			return [_n(0.0, 0.28, 300.0, 1100.0, "sine", 0.3, 1.2), _n(0.0, 0.28, 0.0, -1.0, "noise", 0.25, 1.0, 0.5)]
		&"charge":
			return [_n(0.0, 0.06, 440.0, 520.0, "tri", 0.2, 1.0)]
		&"splash":
			return [_n(0.0, 0.35, 0.0, -1.0, "noise", 0.4, 2.5, 0.35), _n(0.0, 0.12, 500.0, 200.0, "sine", 0.2)]
		&"bite":
			return [_n(0.0, 0.09, 1250.0, -1.0, "sine", 0.45, 1.5), _n(0.11, 0.09, 1250.0, -1.0, "sine", 0.45, 1.5)]
		&"hook":
			return [_n(0.0, 0.14, 400.0, 1300.0, "square", 0.22, 1.5)]
		&"warn":
			return [_n(0.0, 0.06, 950.0, -1.0, "square", 0.16, 1.0)]
		&"snap":
			return [_n(0.0, 0.22, 0.0, -1.0, "noise", 0.5, 3.0, 0.8), _n(0.0, 0.25, 180.0, 60.0, "sine", 0.4)]
		&"escape":
			return [_n(0.0, 0.45, 620.0, 180.0, "tri", 0.35, 1.4)]
		&"land":
			return _arp([523.0, 659.0, 784.0, 1047.0], 0.09, "tri", 0.4)
		&"land_big":
			return _arp([392.0, 523.0, 659.0, 784.0, 1047.0, 1319.0], 0.1, "tri", 0.4) + [_n(0.55, 0.7, 523.0, -1.0, "sine", 0.3, 1.2), _n(0.55, 0.7, 784.0, -1.0, "sine", 0.25, 1.2)]
		&"prism":
			return _arp([392.0, 494.0, 587.0, 740.0, 880.0, 988.0, 1175.0, 1480.0, 1760.0], 0.09, "sine", 0.4) \
					+ [_n(0.8, 1.0, 880.0, -1.0, "sine", 0.3, 1.0), _n(0.8, 1.0, 1109.0, -1.0, "sine", 0.25, 1.0)]
		&"coin":
			return [_n(0.0, 0.06, 1319.0, -1.0, "square", 0.2, 1.2), _n(0.06, 0.16, 1760.0, -1.0, "square", 0.2, 2.0)]
		&"bid":
			return [_n(0.0, 0.05, 740.0, -1.0, "tri", 0.3, 1.5)]
		&"hype":
			return [_n(0.0, 0.14, 500.0, 950.0, "tri", 0.32, 1.2)]
		&"gavel":
			return [_n(0.0, 0.1, 0.0, -1.0, "noise", 0.5, 3.0, 0.6), _n(0.0, 0.18, 130.0, 70.0, "sine", 0.55, 2.0)]
		&"sold":
			return [_n(0.0, 0.06, 1319.0, -1.0, "square", 0.2, 1.2), _n(0.07, 0.06, 1568.0, -1.0, "square", 0.2, 1.2), _n(0.14, 0.3, 2093.0, -1.0, "square", 0.2, 2.0)]
		&"unsold":
			return [_n(0.0, 0.35, 330.0, 200.0, "tri", 0.35, 1.3)]
		&"unlock":
			return _arp([660.0, 880.0, 1320.0], 0.1, "sine", 0.4)
		&"bell":
			return [_n(0.0, 0.5, 988.0, -1.0, "sine", 0.35, 2.5), _n(0.18, 0.7, 1319.0, -1.0, "sine", 0.35, 2.5)]
		&"travel":
			return [_n(0.0, 0.7, 196.0, -1.0, "tri", 0.4, 1.3), _n(0.3, 0.9, 262.0, -1.0, "tri", 0.4, 1.3)]
		&"thunder":
			return [_n(0.0, 1.4, 0.0, -1.0, "noise", 0.7, 1.6, 0.06)]
		&"error":
			return [_n(0.0, 0.18, 200.0, 150.0, "square", 0.25, 1.0)]
	return []


func _arp(freqs: Array, step: float, wave: String, vol: float) -> Array:
	var out: Array = []
	for i in freqs.size():
		out.append(_n(i * step, 0.28, freqs[i], -1.0, wave, vol, 2.0))
	return out


func _length(notes: Array) -> float:
	var t := 0.0
	for n: Dictionary in notes:
		t = maxf(t, float(n["t"]) + float(n["dur"]))
	return t + 0.02


## Mixes note dictionaries into a mono 16-bit stream.
func _render(notes: Array, total: float, rate: int) -> AudioStreamWAV:
	var n := int(total * rate)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for note: Dictionary in notes:
		var start := int(float(note["t"]) * rate)
		var count := int(float(note["dur"]) * rate)
		var f0: float = note["f0"]
		var f1: float = note["f1"]
		var vol: float = note["vol"]
		var decay: float = note["decay"]
		var lp: float = note["lp"]
		var wave: String = note["wave"]
		var phase := 0.0
		var last := 0.0
		var attack := 0.004 * rate
		for i in count:
			var idx := start + i
			if idx >= n:
				break
			var u := float(i) / float(count)
			phase += lerpf(f0, f1, u) / rate
			var v := 0.0
			match wave:
				"sine":
					v = sin(TAU * phase)
				"square":
					v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				"tri":
					v = 4.0 * absf(fmod(phase, 1.0) - 0.5) - 1.0
				"noise":
					last = lerpf(last, _rng.randf() * 2.0 - 1.0, lp)
					v = last
			buf[idx] += v * minf(1.0, i / attack) * pow(1.0 - u, decay) * vol
	return _to_stream(buf, rate, false)


func _to_stream(buf: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = buf.size()
	return s


func _render_noise_bed() -> AudioStreamWAV:
	var n := RATE * 2
	var buf := PackedFloat32Array()
	buf.resize(n)
	var last := 0.0
	for i in n:
		last = lerpf(last, _rng.randf() * 2.0 - 1.0, 0.4)
		buf[i] = last * 0.5
	return _to_stream(buf, RATE, true)


## Region ambience: four slow chords (root MIDI + intervals) with a sparse pluck
## melody on top. Each chord fades in and out, so the loop is seamless.
const MUSIC := {
	&"coral_isles": {"roots": [60, 57, 53, 55], "scale": [0, 4, 7, 12], "mode": [0, 4, 7]},
	&"ember_coast": {"roots": [50, 46, 53, 48], "scale": [0, 3, 7, 10], "mode": [0, 3, 7]},
	&"mangrove_delta": {"roots": [45, 41, 43, 40], "scale": [0, 3, 7, 12], "mode": [0, 3, 7]},
	&"storm_archipelago": {"roots": [52, 48, 55, 50], "scale": [0, 3, 7, 10], "mode": [0, 3, 7]},
	&"glacier_shelf": {"roots": [64, 62, 59, 57], "scale": [0, 4, 7, 11], "mode": [0, 4, 7]},
	&"midnight_trench": {"roots": [42, 41, 38, 40], "scale": [0, 3, 6, 9], "mode": [0, 3, 6]},
}


func _render_music(region_id: StringName) -> AudioStreamWAV:
	var def: Dictionary = MUSIC.get(region_id, MUSIC[&"coral_isles"])
	var chord_len := 3.0
	var total := chord_len * 4.0
	var n := int(total * MUSIC_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var roots: Array = def["roots"]
	var mode: Array = def["mode"]
	var scale: Array = def["scale"]
	for c in 4:
		var c0 := int(c * chord_len * MUSIC_RATE)
		var cn := int(chord_len * MUSIC_RATE)
		for iv: int in mode:
			var f := 440.0 * pow(2.0, (float(roots[c]) + iv - 69.0) / 12.0)
			for i in cn:
				var env := pow(sin(PI * float(i) / float(cn)), 0.7)
				buf[c0 + i] += (sin(TAU * f * i / MUSIC_RATE) + 0.3 * sin(TAU * f * 2.0 * i / MUSIC_RATE)) * env * 0.09
	# Sparse pluck melody: eight notes per chord slot, some rests.
	var mrng := RandomNumberGenerator.new()
	mrng.seed = hash(region_id)
	for step in 16:
		if mrng.randf() < 0.35:
			continue
		var midi: float = float(roots[step / 4]) + 12.0 + float(scale[mrng.randi() % scale.size()])
		var f := 440.0 * pow(2.0, (midi - 69.0) / 12.0)
		var s0 := int(step * (total / 16.0) * MUSIC_RATE)
		var cnt := int(1.4 * MUSIC_RATE)
		for i in cnt:
			if s0 + i >= n:
				break
			buf[s0 + i] += sin(TAU * f * i / MUSIC_RATE) * pow(1.0 - float(i) / cnt, 3.0) * 0.07
	return _to_stream(buf, MUSIC_RATE, true)

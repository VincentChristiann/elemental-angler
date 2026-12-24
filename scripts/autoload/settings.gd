extends Node
## Autoload: player options that belong to the machine, not the save game:
## accessibility, mini-game assist, text size and remapped keys. Stored in
## user://settings.cfg next to the audio volumes.

signal changed

const TEXT_SCALES: Array[float] = [1.0, 1.25, 1.5]
## Rebindable actions: id -> label. Menus and the numbers 1-3 stay fixed.
const REMAPPABLE := {
	&"action": "Cast / hook / reel",
	&"interact": "Interact",
	&"toggle_catches": "Catch list",
	&"attunement": "Powers",
	&"collection": "Collection",
	&"cycle_bait": "Cycle bait",
	&"journal": "Journal",
	&"power": "Travel power (Ice Path)",
	&"minimap": "Minimap size",
	&"run": "Run (hold)",
	&"skills": "Skills",
	&"world_map": "World map",
}

var path := "user://settings.cfg"
var enabled := true  ## tests turn this off so they never touch the real file

var colorblind := false      ## shapes next to element colours
var large_bar := false       ## a fatter tension bar
var no_flash := false        ## no full-screen flashes or lightning
var zone_scale := 1.0        ## mini-game assist: 0.7 hard ... 1.4 easy
var text_scale_index := 0
var keys: Dictionary = {}    ## action -> physical keycode
## True draws the old code-drawn art instead of the sprites. F10 (debug builds)
## switches, so the two can be compared. Anything without a sprite yet is
## code-drawn either way.
var placeholder_art := false


## Filling a phone's millions of pixels is what makes it crawl. Draw at the
## game's own 480x270 and let the screen scale that up.
func phone_screen(window: Window) -> void:
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT


func _ready() -> void:
	if OS.has_feature("mobile"):
		phone_screen(get_window())
		Engine.max_fps = 60
		Touch.on = DisplayServer.is_touchscreen_available()
	load_settings()


func text_scale() -> float:
	return TEXT_SCALES[clampi(text_scale_index, 0, TEXT_SCALES.size() - 1)]


func set_option(option: StringName, value: Variant) -> void:
	match option:
		&"colorblind": colorblind = bool(value)
		&"large_bar": large_bar = bool(value)
		&"no_flash": no_flash = bool(value)
		&"zone_scale": zone_scale = clampf(float(value), 0.7, 1.4)
		&"text_scale_index": text_scale_index = clampi(int(value), 0, TEXT_SCALES.size() - 1)
	save_settings()
	changed.emit()


## Rebind one action to a single key (keeps any mouse or gamepad events).
func remap(action: StringName, keycode: Key) -> void:
	if not REMAPPABLE.has(action):
		return
	keys[action] = int(keycode)
	_apply_key(action, keycode)
	save_settings()
	changed.emit()


func key_text(action: StringName) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
	return "-"


func reset_keys() -> void:
	keys.clear()
	InputMap.load_from_project_settings()
	save_settings()
	changed.emit()


func _apply_key(action: StringName, keycode: Key) -> void:
	var evs := InputMap.action_get_events(action)
	var replaced := false
	for ev in evs:
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
			if not replaced:
				var nk := InputEventKey.new()
				nk.physical_keycode = keycode
				InputMap.action_add_event(action, nk)
				replaced = true
	if not replaced:
		var nk2 := InputEventKey.new()
		nk2.physical_keycode = keycode
		InputMap.action_add_event(action, nk2)


func load_settings() -> void:
	if not enabled:
		return
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	colorblind = bool(cfg.get_value("access", "colorblind", false))
	large_bar = bool(cfg.get_value("access", "large_bar", false))
	no_flash = bool(cfg.get_value("access", "no_flash", false))
	zone_scale = clampf(float(cfg.get_value("access", "zone_scale", 1.0)), 0.7, 1.4)
	text_scale_index = clampi(int(cfg.get_value("access", "text_scale", 0)), 0, TEXT_SCALES.size() - 1)
	if cfg.has_section("keys"):
		for a in cfg.get_section_keys("keys"):
			var act := StringName(a)
			if REMAPPABLE.has(act) and InputMap.has_action(act):
				keys[act] = int(cfg.get_value("keys", a))
				_apply_key(act, int(keys[act]) as Key)


func save_settings() -> void:
	if not enabled:
		return
	var cfg := ConfigFile.new()
	cfg.load(path)  # keep the audio section
	cfg.set_value("access", "colorblind", colorblind)
	cfg.set_value("access", "large_bar", large_bar)
	cfg.set_value("access", "no_flash", no_flash)
	cfg.set_value("access", "zone_scale", zone_scale)
	cfg.set_value("access", "text_scale", text_scale_index)
	for a in keys:
		cfg.set_value("keys", String(a), keys[a])
	cfg.save(path)

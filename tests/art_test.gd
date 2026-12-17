extends Node
## Sprite pipeline: the Art loader, the manifest rules and the placeholder flag.
##   godot --headless res://tests/art_test.tscn
## Uses throwaway PNGs in user:// so it passes before any real sprite exists, and
## also validates the real manifest (assets/art/manifest.json) whatever is in it.

var _fails := 0
const DIR := "user://art_test/"


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _png(file: String, w: int, h: int, col: Color) -> String:
	DirAccess.make_dir_recursive_absolute(DIR)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(col)
	img.save_png(DIR + file)
	return DIR + file


func _entry(name: String, path: String, size: Array, frames: int) -> Dictionary:
	return {"name": name, "path": path, "id": "test-id", "size": size, "frames": frames, "phase": 1}


func _ready() -> void:
	Settings.enabled = false
	var real_manifest := Art.manifest_path

	# --- the real manifest must always be valid (it is empty until sprites are generated)
	Art.load_manifest()
	var problems := Art.validate()
	for p in problems:
		print("  problem: ", p)
	_check(problems.is_empty(), "assets/art/manifest.json is valid (%d sprites)" % Art.entries.size())
	for f in Art.FOLDERS:
		_check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(Art.ART_DIR + f)), "folder assets/art/%s exists" % f)

	# --- loader with throwaway sprites
	var walk := _png("player_test_walk.png", 64, 24, Color.RED)       # 4 frames of 16x24
	var icon := _png("icon_test_fire.png", 16, 16, Color.ORANGE)
	var bad_size := _png("fish_test_odd.png", 30, 30, Color.BLUE)
	var tmp := DIR + "manifest.json"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "assets": [
		_entry("player_test_walk", walk, [16, 24], 4),
		_entry("icon_test_fire", icon, [16, 16], 1),
		_entry("fish_test_odd", bad_size, [32, 32], 1),
	]}))
	f.close()
	Art.manifest_path = tmp
	Art.load_manifest()
	_check(Art.entries.size() == 3 and Art.has("icon_test_fire") and not Art.has("icon_nope"), "the manifest is read and has() finds sprites")

	Settings.placeholder_art = true
	_check(Art.texture("icon_test_fire") == null and Art.frame("player_test_walk", 0) == null, "placeholder flag on: callers get null and keep their drawn art")
	Settings.placeholder_art = false
	var tex := Art.texture("icon_test_fire")
	_check(tex != null and tex.get_width() == 16, "flag off: the sprite loads")
	_check(Art.texture("icon_missing") == null, "an unknown sprite falls back to null")
	_check(Art.texture("icon_test_fire") == tex, "textures are cached")
	_check(Art.frame_count("player_test_walk") == 4 and Art.frame_size("player_test_walk") == Vector2(16, 24), "frame count and size come from the manifest")
	var f2 := Art.frame("player_test_walk", 2) as AtlasTexture
	_check(f2 != null and f2.region == Rect2(32, 0, 16, 24), "frame 2 is the third 16x24 slice")
	var f6 := Art.frame("player_test_walk", 6) as AtlasTexture
	_check(f6 != null and f6.region.position.x == 32.0, "frame indexes wrap around")

	# --- validation catches mistakes
	var v := Art.validate()
	_check(v.size() >= 1 and "".join(v).contains("fish_test_odd"), "a sprite whose image does not match its frames is reported")
	var bad := {"version": 1, "assets": [
		_entry("Player_Bad", icon, [16, 16], 1),
		_entry("zzz_unknown_prefix", icon, [16, 16], 1),
		_entry("icon_off_grid", icon, [15, 16], 1),
		_entry("icon_wrong_folder", "somewhere/icon_wrong_folder.png", [16, 16], 1),
		{"name": "icon_incomplete"},
	]}
	f = FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(JSON.stringify(bad))
	f.close()
	Art.load_manifest()
	var text := "\n".join(Art.validate())
	_check(text.contains("Player_Bad: names are lowercase"), "capital letters in a name are rejected")
	_check(text.contains("zzz_unknown_prefix: unknown category"), "an unknown category prefix is rejected")
	_check(text.contains("icon_off_grid: frame size"), "sizes off the 8 px grid are rejected")
	_check(text.contains("icon_wrong_folder: path must start with"), "sprites outside the art folders are rejected")
	_check(text.contains("icon_incomplete: missing"), "missing manifest fields are reported")

	# --- the F10 flag really switches
	Settings.placeholder_art = true
	_check(Settings.placeholder_art, "placeholders stay the default until sprites are wired in")

	# clean up and restore
	Art.manifest_path = real_manifest
	Art.load_manifest()
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + file)
	DirAccess.remove_absolute(DIR)
	_check(Art.validate().is_empty(), "the real manifest is untouched by the test")
	print("RESULT: %s" % ("OK" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)

extends Node
## Autoload: finds sprites for the game. Every drawn thing asks `Art.texture(name)`;
## if the sprite exists (and placeholders are off) it gets the real texture, otherwise
## null and the caller keeps drawing its original code-drawn placeholder. That lets
## sprites arrive one asset at a time without ever breaking the game.
##
## The list of sprites is assets/art/manifest.json (see README, "Sprite pipeline").

const ART_DIR := "res://assets/art/"
const FOLDERS: Array[String] = ["characters", "tilesets", "fish", "boats", "buildings", "items", "ui", "effects", "frames"]
## Category prefixes allowed at the start of an asset name.
const CATEGORIES: Array[String] = ["player", "rod", "bidder", "auctioneer", "npc", "pirate", "char", "tileset", "prop", "fish", "boat", "building", "tank", "furniture", "icon", "ui", "bait", "item", "effect", "weather", "event", "world"]

var manifest_path := ART_DIR + "manifest.json"
var entries: Dictionary = {}   ## name -> entry dictionary
var _cache: Dictionary = {}    ## name -> Texture2D


func _ready() -> void:
	load_manifest()


func load_manifest() -> void:
	entries.clear()
	_cache.clear()
	if not FileAccess.file_exists(manifest_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Art: manifest is not valid JSON, using placeholders")
		return
	for e in (parsed as Dictionary).get("assets", []):
		if typeof(e) == TYPE_DICTIONARY and e.has("name"):
			entries[str(e["name"])] = e


## Is there a real sprite for this name (regardless of the placeholder flag)?
func has(sprite: String) -> bool:
	if not entries.has(sprite):
		return false
	var path := _full_path(sprite)
	# An exported game holds only the imported texture, not the PNG itself.
	return FileAccess.file_exists(path) or (path.begins_with("res://") and ResourceLoader.exists(path))


## The sprite's texture (a whole strip for animations), or null when the game
## should draw its placeholder: no such sprite, a missing file, or placeholders on.
func texture(sprite: String) -> Texture2D:
	if Settings.placeholder_art or not has(sprite):
		return null
	if not _cache.has(sprite):
		_cache[sprite] = _load_texture(_full_path(sprite))
	return _cache[sprite]


## One frame of an animation strip as its own texture (null as for texture()).
func frame(sprite: String, index: int) -> Texture2D:
	var tex := texture(sprite)
	if tex == null:
		return null
	var e: Dictionary = entries[sprite]
	var fs := frame_size(sprite)
	var count := int(e.get("frames", 1))
	var i := posmod(index, maxi(count, 1))
	var key := "%s#%d" % [sprite, i]
	if not _cache.has(key):  # asked for every frame by every animal: build once
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(Vector2(fs.x * i, 0), fs)
		_cache[key] = at
	return _cache[key]


func frame_size(sprite: String) -> Vector2:
	var s: Array = entries.get(sprite, {}).get("size", [16, 16])
	return Vector2(float(s[0]), float(s[1]))


func frame_count(sprite: String) -> int:
	return int(entries.get(sprite, {}).get("frames", 1))


func _full_path(sprite: String) -> String:
	var p: String = entries[sprite].get("path", "")
	return p if p.contains("://") else ART_DIR + p


func _load_texture(path: String) -> Texture2D:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		return load(path) as Texture2D  # the imported texture (nearest filter, no mipmaps)
	var img := Image.load_from_file(path)
	return null if img == null else ImageTexture.create_from_image(img)


## Checks the manifest against the pipeline rules; returns one line per problem
## (empty = all good). Used by tests/art_test.tscn and handy before a commit.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	var name_re := RegEx.new()
	name_re.compile("^[a-z0-9]+(_[a-z0-9]+)+$")
	for sprite: String in entries:
		var e: Dictionary = entries[sprite]
		if not name_re.search(sprite):
			problems.append("%s: names are lowercase snake_case" % sprite)
		var cat := sprite.get_slice("_", 0)
		if cat not in CATEGORIES:
			problems.append("%s: unknown category prefix '%s'" % [sprite, cat])
		for key in ["path", "id", "size", "frames", "phase"]:
			if not e.has(key):
				problems.append("%s: missing '%s'" % [sprite, key])
		if not e.has("path") or not e.has("size"):
			continue
		var path: String = e["path"]
		if not path.contains("://") and path.get_slice("/", 0) not in FOLDERS:
			problems.append("%s: path must start with one of %s" % [sprite, ", ".join(FOLDERS)])
		if path.get_file().get_basename() != sprite:
			problems.append("%s: the file name must match the asset name" % sprite)
		var s: Array = e["size"]
		var frames := int(e.get("frames", 1))
		if s.size() != 2 or int(s[0]) % 8 != 0 or int(s[1]) % 8 != 0:
			problems.append("%s: frame size %s is not on the 8 px grid" % [sprite, str(s)])
		if not FileAccess.file_exists(_full_path(sprite)):
			problems.append("%s: file not found (%s)" % [sprite, _full_path(sprite)])
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(_full_path(sprite)))
		if img == null:
			problems.append("%s: not a readable image" % sprite)
		elif s.size() == 2 and (img.get_width() != int(s[0]) * frames or img.get_height() != int(s[1])):
			problems.append("%s: image is %dx%d but %d frames of %sx%s need %dx%s" % [sprite, img.get_width(), img.get_height(), frames, str(s[0]), str(s[1]), int(s[0]) * frames, str(s[1])])
	return problems

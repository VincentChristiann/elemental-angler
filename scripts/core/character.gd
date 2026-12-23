class_name Character
extends RefCounted
## Character creation data and the layered placeholder drawing used by the player and
## the creation preview. Each part (body, skin, hair, outfit, hat) is one layer, so real
## sprites can later replace a layer without touching the rest.

const BODY_NAMES: PackedStringArray = ["Slim", "Average", "Sturdy"]
const SKIN_TONES: Array[Color] = [
	Color("#fbe3cd"), Color("#f0c8a0"), Color("#e0ac80"), Color("#c68a5e"),
	Color("#a56c46"), Color("#80502f"), Color("#5e3a22"), Color("#3f2616"),
]
const HAIR_STYLES: PackedStringArray = ["Bald", "Buzz", "Short", "Messy", "Side part", "Long", "Ponytail", "Braid", "Bun", "Afro"]
const HAIR_COLORS: Array[Color] = [
	Color("#1b1b1f"), Color("#3b2a1e"), Color("#6b4423"), Color("#a8743c"), Color("#d9b37a"), Color("#f2e0a8"),
	Color("#c0c0c8"), Color("#e8573a"), Color("#8fe3f0"), Color("#3a78e8"), Color("#7cc050"), Color("#a060d0"),
]
## [name, shirt, pants]
const OUTFITS := [
	["Red shirt", Color("#e8573a"), Color("#3a4470")],
	["Blue tunic", Color("#3a78e8"), Color("#2a2f4a")],
	["Green vest", Color("#4fa34a"), Color("#6b4423")],
	["Yellow slicker", Color("#f5d93a"), Color("#3a4470")],
	["Grey jumper", Color("#8a8fa8"), Color("#3b2a1e")],
	["White smock", Color("#f4f4f8"), Color("#5e3b1b")],
]
const HAT_NAMES: PackedStringArray = ["None", "Straw hat", "Cap", "Bandana", "Sou'wester", "Beanie"]

const ORIGINS := {
	&"dockhand": {"name": "Dockhand", "bonus": "Line tension is 10% more forgiving.", "hook": "Grew up repairing nets in a port town."},
	&"merchant": {"name": "Merchant's heir", "bonus": "+100 Fish Coins, and bidders stay 1 extra round at your first shop.", "hook": "Left the family business to fish."},
	&"diver": {"name": "Island diver", "bonus": "+0.1 second hook window.", "hook": "Dived for pearls as a child."},
	&"storm_chaser": {"name": "Storm chaser", "bonus": "Lightning and Water fish bite 10% more often.", "hook": "Follows weather fronts."},
	&"scholar": {"name": "Scholar", "bonus": "A fish's element weakness is shown on its first catch.", "hook": "Studies sea creatures."},
}
const ORIGIN_ORDER: Array[StringName] = [&"dockhand", &"merchant", &"diver", &"storm_chaser", &"scholar"]
## Toxic and Void are not available at the start.
const START_ELEMENTS: Array[int] = [Element.Type.FIRE, Element.Type.ICE, Element.Type.EARTH, Element.Type.LIGHTNING, Element.Type.WATER]
const DEFAULT_NAMES: PackedStringArray = ["Marlin", "Coral", "Skipper", "Pearl", "Finn", "Kelp", "Nori", "Dory"]


static func default_character() -> Dictionary:
	return {
		"name": "Angler", "body": 1, "skin": 1, "hair": 2, "hair_color": 2, "outfit": 0, "hat": 1,
		"origin": "dockhand", "element": Element.Type.WATER,
	}


static func random_character() -> Dictionary:
	var c := default_character()
	c["name"] = DEFAULT_NAMES[randi() % DEFAULT_NAMES.size()]
	c["body"] = randi() % BODY_NAMES.size()
	c["skin"] = randi() % SKIN_TONES.size()
	c["hair"] = randi() % HAIR_STYLES.size()
	c["hair_color"] = randi() % HAIR_COLORS.size()
	c["outfit"] = randi() % OUTFITS.size()
	c["hat"] = randi() % HAT_NAMES.size()
	return c


## Clamps every field so an old or hand-edited save can't index out of range.
static func sanitize(c: Dictionary) -> Dictionary:
	var d := default_character()
	for k in ["body", "skin", "hair", "hair_color", "outfit", "hat"]:
		d[k] = int(c.get(k, d[k]))
	d["body"] = clampi(d["body"], 0, BODY_NAMES.size() - 1)
	d["skin"] = clampi(d["skin"], 0, SKIN_TONES.size() - 1)
	d["hair"] = clampi(d["hair"], 0, HAIR_STYLES.size() - 1)
	d["hair_color"] = clampi(d["hair_color"], 0, HAIR_COLORS.size() - 1)
	d["outfit"] = clampi(d["outfit"], 0, OUTFITS.size() - 1)
	d["hat"] = clampi(d["hat"], 0, HAT_NAMES.size() - 1)
	d["name"] = str(c.get("name", d["name"])).strip_edges().left(16)
	if d["name"] == "":
		d["name"] = "Angler"
	d["origin"] = str(c.get("origin", d["origin"])) if StringName(str(c.get("origin", ""))) in ORIGINS else d["origin"]
	d["element"] = int(c.get("element", d["element"])) if int(c.get("element", -1)) in START_ELEMENTS else d["element"]
	return d


## Draws the character with its feet at the origin of `ci` (16x28 placeholder, layer by layer).
## `step` is 0/1 for the walk cycle.
static func draw(ci: CanvasItem, look: Dictionary, facing: Vector2, step := 0, seated := false) -> void:
	var outline := Color("#1b1b2f")
	var skin: Color = SKIN_TONES[clampi(int(look.get("skin", 1)), 0, SKIN_TONES.size() - 1)]
	var outfit: Array = OUTFITS[clampi(int(look.get("outfit", 0)), 0, OUTFITS.size() - 1)]
	var hair_c: Color = HAIR_COLORS[clampi(int(look.get("hair_color", 2)), 0, HAIR_COLORS.size() - 1)]
	var body := int(look.get("body", 1))
	var half := 4 + body  # slim 4, average 5, sturdy 6: half the torso width
	if not seated:  # sitting in a boat hides the legs and the ground shadow
		ci.draw_circle(Vector2(0, -1), 6.0 + body, Color(0, 0, 0, 0.25))
		# Legs
		ci.draw_rect(Rect2(-4, -7, 3, 7 - step), outfit[2])
		ci.draw_rect(Rect2(1, -7, 3, 6 + step), outfit[2])
	# Body
	ci.draw_rect(Rect2(-half, -16, half * 2, 10), outfit[1])
	ci.draw_rect(Rect2(-half, -16, half * 2, 10), outline, false, 1.0)
	# Head
	ci.draw_rect(Rect2(-4, -24, 8, 8), skin)
	ci.draw_rect(Rect2(-4, -24, 8, 8), outline, false, 1.0)
	_draw_hair(ci, int(look.get("hair", 2)), hair_c, facing)
	_draw_hat(ci, int(look.get("hat", 1)), outfit[1])
	# Face
	if facing == Vector2.DOWN:
		ci.draw_rect(Rect2(-2, -20, 1, 2), outline)
		ci.draw_rect(Rect2(1, -20, 1, 2), outline)
	elif facing.x != 0.0:
		ci.draw_rect(Rect2(facing.x * 2.0 - 0.5, -20, 1, 2), outline)


static func _draw_hair(ci: CanvasItem, style: int, c: Color, facing: Vector2) -> void:
	match style:
		0:
			return  # Bald
		1:
			ci.draw_rect(Rect2(-4, -25, 8, 2), c)
		2:
			ci.draw_rect(Rect2(-4, -26, 8, 4), c)
		3:
			ci.draw_rect(Rect2(-5, -26, 10, 4), c)
			ci.draw_rect(Rect2(3, -23, 2, 2), c)
		4:
			ci.draw_rect(Rect2(-4, -26, 8, 3), c)
			ci.draw_rect(Rect2(-4, -23, 3, 3), c)
		5:
			ci.draw_rect(Rect2(-5, -26, 10, 4), c)
			ci.draw_rect(Rect2(-5, -22, 2, 9), c)
			ci.draw_rect(Rect2(3, -22, 2, 9), c)
		6:
			ci.draw_rect(Rect2(-4, -26, 8, 4), c)
			ci.draw_rect(Rect2(-facing.x * 5.0 - 1.0 if facing.x != 0.0 else 4.0, -22, 2, 7), c)
		7:
			ci.draw_rect(Rect2(-4, -26, 8, 4), c)
			ci.draw_rect(Rect2(-1, -22, 2, 11), c)
		8:
			ci.draw_rect(Rect2(-4, -26, 8, 3), c)
			ci.draw_circle(Vector2(0, -28), 3.0, c)
		9:
			ci.draw_circle(Vector2(0, -25), 6.0, c)


static func _draw_hat(ci: CanvasItem, hat: int, accent: Color) -> void:
	match hat:
		1:  # straw hat
			ci.draw_rect(Rect2(-6, -25, 12, 3), Color("#e8d08a"))
			ci.draw_rect(Rect2(-4, -28, 8, 3), Color("#e8d08a"))
		2:  # cap
			ci.draw_rect(Rect2(-4, -27, 8, 4), accent)
			ci.draw_rect(Rect2(-4, -24, 11, 2), accent)
		3:  # bandana
			ci.draw_rect(Rect2(-4, -25, 8, 3), Color("#e8573a"))
			ci.draw_rect(Rect2(3, -24, 3, 2), Color("#e8573a"))
		4:  # sou'wester
			ci.draw_rect(Rect2(-6, -25, 12, 2), Color("#f5d93a"))
			ci.draw_rect(Rect2(-4, -28, 8, 4), Color("#f5d93a"))
			ci.draw_rect(Rect2(-6, -23, 3, 4), Color("#f5d93a"))
		5:  # beanie
			ci.draw_rect(Rect2(-4, -28, 8, 5), Color("#3a78e8"))
			ci.draw_rect(Rect2(-4, -25, 8, 1), Color("#8fe3f0"))
			ci.draw_circle(Vector2(0, -29), 1.5, Color("#f4f4f8"))

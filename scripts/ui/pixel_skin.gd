class_name PixelSkin
extends RefCounted
## A pixel-art UI theme built in code: hard 1px edges, bevelled wooden frame and
## buttons, and a pixel font (Pixelify Sans, SIL OFL, in assets/fonts).

const INK := Color("#1b1b2f")
const WOOD := Color("#8a5a32")
const WOOD_LIGHT := Color("#c08a4a")
const PANEL := Color("#232646")
const BUTTON := Color("#3a4470")
const BUTTON_LIGHT := Color("#5a68a0")
const BUTTON_DARK := Color("#262a49")
const GOLD := Color("#f5d93a")


## A 9-slice box: ink outline with cut corners, a `frame` border of `thick`
## pixels lit from the top left, then the fill.
static func box(fill: Color, light: Color, dark: Color, thick := 1, pad := Vector2(4, 1)) -> StyleBoxTexture:
	var m := thick + 2
	var side := m * 2 + 4
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var edge := mini(mini(x, y), mini(side - 1 - x, side - 1 - y))
			var c := fill
			if edge == 0:
				c = INK
			elif edge <= thick:
				c = light if mini(x, y) <= mini(side - 1 - x, side - 1 - y) else dark
			img.set_pixel(x, y, c)
	for at: Vector2i in [Vector2i(0, 0), Vector2i(side - 1, 0), Vector2i(0, side - 1), Vector2i(side - 1, side - 1)]:
		img.set_pixelv(at, Color(0, 0, 0, 0))
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	sb.set_texture_margin_all(m)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


static func theme() -> Theme:
	var t := Theme.new()
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/PixelifySans.ttf")
	# Its "fi" ligature is unreadable this small ("Outfit" looks like "OutAt").
	var ts := TextServerManager.get_primary_interface()
	font.opentype_features = {ts.name_to_tag("liga"): 0, ts.name_to_tag("clig"): 0}
	t.default_font = font
	t.default_font_size = 9
	t.set_stylebox("panel", "PanelContainer", box(PANEL, WOOD_LIGHT, WOOD, 3, Vector2(9, 7)))
	t.set_stylebox("normal", "Button", box(BUTTON, BUTTON_LIGHT, BUTTON_DARK))
	t.set_stylebox("hover", "Button", box(BUTTON_LIGHT, Color("#8290c8"), BUTTON))
	t.set_stylebox("pressed", "Button", box(BUTTON_DARK, BUTTON_DARK, BUTTON_LIGHT))
	# The chosen option is shown disabled: sunk in and framed in gold.
	t.set_stylebox("disabled", "Button", box(Color("#5e4a24"), GOLD, GOLD))
	var focus := box(Color(0, 0, 0, 0), GOLD, GOLD)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_disabled_color", "Button", Color.WHITE)
	t.set_stylebox("normal", "LineEdit", box(INK, BUTTON_DARK, BUTTON_LIGHT))
	t.set_stylebox("focus", "LineEdit", focus)
	return t

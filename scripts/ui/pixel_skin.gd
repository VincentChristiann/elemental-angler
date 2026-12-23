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


## The theme for every menu. Greyed buttons are unavailable ones; mark the
## selected tab or option with `chosen`.
static func theme(font_size := 9) -> Theme:
	var t := Theme.new()
	t.default_font_size = font_size
	t.set_stylebox("panel", "PanelContainer", box(PANEL, WOOD_LIGHT, WOOD, 3, Vector2(6, 6)))
	var normal := box(BUTTON, BUTTON_LIGHT, BUTTON_DARK)
	var hover := box(BUTTON_LIGHT, Color("#8290c8"), BUTTON)
	var pressed := box(BUTTON_DARK, BUTTON_DARK, BUTTON_LIGHT)
	var off := box(Color("#2b2d44"), Color("#3a3c56"), Color("#222338"))
	var focus := box(Color(0, 0, 0, 0), GOLD, GOLD)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("disabled", type, off)
		t.set_stylebox("focus", type, focus)
		t.set_color("font_disabled_color", type, Color("#8a8fa8"))
	t.set_stylebox("normal", "LineEdit", box(INK, BUTTON_DARK, BUTTON_LIGHT))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_stylebox("panel", "ItemList", box(Color("#181a30"), BUTTON_DARK, BUTTON_LIGHT, 1, Vector2(3, 3)))
	t.set_stylebox("focus", "ItemList", focus)
	t.set_stylebox("selected", "ItemList", box(BUTTON, BUTTON_LIGHT, BUTTON_DARK))
	t.set_stylebox("selected_focus", "ItemList", box(BUTTON, GOLD, GOLD))
	t.set_stylebox("panel", "PopupMenu", box(PANEL, WOOD_LIGHT, WOOD, 2, Vector2(4, 4)))
	t.set_stylebox("hover", "PopupMenu", box(BUTTON, BUTTON_LIGHT, BUTTON_DARK))
	t.set_stylebox("background", "ProgressBar", box(INK, BUTTON_DARK, BUTTON_LIGHT, 1, Vector2.ZERO))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, Color("#fff0a0"), WOOD_LIGHT, 1, Vector2.ZERO))
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(INK, BUTTON_DARK, BUTTON_DARK, 1, Vector2(1, 1)))
		t.set_stylebox("grabber", bar, box(WOOD, WOOD_LIGHT, WOOD, 1, Vector2.ZERO))
		t.set_stylebox("grabber_highlight", bar, box(WOOD_LIGHT, WOOD_LIGHT, WOOD, 1, Vector2.ZERO))
		t.set_stylebox("grabber_pressed", bar, box(WOOD_LIGHT, WOOD_LIGHT, WOOD, 1, Vector2.ZERO))
	return t


## Shows a button that is disabled because it is selected: sunk in, framed gold.
static func chosen(b: Button) -> void:
	b.add_theme_stylebox_override("disabled", box(Color("#5e4a24"), GOLD, GOLD))
	b.add_theme_color_override("font_disabled_color", Color.WHITE)

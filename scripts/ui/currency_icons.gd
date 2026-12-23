class_name CurrencyIcons
extends RefCounted
## Puts the coin and gem sprites inline in a label's text. The label keeps its
## words; each icon sits in a gap left just before its number.

const GAP := "     "


## Call after writing `label.text` with GAP where each icon should go.
## `before_coin` / `before_gem` are the text in front of each gap.
static func place(label: Label, before_coin: String, before_gem: String) -> void:
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	for pair: Array in [["icon_coin", before_coin], ["icon_gem", before_gem]]:
		var rect := label.get_node_or_null(str(pair[0])) as TextureRect
		if rect == null:
			rect = TextureRect.new()
			rect.name = pair[0]
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.add_child(rect)
		rect.texture = Art.texture(pair[0])
		rect.visible = rect.texture != null
		var side := size + 3.0
		rect.size = Vector2(side, side)
		rect.position = Vector2(font.get_string_size(str(pair[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, (label.get_line_height() - side) / 2.0)

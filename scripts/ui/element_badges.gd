class_name ElementBadges
extends Control
## Top-right readout: the active elements and the rod's element.


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if GameState.modal_open:
		return  # not on top of menus
	var font := ThemeDB.fallback_font
	var x := 476.0
	var rod_el := GameState.effective_rod_element()
	var parts: Array = []  # [label, color]
	for e in GameState.active_elements:
		parts.append([Element.name_of(e), Element.color_of(e), e])
	if rod_el != Element.NONE:
		parts.append(["rod: %s" % Element.name_of(rod_el), Element.color_of(rod_el), rod_el])
	var fusion := GameState.active_fusion()
	if fusion != null:
		parts.append([fusion.display_name, Color("#f5d93a"), -1])
	# Right-aligned chips, drawn right to left.
	for i in range(parts.size() - 1, -1, -1):
		var text: String = parts[i][0]
		var col: Color = parts[i][1]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		x -= w
		draw_string(font, Vector2(x, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col, 2)
		x -= 9
		var icon: Texture2D = null
		if int(parts[i][2]) >= 0:
			icon = Art.texture("icon_element_%s" % Element.name_of(int(parts[i][2])).to_lower())
		if icon != null:
			draw_texture_rect(icon, Rect2(x - 3, 11, 11, 11), false)
			x -= 3
		elif Settings.colorblind and int(parts[i][2]) >= 0:
			ElementShape.draw(self, int(parts[i][2]), Vector2(x + 3, 16), 3.5, col)
		else:
			draw_rect(Rect2(x, 13, 6, 6), col)
			draw_rect(Rect2(x, 13, 6, 6), Color("#1b1b2f"), false, 1.0)
		x -= 6

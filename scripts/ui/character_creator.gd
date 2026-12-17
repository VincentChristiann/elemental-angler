class_name CharacterCreator
extends PanelContainer
## Character creation: look (body, skin, hair, hair colour, outfit, hat), name, origin and
## starting element. Shown on a new game; `finished` carries the chosen character.

signal finished(character: Dictionary)

var _c: Dictionary = Character.default_character()
var _name_edit: LineEdit
var _preview: Control
var _value_labels: Dictionary = {}  # field -> Label
var _origin_btns: Dictionary = {}   # origin id -> Button
var _origin_text: Label
var _element_btns: Dictionary = {}  # element -> Button
var _swatches: Dictionary = {}  # field -> ColorRect

const ROWS := [
	["body", "Body", "BODY_NAMES"],
	["skin", "Skin", ""],
	["hair", "Hair", "HAIR_STYLES"],
	["hair_color", "Hair colour", ""],
	["outfit", "Outfit", ""],
	["hat", "Hat", "HAT_NAMES"],
]


class Preview extends Control:
	var look: Dictionary
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1f4fa3"))
		draw_rect(Rect2(0, size.y * 0.72, size.x, size.y * 0.28), Color("#e8d08a"))
		draw_set_transform(Vector2(size.x / 2.0, size.y * 0.82), 0.0, Vector2(3, 3))
		var dirs: Array[Vector2] = [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]
		var facing: Vector2 = dirs[int(t / 1.2) % 4]
		Character.draw(self, look, facing, int(t * 4.0) % 2)


func _ready() -> void:
	custom_minimum_size = Vector2(456, 246)
	size = Vector2(456, 246)
	position = Vector2(12, 12)
	clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#14162b")
	sb.border_color = Color("#3a4470")
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	add_theme_stylebox_override("panel", sb)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 3)
	add_child(root)
	var title := Label.new()
	title.text = "Create your angler"
	title.add_theme_color_override("font_color", Color("#f5d93a"))
	root.add_child(title)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 1)
	left.custom_minimum_size = Vector2(290, 0)
	top.add_child(left)
	var name_row := HBoxContainer.new()
	left.add_child(name_row)
	name_row.add_child(_small("Name", 70))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.custom_minimum_size = Vector2(120, 0)
	_name_edit.text = String(_c["name"])
	_name_edit.add_theme_font_size_override("font_size", 8)
	_name_edit.text_changed.connect(func(t: String) -> void: _c["name"] = t)
	name_row.add_child(_name_edit)
	var rnd := _button("Random", func() -> void:
		var keep: String = _c["name"]
		_c = Character.random_character()
		_c["name"] = keep if keep.strip_edges() != "" else _c["name"]
		_name_edit.text = String(_c["name"])
		_refresh())
	name_row.add_child(rnd)
	for row in ROWS:
		var r := HBoxContainer.new()
		left.add_child(r)
		r.add_child(_small(row[1], 70))
		var field: String = row[0]
		r.add_child(_button("<", func() -> void: _step(field, -1)))
		var v := _small("", 100)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_value_labels[field] = v
		r.add_child(v)
		r.add_child(_button(">", func() -> void: _step(field, 1)))
		if field == "skin" or field == "hair_color":
			var sw := ColorRect.new()
			sw.custom_minimum_size = Vector2(22, 10)
			_swatches[field] = sw
			r.add_child(sw)
	_preview = Preview.new()
	_preview.custom_minimum_size = Vector2(130, 104)
	top.add_child(_preview)

	var orow := HBoxContainer.new()
	root.add_child(orow)
	orow.add_child(_small("Origin", 40))
	for id in Character.ORIGIN_ORDER:
		var b := _button(Character.ORIGINS[id]["name"], func() -> void:
			_c["origin"] = String(id)
			_refresh())
		_origin_btns[id] = b
		orow.add_child(b)
	_origin_text = _small("", 0)
	_origin_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_origin_text.custom_minimum_size = Vector2(430, 20)
	root.add_child(_origin_text)

	var erow := HBoxContainer.new()
	root.add_child(erow)
	erow.add_child(_small("Element", 40))
	erow.tooltip_text = "Your starting element is attuned for free"
	for e in Character.START_ELEMENTS:
		var b := _button(Element.name_of(e), func() -> void:
			_c["element"] = e
			_refresh())
		b.add_theme_color_override("font_color", Element.color_of(e))
		_element_btns[e] = b
		erow.add_child(b)
	var go := _button("Begin fishing", func() -> void:
		var d := Character.sanitize(_c)
		finished.emit(d))
	go.add_theme_color_override("font_color", Color("#6cc060"))
	erow.add_child(go)
	_refresh()


func _small(text: String, width: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 8)
	if width > 0:
		l.custom_minimum_size = Vector2(width, 0)
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 8)
	b.pressed.connect(cb)
	return b


func _count(field: String) -> int:
	match field:
		"body": return Character.BODY_NAMES.size()
		"skin": return Character.SKIN_TONES.size()
		"hair": return Character.HAIR_STYLES.size()
		"hair_color": return Character.HAIR_COLORS.size()
		"outfit": return Character.OUTFITS.size()
		"hat": return Character.HAT_NAMES.size()
	return 1


func _step(field: String, dir: int) -> void:
	_c[field] = posmod(int(_c[field]) + dir, _count(field))
	_refresh()


func _value_text(field: String) -> String:
	var i := int(_c[field])
	match field:
		"body": return Character.BODY_NAMES[i]
		"hair": return Character.HAIR_STYLES[i]
		"hat": return Character.HAT_NAMES[i]
		"outfit": return Character.OUTFITS[i][0]
	return "%d / %d" % [i + 1, _count(field)]


func _refresh() -> void:
	for field in _value_labels:
		(_value_labels[field] as Label).text = _value_text(field)
	for field in _swatches:
		(_swatches[field] as ColorRect).color = Character.SKIN_TONES[int(_c[field])] if field == "skin" else Character.HAIR_COLORS[int(_c[field])]
	(_preview as Preview).look = _c
	for id in _origin_btns:
		(_origin_btns[id] as Button).disabled = String(id) == str(_c["origin"])
	var o: Dictionary = Character.ORIGINS[StringName(str(_c["origin"]))]
	_origin_text.text = "%s - %s  (%s)" % [o["name"], o["bonus"], o["hook"]]
	for e in _element_btns:
		(_element_btns[e] as Button).disabled = e == int(_c["element"])

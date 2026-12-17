class_name QuestMenu
extends PanelContainer
## Quest journal (J): the main story, Captain Marlow's contests and side quests.

var _rows: VBoxContainer
var _header: Label


func _ready() -> void:
	visible = false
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
	add_child(root)
	_header = Label.new()
	_header.add_theme_color_override("font_color", Color("#f5d93a"))
	root.add_child(_header)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 205)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	scroll.add_child(_rows)
	var hint := Label.new()
	hint.text = "J / Esc: close"
	hint.add_theme_font_size_override("font_size", 8)
	root.add_child(hint)
	Quests.quests_changed.connect(func() -> void:
		if visible:
			_refresh())


func open() -> void:
	GameState.modal_open = true
	visible = true
	_refresh()


func close() -> void:
	visible = false
	GameState.modal_open = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("journal")):
		close()
		get_viewport().set_input_as_handled()


func _line(text: String, color := Color.WHITE, size := 8) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(400, 0)
	return l


func _refresh() -> void:
	for c in _rows.get_children():
		c.queue_free()
	_header.text = "Journal%s   Chapter %d/%d" % [" (New Game Plus %d)" % Quests.ng_plus if Quests.ng_plus > 0 else "", mini(Quests.chapter + 1, Quests.CHAPTERS.size()), Quests.CHAPTERS.size()]
	_rows.add_child(_line("Main story", Color("#8fe3f0")))
	var c := Quests.current_chapter()
	if c.is_empty():
		_rows.add_child(_line("The Prism Rod is yours. The legend is complete.", Color("#6cc060")))
		if Quests.can_start_ng_plus():
			var b := Button.new()
			b.text = "Begin New Game Plus (harder fish)"
			b.pressed.connect(func() -> void: Quests.start_ng_plus())
			_rows.add_child(b)
	else:
		_rows.add_child(_line("%s (%s)" % [c["title"], GameState.regions[c["region"]].display_name], Color("#f5d93a")))
		_rows.add_child(_line("%s - %d/%d" % [c["goal_text"], Quests.chapter_progress, int(c["goal"]["count"])]))
		_rows.add_child(_line("Reward: %s" % c["reward_text"], Color("#9aa0c0")))
	_rows.add_child(_line("Captain Marlow", Color("#8fe3f0")))
	for i in Quests.RIVAL.size():
		var st: String = Quests.rival_state[i]
		var txt := "%d. %s: %s" % [i + 1, GameState.regions[Quests.RIVAL[i]["region"]].display_name, st if st != "" else "not met yet"]
		if st == "active":
			txt += " (%.1f days left)" % maxf(0.0, Quests.rival_deadline - (float(GameState.day) + GameState.time_of_day))
		_rows.add_child(_line(txt, Color("#6cc060") if st == "won" else Color("#e8573a") if st == "lost" else Color("#9aa0c0") if st in ["", "skipped"] else Color.WHITE))
	_rows.add_child(_line("Side quests (%d/%d active)" % [Quests.active_side_count(), Quests.MAX_ACTIVE_SIDE], Color("#8fe3f0")))
	var here := GameState.current_region.id
	for d in Quests.side_defs_for(here):
		_add_side(d)
	for id: String in Quests.side:
		var sid := StringName(id)
		var d: Dictionary = Quests._side_defs[sid]
		if d["region"] != here and Quests.side_state(sid) == "active":
			_add_side(d)


func _add_side(d: Dictionary) -> void:
	var id: StringName = d["id"]
	var st := Quests.side_state(id)
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var rew: Dictionary = d["reward"]
	col.add_child(_line("[%s] %s%s" % [String(d["kind"]).capitalize(), d["title"], "  (done)" if st == "done" else "  (failed)" if st == "failed" else ""],
			Color("#6cc060") if st == "done" else Color("#e8573a") if st == "failed" else Color.WHITE))
	var extra := ""
	if st == "active":
		var s: Dictionary = Quests.side[String(id)]
		if d["kind"] == "contest":
			extra = "  Score %d/%d" % [int(s["score"]), int(d["target"])]
		if s.has("deadline"):
			extra += "  %.1f days left" % maxf(0.0, float(s["deadline"]) - (float(GameState.day) + GameState.time_of_day))
	col.add_child(_line("%s%s  Reward: %d coins%s" % [d["text"], extra, int(rew["coins"]), ", %d Gems" % int(rew["gems"]) if int(rew.get("gems", 0)) > 0 else ""], Color("#9aa0c0")))
	if st == "":
		var b := Button.new()
		b.add_theme_font_size_override("font_size", 8)
		b.text = "Accept"
		b.disabled = Quests.active_side_count() >= Quests.MAX_ACTIVE_SIDE
		b.pressed.connect(func() -> void: Quests.accept_side(id))
		row.add_child(b)
	elif st == "active":
		if d["kind"] == "delivery":
			var dv := Button.new()
			dv.add_theme_font_size_override("font_size", 8)
			dv.text = "Hand over"
			dv.pressed.connect(func() -> void: GameState.notice.emit(Quests.deliver(id)))
			row.add_child(dv)
		var ab := Button.new()
		ab.add_theme_font_size_override("font_size", 8)
		ab.text = "Drop"
		ab.pressed.connect(func() -> void: Quests.abandon_side(id))
		row.add_child(ab)

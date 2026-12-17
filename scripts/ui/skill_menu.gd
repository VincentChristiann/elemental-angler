class_name SkillMenu
extends PanelContainer
## Fishing level, the five skill trees and regional reputation (K).

var _header: Label
var _rows: VBoxContainer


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
	root.add_theme_constant_override("separation", 2)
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
	hint.text = "K / Esc: close"
	hint.add_theme_font_size_override("font_size", 8)
	root.add_child(hint)
	Progress.progress_changed.connect(func() -> void:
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
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("skills")):
		close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	for c in _rows.get_children():
		c.queue_free()
	_header.text = "Fishing level %d%s   XP %d/%d   Skill points: %d" % [Progress.level, " (max)" if Progress.level >= Progress.MAX_LEVEL else "",
			Progress.xp, Progress.xp_to_next(), Progress.skill_points]
	for tree in Progress.TREES:
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var n := Label.new()
		n.text = Progress.TREE_NAMES[tree]
		n.custom_minimum_size = Vector2(80, 0)
		n.add_theme_font_size_override("font_size", 8)
		row.add_child(n)
		for tier in 3:
			var id := Progress.skill_id(tree, tier + 1)
			var info: Array = Progress.SKILLS[id]
			var why := Progress.why_locked(id)
			var b := Button.new()
			b.add_theme_font_size_override("font_size", 8)
			b.custom_minimum_size = Vector2(112, 0)
			b.text = "%s%s" % ["* " if Progress.has_skill(id) else "", info[0]]
			b.tooltip_text = "%s\n%s (cost %d, level %d)" % [info[1], why if why != "" else "Click to learn", Progress.TIER_COSTS[tier], Progress.TIER_LEVELS[tier]]
			b.disabled = why != ""
			if Progress.has_skill(id):
				b.add_theme_color_override("font_disabled_color", Color("#6cc060"))
			b.pressed.connect(func() -> void: Progress.learn(id))
			row.add_child(b)
		var req := Label.new()
		req.text = "%dp" % Progress.TIER_COSTS[0]
		req.visible = false
		row.add_child(req)
	var desc := Label.new()
	desc.text = "Costs: 2 / 4 / 6 points, tiers unlock at level 1 / 15 / 40. Hover a skill to read it."
	desc.add_theme_font_size_override("font_size", 8)
	desc.add_theme_color_override("font_color", Color("#9aa0c0"))
	_rows.add_child(desc)
	var respec := Button.new()
	respec.add_theme_font_size_override("font_size", 8)
	respec.text = "Respec all skills - %dg" % Progress.RESPEC_COST
	respec.disabled = Progress.skills.is_empty() or GameState.gold < Progress.RESPEC_COST
	respec.pressed.connect(func() -> void:
		Progress.respec()
		_refresh())
	_rows.add_child(respec)
	var rh := Label.new()
	rh.text = "Regional reputation"
	rh.add_theme_color_override("font_color", Color("#8fe3f0"))
	_rows.add_child(rh)
	for rid in GameState.discovered_regions:
		var r: RegionData = GameState.regions[rid]
		var l := Label.new()
		var rk := Progress.rank(rid)
		var next := "" if rk >= Progress.RANK_NAMES.size() - 1 else "  (%d/%d)" % [Progress.rep_points(rid), Progress.RANK_POINTS[rk + 1]]
		l.text = "%-18s %s%s   crowd +%d%%%s" % [r.display_name, Progress.RANK_NAMES[rk], next, rk * 10,
				"   %s" % Progress.title(rid) if Progress.title(rid) != "" else ""]
		l.add_theme_font_size_override("font_size", 8)
		_rows.add_child(l)

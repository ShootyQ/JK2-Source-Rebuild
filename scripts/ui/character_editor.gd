extends Control

signal closed
const Profiles := preload("res://scripts/player/character_profiles.gd")
const Preview := preload("res://scripts/ui/character_preview.gd")
const VAULT := preload("res://assets/ui/character_vault.png")
const VALLEY := preload("res://assets/ui/force_valley.png")
const GOLD := Color("ffb544")
const IVORY := Color("ffe4ac")
const ICE := Color("a9d7ff")
const INK := Color("060e20df")
enum Page { LIST, IDENTITY, GEAR, POWERS }

var _profiles: Profiles
var _page := Page.LIST
var _canvas := Control.new()
var _background := TextureRect.new()
var _font := FontVariation.new()
var _small := FontVariation.new()
var _editing := -1
var _draft: Dictionary
var _name: LineEdit
var _message: Label
var _rank: Label
var _list: ItemList
var _summary: Array[Label] = []
var _confirm: ConfirmationDialog


func open(profiles: Profiles) -> void:
	_profiles = profiles
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font.base_font = ThemeDB.fallback_font
	_font.variation_transform = Transform2D(Vector2(0.76, 0), Vector2.DOWN, Vector2.ZERO)
	_font.variation_embolden = 1.1
	_font.spacing_glyph = 2
	_small.base_font = ThemeDB.fallback_font
	_small.spacing_glyph = 1
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_background)
	add_child(_canvas)
	_canvas.size = Vector2(1920, 1080)
	resized.connect(_fit)
	_fit()
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Remove configuration"
	_confirm.ok_button_text = "Remove"
	_confirm.confirmed.connect(_remove)
	add_child(_confirm)
	_show_page(Page.LIST)


func _fit() -> void:
	_canvas.scale = Vector2.ONE * minf(size.x / 1920, size.y / 1080)
	_canvas.position = (size - _canvas.size * _canvas.scale) * 0.5


func _place(node: Control, x: float, y: float, w: float, h: float) -> void:
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)
	_canvas.add_child(node)


func _style(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	return box


func _panel(x: int, y: int, w: int, h: int, edge := Color("5878a6"), fill := INK) -> void:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style(fill, edge))
	_place(panel, x, y, w, h)


func _label(value: String, center: int, y: int, width: int, height: int, color := GOLD, heading := false) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_override("font", _font if heading else _small)
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("050408"))
	label.add_theme_constant_override("outline_size", 6 if heading else 4)
	_place(label, center - width * 0.5, y, width, height * 1.5)
	return label


func _button(value: String, center: int, y: int, width: int, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = value
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font)
	button.add_theme_font_size_override("font_size", 34)
	button.add_theme_stylebox_override("normal", _style(Color("462407ec") if primary else INK, GOLD if primary else Color("856440")))
	button.add_theme_stylebox_override("hover", _style(Color("733812"), IVORY))
	button.add_theme_stylebox_override("pressed", _style(Color("301808"), GOLD))
	button.add_theme_color_override("font_color", IVORY if primary else GOLD)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.pressed.connect(action)
	_place(button, center - width * 0.5, y, width, 70)
	return button


func _field(value: String, y: int) -> LineEdit:
	var field := LineEdit.new()
	field.max_length = 20
	field.text = value
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_font_size_override("font_size", 36)
	field.add_theme_color_override("font_color", IVORY)
	field.add_theme_stylebox_override("normal", _style(INK, ICE))
	_place(field, 870, y, 800, 76)
	return field


func _show_page(page: Page) -> void:
	_page = page
	for child in _canvas.get_children():
		_canvas.remove_child(child)
		child.queue_free()
	_background.texture = VALLEY if page == Page.POWERS else VAULT
	if page == Page.POWERS:
		_powers()
		return
	var title := "Choose Character"
	if page != Page.LIST:
		title = "New Character" if _editing < 0 else "Edit Character"
	_label(title, 1270, 45, 1180, 78, GOLD, true)
	_message = _label("", 1270, 875, 1160, 26, Color("ff9875"))
	match page:
		Page.LIST: _roster()
		Page.IDENTITY: _identity()
		Page.GEAR: _gear()


func _roster() -> void:
	_label("IN-GAME NAME", 1270, 185, 900, 25, ICE)
	_name = _field(_profiles.nickname, 237)
	_name.text_submitted.connect(func(_text): _done())
	_label("Saved configurations", 1270, 357, 950, 38, GOLD, true)
	_list = ItemList.new()
	_list.add_theme_stylebox_override("panel", _style(INK, Color("6588b5")))
	_list.add_theme_stylebox_override("selected", _style(Color("193966"), ICE))
	_list.add_theme_stylebox_override("selected_focus", _style(Color("193966"), ICE))
	_list.add_theme_color_override("font_selected_color", IVORY)
	_list.add_theme_font_size_override("font_size", 34)
	_list.add_theme_constant_override("v_separation", 20)
	_place(_list, 800, 435, 940, 380)
	for row in _profiles.entries:
		_list.add_item("    " + row.name)
	_list.select(_profiles.selected)
	_list.ensure_current_is_visible()
	_list.item_selected.connect(_select)
	_list.item_activated.connect(func(index):
		_select(index)
		_edit(false)
	)
	_panel(66, 235, 445, 585, Color("506895"), Color("040c1dc9"))
	_summary.clear()
	var tags := ["CONFIGURATION", "RANK", "MODEL", "SABER"]
	for i in tags.size():
		_label(tags[i], 288, 272 + i * 133, 415, 24, ICE)
		_summary.append(_label("", 288, 309 + i * 133, 420, 36, IVORY, true))
	_select(_profiles.selected)
	_button("Done", 288, 941, 282, _done, true)
	_button("New", 925, 941, 250, _edit.bind(true))
	var remove := _button("Remove", 1270, 941, 250, _ask_remove)
	remove.disabled = _profiles.entries.size() < 2
	remove.tooltip_text = "Keep at least one configuration." if remove.disabled else ""
	_button("Edit", 1615, 941, 250, _edit.bind(false))


func _select(index: int) -> void:
	_profiles.selected = index
	var row := _profiles.entries[index]
	_summary[0].text = row.name
	_summary[1].text = Profiles.rank_text(row.rank)
	_summary[2].text = Profiles.MODELS[row.model].label
	_summary[3].text = Profiles.SABERS[row.saber].label


func _read_name() -> bool:
	var value := Profiles.clean(_name.text)
	if value.is_empty():
		_message.text = "Enter an in-game name."
		_name.grab_focus()
		return false
	_profiles.nickname = value
	return true


func _persist() -> bool:
	if _profiles.save() != OK:
		_message.text = "Could not save characters to disk."
		return false
	return true


func _done() -> void:
	if _read_name() and _persist():
		closed.emit()


func _ask_remove() -> void:
	if _read_name():
		_confirm.dialog_text = "Remove “%s”?" % _profiles.entries[_profiles.selected].name
		_confirm.popup_centered()


func _remove() -> void:
	if _profiles.entries.size() <= 1:
		return
	_profiles.entries.remove_at(_profiles.selected)
	_profiles.selected = maxi(0, _profiles.selected - 1)
	_show_page(Page.LIST)
	_persist()


func _edit(create: bool) -> void:
	if not _read_name():
		return
	_editing = -1 if create else _profiles.selected
	_draft = _profiles.entries[_profiles.selected].duplicate(true)
	if not _draft.has("powers") or not (_draft["powers"] is Dictionary):
		_draft["powers"] = {}
	if create:
		_draft.name = ""
		_draft.rank = 1
		_draft["powers"] = {}
	else:
		_draft["powers"] = Profiles.sanitize_powers(_draft.rank, _draft["powers"])
	_show_page(Page.IDENTITY)


func _identity() -> void:
	_label("%s’s character configurations" % _profiles.nickname, 1270, 177, 1140, 30, IVORY)
	_label("Configuration name", 1270, 311, 850, 43, GOLD, true)
	_name = _field(_draft.name, 395)
	_name.placeholder_text = "Private name for this setup"
	_name.text_submitted.connect(func(_text): _next())
	_name.grab_focus()
	_label("Force Power Rank", 1270, 555, 800, 43, GOLD, true)
	_rank = _label(Profiles.rank_text(_draft.rank, _draft.get("powers", {})), 1270, 663, 600, 40, IVORY)
	_button("‹", 916, 658, 92, _shift_rank.bind(-1))
	_button("›", 1624, 658, 92, _shift_rank.bind(1))
	_button("Cancel", 288, 941, 282, _show_page.bind(Page.LIST))
	_button("Next", 1615, 941, 250, _next, true)


func _shift_rank(step: int) -> void:
	_draft.rank = posmod(_draft.rank + step, Profiles.TITLES.size())
	_draft["powers"] = Profiles.sanitize_powers(_draft.rank, _draft.get("powers", {}))
	_rank.text = Profiles.rank_text(_draft.rank, _draft["powers"])


func _next() -> void:
	_draft.name = Profiles.clean(_name.text)
	if _draft.name.is_empty():
		_message.text = "Give this configuration a name."
		return
	for i in _profiles.entries.size():
		if i != _editing and _profiles.entries[i].name.nocasecmp_to(_draft.name) == 0:
			_message.text = "That configuration name is already in use."
			return
	_show_page(Page.GEAR)


func _gear() -> void:
	_label(Profiles.rank_text(_draft.rank, _draft.get("powers", {})), 288, 95, 520, 39, IVORY, true)
	_label(_draft.name, 1270, 161, 940, 32, IVORY)
	_picker("saber", 288, 410)
	_picker("model", 1270, 780)
	_button("Cancel", 288, 941, 260, _show_page.bind(Page.LIST))
	_button("Back", 829, 941, 208, _show_page.bind(Page.IDENTITY))
	_button("Force Powers", 1260, 941, 376, _show_page.bind(Page.POWERS))
	_button("Save", 1690, 941, 246, _save, true)


func _picker(key: String, center: int, width: int) -> void:
	var saber := key == "saber"
	var items := Profiles.SABERS if saber else Profiles.MODELS
	var left := center - width / 2
	_label("CHOOSE SABER" if saber else "CHARACTER MODEL", center, 234, width, 25, ICE)
	_panel(left, 285, width, 498)
	var preview := Preview.new()
	_place(preview, left + 3, 288, width - 6, 492)
	preview.setup(saber, _draft[key])
	var caption := _label(items[_draft[key]].label, center, 807, width - 160, 36, IVORY, true)
	for step in [-1, 1]:
		_button("‹" if step < 0 else "›", center + step * (width / 2 - 35), 800, 70, func():
			var ids := items.keys()
			_draft[key] = ids[posmod(ids.find(_draft[key]) + step, ids.size())]
			caption.text = items[_draft[key]].label
			preview.change(saber, _draft[key])
		)


func _save() -> void:
	_draft["powers"] = Profiles.sanitize_powers(_draft.rank, _draft.get("powers", {}))
	if _editing < 0:
		_profiles.entries.append(_draft)
		_editing = _profiles.entries.size() - 1
	else:
		_profiles.entries[_editing] = _draft
	_profiles.selected = _editing
	_show_page(Page.LIST)
	_persist()


func _mini_btn(label_txt: String, x: float, y: float, w: float, h: float, edge: Color, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 24)
	btn.add_theme_stylebox_override("normal", _style(Color("0e1a30e0"), edge))
	btn.add_theme_stylebox_override("hover", _style(Color("27446ef0"), IVORY))
	btn.add_theme_stylebox_override("pressed", _style(Color("081020"), GOLD))
	btn.add_theme_color_override("font_color", IVORY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.pressed.connect(action)
	_place(btn, x, y, w, h)
	return btn


func _power_diamonds(count: int) -> String:
	var s := ""
	for k in range(4):
		if k > 0:
			s += " "
		s += "◆" if k < count else "◇"
	return s


func _powers(status_hint: String = "") -> void:
	var pdict: Dictionary = Profiles.sanitize_powers(_draft.rank, _draft.get("powers", {}))
	_draft["powers"] = pdict
	var budget := Profiles.stars_budget(_draft.rank)
	var spent := Profiles.spent_stars(pdict)
	var remaining := maxi(0, budget - spent)

	_panel(120, 44, 1680, 140, GOLD, Color("25120cd9"))
	_label(_draft.name, 960, 48, 1500, 48, GOLD, true)
	_label("%s  ·  Max Force: %d  ·  Regen: %.1f/s" % [
		Profiles.rank_text(_draft.rank, pdict), _draft.rank * 50, _draft.rank * 0.5
	], 960, 122, 1300, 28, IVORY)
	_label("Force Powers", 960, 200, 1100, 52, GOLD, true)

	var info_lbl := _label(
		status_hint if not status_hint.is_empty() else "Click + / − to assign Force Stars (max 4 per power). Rank 7–8 locks Light or Dark.",
		960, 886, 1680, 24, Color("ffcf8a") if not status_hint.is_empty() else IVORY
	)

	var groups := [
		["Light", Color("95f8b2"), ["healing", "persuasion", "blinding", "absorb"]],
		["Neutral", ICE, ["jump", "speed", "pull", "seeing"]],
		["Dark", Color("ff8c78"), ["throw", "grip", "lightning", "destruction"]],
	]
	var panel_h: int = 482 if int(_draft.rank) >= 8 else 422
	for i in groups.size():
		var x := 380 + i * 580
		var group: Array = groups[i]
		var gcol: Color = group[1]
		var pids: Array = group[2]
		_panel(x - 266, 280, 532, panel_h, gcol, Color("100c14d9"))
		_label(group[0], x, 290, 490, 38, gcol, true)

		for j in pids.size():
			var pid: String = pids[j]
			var pinfo: Dictionary = Profiles.POWERS[pid]
			var stars_val := int(pdict.get(pid, 0))
			var unlocked: bool = int(_draft.rank) >= int(pinfo["unlock"])
			var y := 354 + 84 * j

			var icon := TextureRect.new()
			icon.texture = load("res://assets/ui/powers/%s.png" % String(pinfo["icon"]))
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			icon.modulate = Color.WHITE if unlocked else Color(0.45, 0.45, 0.52, 0.72)
			_place(icon, x - 246, y, 68, 68)

			var cap_txt := String(pinfo["label"])
			if not unlocked:
				cap_txt += " (R%d)" % int(pinfo["unlock"])
			var caption := _label(cap_txt, x - 62, y + 10, 212, 24, IVORY if unlocked else Color("7c889c"))
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

			_label(_power_diamonds(stars_val), x + 102, y + 12, 132, 24, gcol if unlocked else Color("4a5464"))

			var minus_b := _mini_btn("−", x + 172, y + 14, 38, 40, gcol, func():
				_adjust_power(pid, -1)
			)
			minus_b.disabled = (stars_val <= 0)
			minus_b.mouse_entered.connect(func(): info_lbl.text = "%s — %s" % [String(pinfo["label"]), String(pinfo["desc"])])

			var plus_b := _mini_btn("+", x + 216, y + 14, 38, 40, gcol, func():
				_adjust_power(pid, 1)
			)
			var err := Profiles.can_increment_power(_draft.rank, pdict, pid)
			plus_b.disabled = not err.is_empty()
			plus_b.tooltip_text = err if not err.is_empty() else String(pinfo["desc"])
			plus_b.mouse_entered.connect(func():
				info_lbl.text = err if not err.is_empty() else ("%s — %s" % [String(pinfo["label"]), String(pinfo["desc"])])
			)

		# Rank 8 Ultimate row (Protection under Light, Deadly Sight under Dark!)
		if _draft.rank >= 8 and i != 1:
			var ult_id := "protection" if i == 0 else "deadly_sight"
			var uinfo: Dictionary = Profiles.POWERS[ult_id]
			var ustars := int(pdict.get(ult_id, 0))
			var uy := 694
			var ucap := _label("★ " + String(uinfo["label"]), x - 110, uy + 8, 250, 24, GOLD)
			ucap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_label(_power_diamonds(ustars), x + 102, uy + 10, 132, 22, GOLD)
			var u_minus := _mini_btn("−", x + 172, uy + 8, 38, 38, GOLD, func(): _adjust_power(ult_id, -1))
			u_minus.disabled = (ustars <= 0)
			var u_plus := _mini_btn("+", x + 216, uy + 8, 38, 38, GOLD, func(): _adjust_power(ult_id, 1))
			var uerr := Profiles.can_increment_power(_draft.rank, pdict, ult_id)
			u_plus.disabled = not uerr.is_empty()
			u_plus.mouse_entered.connect(func():
				info_lbl.text = uerr if not uerr.is_empty() else ("%s — %s" % [String(uinfo["label"]), String(uinfo["desc"])])
			)

	var stars := StarRow.new()
	stars.budget = budget
	stars.count = remaining
	_place(stars, 480, 784, 960, 40)
	_label("%d of %d stars remaining" % [remaining, budget], 960, 828, 1080, 28, ICE, true)

	_button("Reset Stars", 760, 956, 260, func():
		_draft["powers"] = {}
		_rebuild_powers_page("All Force Stars refunded.")
	)
	_button("Back", 1160, 956, 260, _show_page.bind(Page.GEAR), true)


func _adjust_power(pid: String, delta_star: int) -> void:
	var pdict: Dictionary = _draft.get("powers", {})
	if delta_star > 0:
		var err := Profiles.can_increment_power(_draft.rank, pdict, pid)
		if not err.is_empty():
			_rebuild_powers_page(err)
			return
		pdict[pid] = int(pdict.get(pid, 0)) + 1
	else:
		var cur := int(pdict.get(pid, 0))
		if cur <= 1:
			pdict.erase(pid)
		else:
			pdict[pid] = cur - 1
		# Re-sanitize in case removing a core Light/Dark star invalidates a Rank 8 Ultimate
		pdict = Profiles.sanitize_powers(_draft.rank, pdict)
	_draft["powers"] = pdict
	_rebuild_powers_page("%s: %d★ — %s" % [
		String(Profiles.POWERS[pid]["label"]),
		int(pdict.get(pid, 0)),
		String(Profiles.POWERS[pid]["desc"])
	])


func _rebuild_powers_page(status_hint: String) -> void:
	for child in _canvas.get_children():
		_canvas.remove_child(child)
		child.queue_free()
	_powers(status_hint)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _page == Page.LIST:
			_done()
		else:
			_show_page(_page - 1)


class StarRow extends Control:
	var budget := 0
	var count := 0

	func _draw() -> void:
		for i in 24:
			var point := Vector2(20 + i * 40, 20)
			if i < budget:
				draw_circle(point, 15, Color("132342"))
				draw_arc(point, 15, 0, TAU, 24, Color("6688bd"), 1.5, true)
			else:
				draw_circle(point, 13, Color("090f1d"))
				draw_arc(point, 13, 0, TAU, 20, Color("293855"), 1.0, true)
			if i < count:
				draw_circle(point, 14, Color("244794"))
				draw_circle(point, 8, Color("65c9ff"))
				var star := PackedVector2Array()
				for ray in 8:
					star.append(point + Vector2.RIGHT.rotated(ray * PI / 4) * (14 if ray % 2 == 0 else 4))
				draw_colored_polygon(star, Color.WHITE)

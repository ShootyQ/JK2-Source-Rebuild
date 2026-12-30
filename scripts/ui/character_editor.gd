extends Control

signal closed

const MenuAudio := preload("res://scripts/audio/menu_audio.gd")
var menu_audio: MenuAudio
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
var _rank_confirm := ConfirmationDialog.new()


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
	_rank_confirm.title = "Change Force rank?"
	_rank_confirm.ok_button_text = "Apply rank"
	_rank_confirm.confirmed.connect(_apply_rank)
	add_child(_rank_confirm)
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
	if menu_audio:
		menu_audio.bind(button)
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
	if menu_audio:
		_list.item_selected.connect(func(_index): menu_audio.confirm())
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
	_summary[1].text = Profiles.rank_text(row.rank, row.get("powers", {}))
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
	# Browsing ranks must never mutate the draft's allocation.
	var preview := Profiles.sanitize_powers(_draft.rank, _draft.powers)
	_rank.text = Profiles.rank_text(_draft.rank, preview)
	_message.text = "Review changes on Next." if not _losses(preview).is_empty() else ""


func _losses(preview: Dictionary) -> PackedStringArray:
	var losses := PackedStringArray()
	for pid in _draft.powers:
		var removed := int(_draft.powers[pid]) - int(preview.get(pid, 0))
		if removed > 0:
			var label: String = Profiles.POWERS[pid].label
			losses.append("%s  −%d" % [label, removed] if pid in Profiles.STANDARD else label + " bonus")
	return losses


func _next() -> void:
	_draft.name = Profiles.clean(_name.text)
	if _draft.name.is_empty():
		_message.text = "Give this configuration a name."
		return
	for i in _profiles.entries.size():
		if i != _editing and _profiles.entries[i].name.nocasecmp_to(_draft.name) == 0:
			_message.text = "That configuration name is already in use."
			return
	var losses := _losses(Profiles.sanitize_powers(_draft.rank, _draft.powers))
	if not losses.is_empty():
		_rank_confirm.dialog_text = "Rank %d removes these investments or bonuses.\n\n%s\n\nCancel to choose another rank." % [_draft.rank, "\n".join(losses)]
		_rank_confirm.popup_centered()
		return
	_apply_rank()


func _apply_rank() -> void:
	_draft.powers = Profiles.sanitize_powers(_draft.rank, _draft.powers)
	_show_page(Page.GEAR)


func _gear() -> void:
	_label(Profiles.rank_text(_draft.rank, _draft.get("powers", {})), 288, 95, 520, 39, IVORY, true)
	_label(_draft.name, 1270, 161, 940, 32, IVORY)
	_picker("saber", 288, 410)
	_picker("model", 993, 554)
	_pack_picker()
	_button("Cancel", 288, 941, 260, _show_page.bind(Page.LIST))
	_button("Back", 829, 941, 208, _show_page.bind(Page.IDENTITY))
	_button("Force Powers", 1260, 941, 376, _show_page.bind(Page.POWERS))
	_button("Save", 1690, 941, 246, _save, true)


func _pack_picker() -> void:
	_draft["pack"] = Profiles.pack_id(_draft.get("pack"))
	_label("LOOT BACKPACK", 1560, 234, 480, 25, ICE)
	_panel(1320, 285, 480, 498)
	var preview := Preview.new()
	_place(preview, 1340, 314, 440, 440)
	preview.setup(false, _draft.pack, true)
	var caption := _label(Profiles.PACKS[_draft.pack], 1560, 807, 320, 36, IVORY, true)
	for step in [-1, 1]:
		_button("‹" if step < 0 else "›", 1560 + step * 205, 800, 70, func():
			var ids := Profiles.PACKS.keys()
			_draft.pack = ids[posmod(ids.find(_draft.pack) + step, ids.size())]
			caption.text = Profiles.PACKS[_draft.pack]
			preview.change_pack(_draft.pack)
		)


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
	if menu_audio:
		menu_audio.bind(btn)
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


func _power_icon(pid: String, x: int, y: int, enabled: bool, hint: String, info: Label) -> void:
	var icon := TextureRect.new()
	icon.name = "Icon_" + pid
	icon.texture = load("res://assets/ui/powers/%s.png" % pid)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.modulate = Color.WHITE if enabled else Color(0.55, 0.55, 0.64, 0.78)
	icon.mouse_filter = MOUSE_FILTER_STOP
	icon.mouse_entered.connect(func(): info.text = hint)
	icon.tooltip_text = hint
	if pid in Profiles.STANDARD:
		if enabled:
			icon.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		icon.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				icon.accept_event()
				_adjust_power(pid, 1 if event.button_index == MOUSE_BUTTON_LEFT else -1)
		)
	_place(icon, x, y, 68, 68)


func _powers(status_hint: String = "") -> void:
	var pdict := Profiles.sanitize_powers(_draft.rank, _draft.powers)
	_draft.powers = pdict
	var budget := Profiles.stars_budget(_draft.rank)
	var remaining := budget - Profiles.spent_stars(pdict)
	var light := Profiles.side_stars(pdict, "light")
	var dark := Profiles.side_stars(pdict, "dark")
	var alignment := "LIGHT" if light else ("DARK" if dark else "NEUTRAL")
	var green := Color("95f8b2")
	var red := Color("ff8c78")
	var accent := green if light else (red if dark else ICE)
	_panel(120, 44, 1680, 140, GOLD, Color("25120cd9"))
	_label(_draft.name, 960, 48, 1500, 48, GOLD, true)
	_label("%s  ·  Max Force %d  ·  Regen %.1f/s" % [
		Profiles.rank_text(_draft.rank, pdict), _draft.rank * 50, _draft.rank * 0.5
	], 960, 122, 1300, 28, IVORY)
	_label("Force Powers", 960, 195, 1100, 50, GOLD, true)
	var info := _label(status_hint if status_hint else "Click an icon to invest. Right-click to refund. Neutral powers stay available on either side.",
		960, 885, 1740, 24, IVORY)
	var groups := [
		["light", green, Profiles.LIGHT_CORE],
		["neutral", ICE, Profiles.NEUTRAL_CORE],
		["dark", red, Profiles.DARK_CORE],
	]
	for i in groups.size():
		var x := 380 + i * 580
		var side: String = groups[i][0]
		var color: Color = groups[i][1]
		var ids: Array = groups[i][2]
		_panel(x - 266, 280, 532, 482, color, Color("100c14e6"))
		_label(side.capitalize(), x, 288, 490, 38, color, true)
		for j in ids.size():
			var pid: String = ids[j]
			var data: Dictionary = Profiles.POWERS[pid]
			var count := int(pdict.get(pid, 0))
			var y := 350 + 83 * j
			var lock := Profiles.lock_reason(_draft.rank, pdict, pid)
			var err := Profiles.can_increment_power(_draft.rank, pdict, pid)
			var enabled := lock.is_empty()
			var hint := "%s — %s" % [data.label, data.desc if enabled else lock]
			_power_icon(pid, x - 246, y, enabled, hint, info)
			var label: String = data.label
			if _draft.rank < data.unlock:
				label += " (R%d)" % data.unlock
			var caption := _label(label, x - 62, y + 10, 212, 24, IVORY if enabled else Color("9193a4"))
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			var gems := StarRow.new()
			gems.budget = 4
			gems.count = count
			gems.tint = color if enabled else Color("55596b")
			_place(gems, x + 28, y + 14, 132, 40)
			var minus := _mini_btn("−", x + 172, y + 14, 38, 40, color, _adjust_power.bind(pid, -1))
			minus.disabled = count == 0
			minus.mouse_entered.connect(func(): info.text = hint)
			var plus := _mini_btn("+", x + 216, y + 14, 38, 40, color, _adjust_power.bind(pid, 1))
			plus.disabled = not err.is_empty()
			plus.tooltip_text = err if err else hint
			plus.mouse_entered.connect(func(): info.text = err if err else hint)
		if side == "neutral":
			_label("◆  " + alignment + "  ◆", x, 684, 500, 26, accent, true)
			_label("Refund aligned stars to switch sides" if light or dark else "Choose Light or Dark to align", x, 725, 504, 18, IVORY)
		else:
			var bonus: String = Profiles.ULTIMATES[side]
			var active := pdict.has(bonus)
			var progress := Profiles.side_stars(pdict, side)
			var desc := str(Profiles.POWERS[bonus].desc) if active else Profiles.lock_reason(_draft.rank, pdict, bonus)
			_power_icon(bonus, x - 246, 682, active, desc, info)
			var title := _label(Profiles.POWERS[bonus].label, x + 30, 677, 388, 26, GOLD if active else IVORY, true)
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			var detail := "Unlocked  ·  4★ bonus" if active else "Rank 8  ·  %d / 16 %s stars" % [progress, side.capitalize()]
			_label(detail, x + 30, 718, 388, 20, color).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var stars := StarRow.new()
	stars.budget = budget
	stars.count = remaining
	_place(stars, 480, 784, 960, 40)
	_label("%d of %d stars remaining" % [remaining, budget], 960, 828, 1080, 28, ICE, true)
	_button("Reset Stars", 760, 956, 260, func():
		_draft.powers = {}
		_rebuild_powers_page("All Force stars refunded.")
	)
	_button("Back", 1160, 956, 260, _show_page.bind(Page.GEAR), true)


func _adjust_power(pid: String, step: int) -> void:
	if pid not in Profiles.STANDARD:
		return
	var powers: Dictionary = _draft.powers
	if step > 0:
		var reason := Profiles.can_increment_power(_draft.rank, powers, pid)
		if reason:
			_rebuild_powers_page(reason)
			return
	elif not powers.has(pid):
		return
	powers[pid] = int(powers.get(pid, 0)) + step
	_rebuild_powers_page("%s  ·  %d★  —  %s" % [Profiles.POWERS[pid].label, powers[pid], Profiles.POWERS[pid].desc])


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

	var tint := Color("65c9ff")

	func _draw() -> void:
		if budget == 0:
			return
		var spacing := minf(40.0, size.x / budget)
		var radius := spacing * 0.39
		for i in budget:
			var point := Vector2(size.x * 0.5 + (i - (budget - 1) * 0.5) * spacing, 20)
			var diamond := PackedVector2Array()
			for ray in 4:
				diamond.append(point + Vector2.RIGHT.rotated(ray * PI / 2) * radius)
			draw_colored_polygon(diamond, tint.darkened(0.45 if i < count else 0.9))
			diamond.append(diamond[0])
			draw_polyline(diamond, tint if i < count else tint.darkened(0.45), 1.8, true)
			if i < count:
				draw_circle(point, radius, Color(tint, 0.24))
				var star := PackedVector2Array()
				for ray in 8:
					star.append(point + Vector2.RIGHT.rotated(ray * PI / 4) * radius * (1.0 if ray % 2 == 0 else 0.28))
				draw_colored_polygon(star, Color.WHITE)

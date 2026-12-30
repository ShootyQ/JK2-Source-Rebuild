extends CanvasLayer

signal closed

const MenuAudio := preload("res://scripts/audio/menu_audio.gd")
var menu_audio: MenuAudio

const UserSettings := preload("res://scripts/settings/user_settings.gd")

const GOLD := Color("ffb544")
const IVORY := Color("ffe4ac")
const ICE := Color("6ecbff")
const BG_PANEL := Color(0.04, 0.05, 0.09, 0.94)

var _listening_action: String = ""
var _bind_buttons: Dictionary = {} # action_id -> Button
var _sens_label: Label
const CHANNEL_NAMES := {"Master": "Master", "Music": "Music", "SFX": "Sound Effects"}
var _sens_slider: HSlider
var _volume_sliders := {}
var _status_lbl: Label
var _quality_btn: Button
var _scale_btn: Button
var _flash_btn: Button
var _fs_btn: Button


func _ready() -> void:
	layer = 60
	visible = false
	UserSettings.ensure_loaded()
	_build_ui()


func open_menu() -> void:
	_listening_action = ""
	_refresh_all()
	visible = true


func close_menu() -> void:
	_listening_action = ""
	visible = false
	closed.emit()


func _style_box(fill: Color, border: Color, bw: int = 2, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _make_button(txt: String, font_size: int, primary: bool = false) -> Button:
	var b := Button.new()
	if menu_audio:
		menu_audio.bind(b)
	b.text = txt
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", IVORY if primary else GOLD)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _style_box(Color(0.24, 0.12, 0.04, 0.92) if primary else Color(0.07, 0.09, 0.14, 0.90), GOLD if primary else Color(0.42, 0.56, 0.76, 0.85), 2, 5))
	b.add_theme_stylebox_override("hover", _style_box(Color(0.38, 0.20, 0.06, 0.96), IVORY, 2, 5))
	b.add_theme_stylebox_override("pressed", _style_box(Color(0.16, 0.08, 0.03, 0.96), GOLD, 2, 5))
	return b


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.04, 0.78)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 680)
	var psb := _style_box(BG_PANEL, GOLD, 2, 10)
	psb.content_margin_left = 28
	psb.content_margin_right = 28
	psb.content_margin_top = 22
	psb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", psb)
	center.add_child(panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 14)
	panel.add_child(root_v)

	# Title
	var title := Label.new()
	title.text = "SETTINGS  &  KEYBINDINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", GOLD)
	root_v.add_child(title)

	# Top row: Sensitivity, Fullscreen
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 24)
	root_v.add_child(top_bar)

	# Mouse Sensitivity
	var sens_box := VBoxContainer.new()
	sens_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sens_box)
	_sens_label = Label.new()
	_sens_label.add_theme_font_size_override("font_size", 15)
	_sens_label.add_theme_color_override("font_color", ICE)
	sens_box.add_child(_sens_label)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.25
	_sens_slider.max_value = 2.5
	_sens_slider.step = 0.05
	_sens_slider.value_changed.connect(func(v: float):
		UserSettings.set_sensitivity(v)
		_sens_label.text = "Mouse Sensitivity: %.2fx" % v
	)
	sens_box.add_child(_sens_slider)

	# Fullscreen Toggle
	_fs_btn = _make_button("Display: Fullscreen", 16, false)
	_fs_btn.custom_minimum_size = Vector2(210, 42)
	_fs_btn.pressed.connect(_on_toggle_display)
	top_bar.add_child(_fs_btn)
	_flash_btn = _make_button("Reduced Flashes: Off", 16, false)
	_flash_btn.custom_minimum_size = Vector2(212, 42)
	_flash_btn.tooltip_text = "Dim Light and Dark Force effects and use a dark veil for Blinding."
	_flash_btn.pressed.connect(func():
		UserSettings.reduced_flashes = not UserSettings.reduced_flashes
		UserSettings.save_to_disk()
		_refresh_all()
	)
	top_bar.add_child(_flash_btn)

	var audio := HBoxContainer.new()
	audio.add_theme_constant_override("separation", 16)
	root_v.add_child(audio)
	_quality_btn = _make_button("Graphics: Ultra", 15, false)
	_quality_btn.custom_minimum_size = Vector2(182, 42)
	_quality_btn.tooltip_text = "Cycle Laptop / Balanced / Ultra lighting & post-processing live. Use launch_laptop.bat for Intel UHD OpenGL mode."
	_quality_btn.pressed.connect(func():
		if not UserSettings.is_forward_plus():
			_status_lbl.text = "Running in OpenGL Compatibility (Laptop) mode. Launch normally for Balanced / Ultra."
			return
		var presets: PackedStringArray = UserSettings.QUALITY_PRESETS
		var idx: int = presets.find(UserSettings.effective_quality())
		var next_preset: String = presets[(idx + 1) % presets.size()]
		UserSettings.set_graphics_quality(next_preset)
		_refresh_display_btn()
		_status_lbl.text = "Graphics quality set to %s." % UserSettings.quality_label()
	)
	audio.add_child(_quality_btn)
	_scale_btn = _make_button("3D Res: 100%", 15, false)
	_scale_btn.custom_minimum_size = Vector2(148, 42)
	_scale_btn.tooltip_text = "Lower the 3D resolution for faster rendering. Menus and HUD stay sharp."
	_scale_btn.pressed.connect(func():
		var scales := UserSettings.RENDER_SCALES
		UserSettings.render_percent = scales[(scales.find(UserSettings.render_percent) + 1) % scales.size()]
		UserSettings.apply_graphics()
		UserSettings.save_to_disk()
		_refresh_display_btn()
	)
	audio.add_child(_scale_btn)
	for channel: String in CHANNEL_NAMES:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		audio.add_child(box)
		var label := Label.new()
		label.add_theme_color_override("font_color", ICE)
		box.add_child(label)
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value_changed.connect(func(value: float):
			UserSettings.set_volume(channel, value)
			label.text = _volume_text(channel)
		)
		box.add_child(slider)
		_volume_sliders[channel] = [slider, label]

	root_v.add_child(HSeparator.new())

	# Scrollable 2-column Keybindings area
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override("separation", 12)
	scroll.add_child(list_v)

	var groups := ["Movement", "Combat", "Force"]
	var group_titles := {
		"Movement": "MOVEMENT",
		"Combat": "COMBAT  &  WEAPONS",
		"Force": "FORCE POWERS",
	}
	for g in groups:
		var gh := Label.new()
		gh.text = group_titles[g]
		gh.add_theme_font_size_override("font_size", 17)
		gh.add_theme_color_override("font_color", GOLD)
		list_v.add_child(gh)

		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 24)
		grid.add_theme_constant_override("v_separation", 6)
		list_v.add_child(grid)

		for def in UserSettings.BIND_DEFS:
			if String(def["group"]) != g:
				continue
			var aid := String(def["id"])
			var row := HBoxContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("separation", 10)
			grid.add_child(row)

			var lbl := Label.new()
			lbl.text = String(def["label"])
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_font_size_override("font_size", 15)
			lbl.add_theme_color_override("font_color", IVORY)
			row.add_child(lbl)

			var btn := _make_button(UserSettings.binding_label(aid), 15, false)
			btn.custom_minimum_size = Vector2(142, 34)
			btn.pressed.connect(_start_listening.bind(aid))
			row.add_child(btn)
			_bind_buttons[aid] = btn

	# Status hint
	_status_lbl = Label.new()
	_status_lbl.text = "Choose a binding, then press a key or mouse button. Force powers also accept Alt + key."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", ICE)
	root_v.add_child(_status_lbl)

	# Bottom buttons
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_theme_constant_override("separation", 24)
	root_v.add_child(bot)

	var reset_btn := _make_button("Reset Defaults", 20, false)
	reset_btn.custom_minimum_size = Vector2(210, 48)
	reset_btn.pressed.connect(func():
		_listening_action = ""
		UserSettings.reset_defaults(true)
		_refresh_all()
		_status_lbl.text = "All keybindings and settings reset to defaults."
	)
	bot.add_child(reset_btn)

	var done_btn := _make_button("Done", 22, true)
	done_btn.custom_minimum_size = Vector2(210, 48)
	done_btn.pressed.connect(close_menu)
	bot.add_child(done_btn)


func _start_listening(action_id: String) -> void:
	_listening_action = action_id
	_refresh_all()
	_status_lbl.text = "Press any key or mouse button for '%s'... (Esc to cancel)" % _label_for_action(action_id)


func _label_for_action(action_id: String) -> String:
	for def in UserSettings.BIND_DEFS:
		if String(def["id"]) == action_id:
			return String(def["label"])
	return action_id


func _on_toggle_display() -> void:
	var win := get_window()
	if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		win.mode = Window.MODE_WINDOWED
		win.size = Vector2i(1280, 720)
	else:
		win.mode = Window.MODE_FULLSCREEN
	_refresh_display_btn()


func _refresh_display_btn() -> void:
	if _fs_btn == null:
		return
	var win := get_window()
	var is_fs := (win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN)
	if _quality_btn != null:
		if UserSettings.is_forward_plus():
			_quality_btn.text = "Graphics: %s" % UserSettings.quality_label()
		else:
			_quality_btn.text = "Graphics: Laptop (GL)"
	_scale_btn.text = "3D Res: %d%%" % UserSettings.render_percent
	_flash_btn.text = "Reduced Flashes: On" if UserSettings.reduced_flashes else "Reduced Flashes: Off"
	_fs_btn.text = "Display: Fullscreen" if is_fs else "Display: Windowed"


func _volume_text(channel: String) -> String:
	return "%s: %d%%" % [CHANNEL_NAMES[channel], roundi(UserSettings.volumes[channel] * 100)]


func _refresh_all() -> void:
	if _sens_slider != null:
		_sens_slider.set_value_no_signal(UserSettings.mouse_sensitivity_mult)
		_sens_label.text = "Mouse Sensitivity: %.2fx" % UserSettings.mouse_sensitivity_mult
	for channel: String in _volume_sliders:
		var controls: Array = _volume_sliders[channel]
		controls[0].set_value_no_signal(UserSettings.volumes[channel])
		controls[1].text = _volume_text(channel)
	_refresh_display_btn()
	for aid in _bind_buttons.keys():
		var btn: Button = _bind_buttons[aid]
		if aid == _listening_action:
			btn.text = "Press key..."
			btn.add_theme_color_override("font_color", Color.WHITE)
		else:
			btn.text = UserSettings.binding_label(aid)
			btn.add_theme_color_override("font_color", GOLD)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not _listening_action.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			var ke := event as InputEventKey
			get_viewport().set_input_as_handled()
			if ke.keycode == KEY_ESCAPE:
				_listening_action = ""
				_refresh_all()
				_status_lbl.text = "Rebind cancelled."
				return
			var code := int(ke.keycode)
			if _listening_action.begins_with("force_"):
				if code == KEY_ALT:
					_status_lbl.text = "Hold Alt and press a key."
					return
				if ke.alt_pressed:
					code |= KEY_MASK_ALT
			_accept_binding("key", code)
			return
		elif event is InputEventMouseButton and event.pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				return
			get_viewport().set_input_as_handled()
			_accept_binding("mouse", int(mb.button_index))
			return
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_menu()

func _accept_binding(kind: String, code: int) -> void:
	var conflict := UserSettings.conflict(_listening_action, kind, code)
	if not conflict.is_empty():
		_status_lbl.text = "Already bound to %s. Try another key or Esc." % conflict
		return
	var target := _listening_action
	_listening_action = ""
	UserSettings.set_binding(target, kind, code)
	_refresh_all()
	_status_lbl.text = "Bound '%s' to %s." % [_label_for_action(target), UserSettings.binding_label(target)]

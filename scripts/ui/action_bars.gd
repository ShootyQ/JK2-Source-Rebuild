extends RefCounted

const Settings := preload("res://scripts/settings/user_settings.gd")
const Profiles := preload("res://scripts/player/character_profiles.gd")
const INVENTORY := preload("res://assets/ui/inventory.svg")
const GEAR := ["weapon_saber", "weapon_pistol", "weapon_rifle", "weapon_crossbow",
	"weapon_rail", "slot_thermal", "slot_bacta", "weapon_concussion", "weapon_sequencer", "weapon_repeater"]
const ICE := Color("78eaff")
const GOLD := Color("ffbc58")
const RED := Color("ff755e")
const INK := Color("06101cea")
const RIM := Color("476376")
var icons := {}
var canvas: Control


func _init() -> void:
	for id in Profiles.POWERS:
		icons[id] = load("res://assets/ui/powers/%s.png" % id)


static func key(action: String) -> String:
	var label := Settings.binding_label(action)
	if label == "Unbound" and action in ["slot_thermal", "slot_bacta"]:
		label = Settings.binding_label("use_bacta" if action == "slot_bacta" else "throw_detonator")
	return label.replace("Left Click", "LMB").replace("Right Click", "RMB").replace("Middle Click", "MMB").replace("Mouse ", "M")


func text_at(pos: Vector2, label: String, color: Color, size: int, width: float) -> void:
	var font := ThemeDB.fallback_font
	var point := pos.round()
	while size > 9 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	canvas.draw_string_outline(font, point, label, HORIZONTAL_ALIGNMENT_CENTER, width, size, 3, Color(Color.BLACK,color.a))
	canvas.draw_string(font, point, label, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


func frame(box: Rect2, edge: Color, selected: bool) -> void:
	canvas.draw_rect(box, INK)
	canvas.draw_rect(box, edge, false, 2 if selected else 1)
	if selected:
		canvas.draw_rect(Rect2(box.position + Vector2(4,-2), Vector2(box.size.x - 8,3)), edge)


func draw(target: Control, vp: Vector2, info: Dictionary, charging: bool) -> void:
	canvas = target
	var compact := vp.x < 1000
	var scale := canvas.get_viewport().get_screen_transform().get_scale().x
	var step := floorf(clampf((vp.x - (312 if compact else 560)) / 10, 32, 70 if scale > 0.75 else 84))
	var side := step - 4
	var fs := int(clampf(step * 0.245, 10, 21))
	var y := vp.y - step - fs - 9
	var counts: Array = info.get("counts", [])
	for i in 10:
		var box := Rect2(floorf(vp.x / 2 - 5 * step + i * step + 2), y, side, side)
		var selected: bool = (i + 1 == info.get("weapon", 0) and not charging) or (i == 5 and charging)
		var empty := i >= GEAR.size()
		var missing := (int(info.get("missing", 0)) & (1 << (i + 1))) != 0
		var count := int(counts[i]) if i < counts.size() else -1
		frame(box, GOLD if selected else Color("284354") if empty else RIM, selected)
		if not empty:
			var tint := Color(1,1,1,0.25) if missing or count == 0 else Color.WHITE
			canvas.draw_texture_rect_region(INVENTORY, box.grow(-fs*0.57), Rect2(i*96,0,96,96), tint)
			if count >= 0:
				text_at(box.position + Vector2(0,side-3), "–" if missing else str(count), RED if count == 0 or missing else ICE, fs, side)
		canvas.draw_rect(Rect2(box.position + Vector2.ONE*2, Vector2(side-4,fs+1)), Color("040910ca"))
		text_at(box.position + Vector2(0,fs), str((i+1)%10) if empty else key(GEAR[i]), RIM if empty else GOLD if selected else Color.WHITE, fs, side)

	var slots: Array = info.get("slots", [])
	if slots.is_empty():
		return
	y -= step + 2
	var active := 0
	var low := false
	var fade := float(info.get("notice_left", 0))
	for i in slots.size():
		var slot: Dictionary = slots[i]
		var id: String = slot.id
		var selected: bool = id == info.power_id
		if selected:
			low = slot.low
		var recent: bool = fade > 0 and id == info.notice
		var lift := 5.0 * clampf((fade - 1.05) / 0.35, 0, 1) if recent else 0.0
		var box := Rect2(floorf((vp.x - slots.size()*step)/2 + i*step + 2), roundf(y-lift), side, side)
		var live: bool = slot.left > 0
		var edge := GOLD if selected else ICE if live else RED if slot.low else RIM
		frame(box, edge, selected)
		canvas.draw_texture_rect(icons[id], box.grow(-3), false)
		if live or slot.cd > 0 or slot.low:
			canvas.draw_rect(box.grow(-2), Color("07101ab5"))
		if live or slot.cd > 0:
			var value := "%ds" % ceili(slot.left) if live else "%.1f" % maxf(slot.cd, 0.1)
			text_at(box.position + Vector2(0,side*0.65), value, ICE if live else GOLD, fs+5, side)
		if live:
			var x := vp.x - 80 - active * 62
			canvas.draw_texture_rect(icons[id], Rect2(x,40,56,56), false)
			canvas.draw_rect(Rect2(x,72,56,24), INK)
			text_at(Vector2(x,94), "%ds" % ceili(slot.left), ICE, 19, 56)
			active += 1
		canvas.draw_rect(Rect2(box.position + Vector2.ONE*2, Vector2(side-4,fs+1)), Color("040910eb"))
		text_at(box.position + Vector2(0,fs), key("force_%s_key" % id), Color.WHITE, fs, side)
		for j in int(slot.stars):
			var center := box.position + Vector2(side/2 + (j - (slot.stars-1)*0.5)*7, side-7)
			canvas.draw_circle(center, 3.1, Color.BLACK)
			canvas.draw_circle(center, 2.1, GOLD)
		if recent:
			var label := "%s   ·   %d F" % [String(Profiles.POWERS[id].label).to_upper(), slot.cost]
			if info.get("denied", false):
				label += "   •   LOW FORCE"
			var alpha := clampf(fade * 3, 0, 1)
			var tint := RED if info.get("denied", false) else GOLD
			text_at(Vector2(vp.x/2-225,y-13), label, Color(tint,alpha), fs+3, 450)
	var strip := "%s / %s    ‹  %s  ›    %d★   ·   %d F    [%s] CAST" % [key("force_prev"), key("force_next"), info.power_label, info.power_stars, info.power_cost, key("force_cast")]
	text_at(Vector2(vp.x/2-5*step,vp.y-7), strip, RED if low else ICE, fs, 10*step)

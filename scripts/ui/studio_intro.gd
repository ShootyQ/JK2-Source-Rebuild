extends CanvasLayer

signal reveal_menu

const UMD := preload("res://assets/ui/umd.png")
const XYCORE := preload("res://assets/ui/xycore.png")
var sequence: Tween
var _revealed := false


func _ready() -> void:
	layer = 110
	var black := ColorRect.new()
	black.name = "Curtain"
	black.color = Color.BLACK
	add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mark := TextureRect.new()
	mark.name = "Mark"
	mark.texture = UMD
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	black.add_child(mark)
	mark.anchor_left = 0.12
	mark.anchor_right = 0.88
	mark.anchor_top = 0.18
	mark.anchor_bottom = 0.82
	mark.modulate.a = 0
	sequence = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_show_mark(mark)
	sequence.tween_callback(func(): mark.texture = XYCORE)
	_show_mark(mark)
	sequence.tween_callback(_reveal)
	sequence.tween_property(black, "modulate:a", 0.0, 0.48)
	sequence.tween_callback(finish)


func _show_mark(mark: TextureRect) -> void:
	sequence.tween_property(mark, "modulate:a", 1.0, 0.55)
	sequence.tween_interval(1.30)
	sequence.tween_property(mark, "modulate:a", 0.0, 0.50)


func _reveal() -> void:
	if not _revealed:
		_revealed = true
		reveal_menu.emit()


func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if is_queued_for_deletion():
		return
	sequence.kill()
	set_process_input(false)
	hide()
	queue_free()
	_reveal()

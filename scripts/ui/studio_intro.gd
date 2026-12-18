extends CanvasLayer

signal finished
var sequence: Tween


func _ready() -> void:
	layer = 110
	var black := ColorRect.new()
	black.color = Color.BLACK
	add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mark := TextureRect.new()
	mark.texture = preload("res://assets/ui/umd_creations.png")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	black.add_child(mark)
	mark.anchor_left = 0.20
	mark.anchor_right = 0.80
	mark.anchor_top = 0.14
	mark.anchor_bottom = 0.86
	mark.modulate.a = 0
	sequence = create_tween().set_trans(Tween.TRANS_SINE)
	sequence.tween_property(mark, "modulate:a", 1.0, 0.60)
	sequence.tween_interval(1.35)
	sequence.tween_property(mark, "modulate:a", 0.0, 0.65)
	sequence.tween_callback(finish)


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
	finished.emit()

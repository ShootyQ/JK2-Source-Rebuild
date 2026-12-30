extends Node

const Audio := preload("res://scripts/audio/jk_audio.gd")
var hover := AudioStreamPlayer.new()
var select := AudioStreamPlayer.new()


func _ready() -> void:
	for voice in [hover, select]:
		voice.bus = &"SFX"
		add_child(voice)
	hover.stream = Audio.load_wav("beep1.wav")
	hover.volume_db = -13
	select.stream = Audio.load_wav("lgclick1.wav")
	select.volume_db = -7


func bind(button: BaseButton) -> void:
	button.mouse_entered.connect(_highlight.bind(button))
	button.focus_entered.connect(func():
		if not button.is_hovered() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_highlight(button)
	)
	if button is OptionButton:
		button.get_popup().id_focused.connect(func(_id): _highlight(button))
		button.get_popup().id_pressed.connect(func(_id): confirm())
	else:
		button.pressed.connect(confirm)


func _highlight(button: BaseButton) -> void:
	if button.is_visible_in_tree() and not button.disabled:
		hover.play()


func confirm() -> void:
	hover.stop()
	select.play()


func _exit_tree() -> void:
	hover.stop()
	select.stop()

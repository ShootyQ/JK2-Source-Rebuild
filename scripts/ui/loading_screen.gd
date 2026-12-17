extends Control

const ART := preload("res://assets/ui/statues.png")
const GOLD := Color("ffb539")
const RED := Color("ff6040")
const CENTER := 1390.0
const WIDTH := 728.0

var _title := ""
var _objective := ""
var _stage := ""
var _progress := 0.0
var _heading := FontVariation.new()
var _body := FontVariation.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_heading.base_font = ThemeDB.fallback_font
	_heading.variation_transform = Transform2D(Vector2(0.68, 0), Vector2.DOWN, Vector2.ZERO)
	_heading.variation_embolden = 1.2
	_heading.spacing_glyph = 3
	_body.base_font = ThemeDB.fallback_font
	_body.variation_embolden = 0.65


func begin(path: String, solo: bool) -> void:
	var key := path.get_file().get_basename()
	_title = key.capitalize()
	if "oasis" in key.to_lower() or key.to_lower() == "m10":
		_title = "Canyon Oasis"
		_objective = "Follow the waterfall to the lower pool.\nDive beneath the surface and find\na route back to the upper ledges."
	elif key == "test_cavern":
		_objective = "Explore the cavern and cross the pool.\nPractice your jumps between ledges\nand find a route to high ground."
	else:
		_objective = "Scout the arena. Find high ground\nand learn the fastest routes\nbetween the upper and lower levels."
	if not solo:
		_objective = "Outscore your rivals in the arena.\nControl the high ground and keep\nan escape route in sight."
	modulate.a = 1.0
	show()
	stage(0.03, "Loading...")


func stage(progress: float, message: String) -> void:
	_progress = clampf(progress, 0.0, 1.0)
	_stage = message
	queue_redraw()


func _text(line: String, baseline: float, font: Font, height: int, color: Color) -> void:
	while height > 18 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > WIDTH:
		height -= 1
	var at := Vector2(CENTER - WIDTH * 0.5, baseline)
	draw_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, WIDTH, height, 7, Color("100603"))
	draw_string(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, WIDTH, height, color)


func _draw() -> void:
	# Keep both heads and all text in frame, including on 4:3 and ultrawide monitors.
	var factor := minf(size.x / 1920.0, size.y / 1080.0)
	var canvas := Vector2(1920, 1080)
	draw_rect(Rect2(Vector2.ZERO, size), Color("0c0604"))
	draw_set_transform((size - canvas * factor) * 0.5, 0.0, Vector2.ONE * factor)
	draw_texture_rect(ART, Rect2(Vector2.ZERO, canvas), false)
	_text(_title, 376, _heading, 72, GOLD)
	var bar := Rect2(CENTER - 310, 438, 620, 36)
	draw_rect(bar.grow(5), Color("160500"))
	draw_rect(bar.grow(2), Color("ae381b"), false, 2)
	draw_rect(bar, Color("350902"))
	var fill := Rect2(bar.position, Vector2(bar.size.x * _progress, bar.size.y))
	draw_rect(fill, Color("bd190b"))
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, 3)), Color("fa5431"))
	_text(_stage, 523, _body, 32, RED)
	_text("Objectives", 643, _heading, 51, GOLD)
	var y := 710
	for line in _objective.split("\n"):
		_text(line, y, _body, 33, RED)
		y += 45

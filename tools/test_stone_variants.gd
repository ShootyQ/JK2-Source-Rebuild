# godot --headless --script tools/test_stone_variants.gd
extends SceneTree

const Map := preload("res://scripts/maps/auto_collision_map.gd")
const TEST_BASE := "res://assets/materials/oasis/variants/__test_albedo."


func _initialize() -> void:
	var map := Map.new()
	var fallback := GradientTexture1D.new()
	var jpg := GradientTexture1D.new()
	var png := GradientTexture1D.new()
	# Register in-memory resources so this test never writes to the art folder.
	var missing := map._stone_variant("__test", fallback) == fallback
	jpg.take_over_path(TEST_BASE + "jpg")
	var found := map._stone_variant("__test", fallback) == jpg
	png.take_over_path(TEST_BASE + "png")
	var priority := map._stone_variant("__test", fallback) == png
	var isolated := map._stone_variant("__other", fallback) == fallback
	map.free()
	if not (missing and found and priority and isolated):
		push_error("Variant fallback, JPG, PNG priority, isolation = %s" % [[missing, found, priority, isolated]])
		quit(1)
		return
	print("PASS: stone variant fallback, JPG, PNG priority and family isolation")
	quit()

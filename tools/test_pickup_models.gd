extends SceneTree

const Models := preload("res://scripts/maps/pickup_models.gd")
const Preview := preload("res://scripts/ui/character_preview.gd")
const Item := preload("res://scripts/maps/oasis_pickup.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var preview := Preview.new()
	preview.size = Vector2(440, 440)
	root.add_child(preview)
	preview.setup(false, "outlander", true)
	var bag := Item.new()
	bag.kind = "pack"
	bag.dropped = true
	bag.active = false
	root.add_child(bag)
	for id in ["health", "bacta", "chomper", "reaper", "sparkle", "bubbles", "orbit", "outlander"]:
		var medical: bool = id in ["health", "bacta"]
		var model: Node3D
		if medical:
			model = Models.build(id)
			root.add_child(model)
		else:
			preview.change_pack(id)
			bag.apply_state(Vector3.ZERO, true, false, 1, {"skin":id})
			model = bag._pack
			check(preview._turntable.get_child_count() == 1, "One preview only")
			check(preview._turntable.get_child(0).get_class() == model.get_class(), "Preview matches drop")
			var path := "res://assets/models/backpacks/%s.glb" % id
			check(preview._turntable.get_child(0).scene_file_path == path and model.scene_file_path == path, "GLB for " + id)
		var mesh: MeshInstance3D = model if model is MeshInstance3D else model.find_children("*","MeshInstance3D",true,false)[0]
		var pose := mesh.global_transform
		if not medical:
			pose = bag._display.global_transform.affine_inverse() * pose
		var bounds := pose * mesh.get_aabb()
		var size := bounds.size
		print(id, " ", size)
		check(bounds.get_center().length() < 0.002, "Centered " + id)
		check(mesh.get_active_material(0).albedo_texture != null, "Texture " + id)
		if medical:
			check(is_equal_approx(size.x, 0.45) if id == "health" else is_equal_approx(size.y, 0.65), "Medical scale")
			model.free()
		else:
			check(is_equal_approx(size.y, 0.55) and bag.is_processing(), "Pack scale and rotation")
			bag.apply_state(Vector3.ZERO, false, false, 2)
			check(not bag.visible and not bag.is_processing(), "Inactive slot")
	preview.free()
	bag.free()
	if failures == 0:
		print("PASS: six textured GLB backpacks, medical models, dimensions, previews and drop reuse")
	quit(1 if failures else 0)

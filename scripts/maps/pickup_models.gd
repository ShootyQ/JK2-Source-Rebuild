extends RefCounted

const SCENES := {
	"thermal": "res://detantator_belt.glb",
	"health": "res://Meshy_AI_Field_Medic_Case_20261218_texture.glb",
	"bacta": "res://BactaTank.glb",
	"outlander": "res://assets/models/backpacks/outlander.glb",
	"orbit": "res://assets/models/backpacks/orbit.glb",
	"sparkle": "res://assets/models/backpacks/sparkle.glb",
	"reaper": "res://assets/models/backpacks/reaper.glb",
	"chomper": "res://assets/models/backpacks/chomper.glb",
	"bubbles": "res://assets/models/backpacks/bubbles.glb",
}


static func resource_for(id: String) -> PackedScene:
	return load(SCENES.get(id, SCENES.outlander)) as PackedScene


# The supplied GLBs have a single unrotated mesh. Keep its bounding box
# centered on the turntable even when the exported pivot is offset.
static func build(id: String) -> Node3D:
	var model := resource_for(id).instantiate() as Node3D
	var mesh: MeshInstance3D
	if model is MeshInstance3D:
		mesh = model
	else:
		mesh = model.find_children("*", "MeshInstance3D", true, false)[0]
	var bounds := mesh.get_aabb()
	var size := bounds.size
	var scale_factor := (0.65 if id == "bacta" else 0.55) / size.y
	if id == "health":
		scale_factor = 0.45 / size.x
	if id == "thermal":
		scale_factor = 0.62 / size.x
	model.scale = Vector3.ONE * scale_factor
	if mesh == model:
		model.position -= bounds.get_center() * scale_factor
	else:
		mesh.position -= bounds.get_center()
	return model

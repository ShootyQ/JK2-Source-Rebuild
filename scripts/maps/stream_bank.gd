extends MeshInstance3D

const OasisEnv := preload("res://scripts/maps/oasis_environment.gd")


func _ready() -> void:
	var stream := get_parent() as MeshInstance3D
	var plane := stream.mesh as PlaneMesh
	var half_size := plane.size * 0.5
	# Start the slope inside the 5.2 m channel so its vertical walls stay covered.
	half_size.x = 2.52
	mesh = OasisEnv.build_sloped_bank(-half_size, half_size, 0.0, -stream.position.y + 0.035)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

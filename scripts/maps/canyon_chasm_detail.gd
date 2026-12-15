@tool
extends Node3D

# Procedurally populates repeating architectural lighting & chasm details
# (LED rail strips, amber catwalk markers, circular ceiling fixtures, and deep pit lights)
# so canyon_chasm.tscn stays super clean and editable in Godot 4.

const GENERATED_NODE_NAME := "_GeneratedDetails"


func _ready() -> void:
	_rebuild_details()


func _rebuild_details() -> void:
	var old := get_node_or_null(GENERATED_NODE_NAME)
	if old:
		old.queue_free()

	var root := Node3D.new()
	root.name = GENERATED_NODE_NAME
	add_child(root)

	# Emissive materials
	var mat_led_white := _make_emissive(Color(0.85, 0.94, 1.0), 4.2)
	var mat_amber := _make_emissive(Color(1.0, 0.56, 0.14), 5.0)
	var mat_cyan := _make_emissive(Color(0.28, 0.80, 1.0), 4.6)
	var mat_steel := StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.22, 0.26, 0.31)
	mat_steel.metallic = 0.82
	mat_steel.roughness = 0.34

	# 1. Iconic row of glowing white-blue LED segments along Upper Walkway rail (Y = 5.45)
	var led_mesh := BoxMesh.new()
	led_mesh.size = Vector3(0.24, 0.28, 0.08)
	# North rail (Z = -8.55, X from -16 to +15)
	for i in range(44):
		var x := -15.5 + i * 0.72
		_add_mesh(root, led_mesh, mat_led_white, Vector3(x, 5.45, -8.55))
	# East rail (X = 14.45, Z from -8.5 to +14)
	var led_mesh_e := BoxMesh.new()
	led_mesh_e.size = Vector3(0.08, 0.28, 0.24)
	for i in range(30):
		var z := -8.0 + i * 0.72
		_add_mesh(root, led_mesh_e, mat_led_white, Vector3(14.45, 5.45, z))

	# 2. Warm amber recessed floor light strips along Lower Catwalk (Y = 0.06)
	var amber_mesh := BoxMesh.new()
	amber_mesh.size = Vector3(0.85, 0.08, 0.22)
	for x in [-13.5, -10.0, -6.5, -3.0, 0.5, 4.0, 7.5, 11.0]:
		_add_mesh(root, amber_mesh, mat_amber, Vector3(x, 0.06, -9.2))
	var amber_mesh_e := BoxMesh.new()
	amber_mesh_e.size = Vector3(0.22, 0.08, 0.85)
	for z in [-6.0, -2.0, 2.0, 6.0, 10.0]:
		_add_mesh(root, amber_mesh_e, mat_amber, Vector3(13.2, 0.06, z))

	# 3. Circular recessed overhead ceiling lights (Y = 12.25)
	var ceil_rim := CylinderMesh.new()
	ceil_rim.top_radius = 1.15
	ceil_rim.bottom_radius = 1.15
	ceil_rim.height = 0.22
	var ceil_glow := CylinderMesh.new()
	ceil_glow.top_radius = 0.85
	ceil_glow.bottom_radius = 0.85
	ceil_glow.height = 0.14
	for i in range(8):
		var ang := (TAU * i) / 8.0 + 0.25
		var pos := Vector3(cos(ang) * 14.5, 12.25, sin(ang) * 14.5)
		_add_mesh(root, ceil_rim, mat_steel, pos)
		_add_mesh(root, ceil_glow, mat_led_white, pos + Vector3(0, -0.06, 0))

	# 4. Warm Amber grazing lights along the curved cliff & 3 support pillars
	var amber_positions := [
		Vector3(-12.5, 9.8, -11.5),
		Vector3(-5.0, 9.8, -15.5),
		Vector3(3.5, 9.8, -15.5),
		Vector3(11.5, 9.8, -11.5),
		Vector3(15.5, 9.8, -2.0),
		Vector3(14.5, 9.8, 7.5),
		# Grazing lights on the 3 lower-to-upper support pillars
		Vector3(-5.5, 3.6, -9.8),
		Vector3(0.0, 3.6, -9.8),
		Vector3(5.5, 3.6, -9.8),
		# Lower catwalk pools
		Vector3(-10.5, 1.4, -10.0),
		Vector3(9.5, 1.4, -10.0),
		Vector3(12.2, 1.4, 3.0),
	]
	for p in amber_positions:
		var lt := OmniLight3D.new()
		lt.position = p
		lt.light_color = Color(1.0, 0.56, 0.18)
		lt.light_energy = 2.6
		lt.omni_range = 12.5
		lt.omni_attenuation = 1.35
		root.add_child(lt)

	# 5. Cool Steel-Blue chasm depth lights & glowing lower doorway headers
	var pit_door_bar := BoxMesh.new()
	pit_door_bar.size = Vector3(2.4, 0.22, 0.18)
	var pit_positions := [
		Vector3(-6.0, -7.5, -10.8),
		Vector3(5.0, -7.5, -10.8),
		Vector3(10.8, -9.0, 1.5),
		Vector3(-2.0, -13.5, 2.0),
	]
	for p in pit_positions:
		_add_mesh(root, pit_door_bar, mat_cyan, p)
		var clt := OmniLight3D.new()
		clt.position = p + Vector3(0, -1.0, 1.2)
		clt.light_color = Color(0.26, 0.72, 1.0)
		clt.light_energy = 3.2
		clt.omni_range = 18.0
		clt.omni_attenuation = 1.15
		root.add_child(clt)

	# Upper alcove cool blue side indicator strips
	var ind_strip := BoxMesh.new()
	ind_strip.size = Vector3(0.14, 0.75, 0.12)
	_add_mesh(root, ind_strip, mat_cyan, Vector3(-11.4, 6.2, -16.8))
	_add_mesh(root, ind_strip, mat_cyan, Vector3(-6.6, 6.2, -16.8))


func _make_emissive(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	return m


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _on_chasm_kill_zone_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		body.global_position = Vector3(14.5, 6.5, 10.5)
		body.velocity = Vector3.ZERO

extends RefCounted

const Profiles := preload("res://scripts/player/character_profiles.gd")
const SCENES := {
	"thermal": "res://detantator_belt.glb",
	"health": "res://Meshy_AI_Field_Medic_Case_20261218_texture.glb",
	"bacta": "res://BactaTank.glb",
	"sparkle": "res://UnicornPack.glb",
	"reaper": "res://SkullPack.glb",
	"chomper": "res://ChompPack.glb",
	"bubbles": "res://OctopusPack.glb",
}


static func resource_for(id: String) -> Resource:
	if SCENES.has(id):
		return load(SCENES[id])
	return Profiles.pack_texture(id)


# Each supplied GLB contains a single centered, unrotated mesh; procedural fallbacks
# for Outlander and Orbit match the 0.55 m height and centered silhouette so every
# backpack rotates smoothly in 3D in both the editor preview and arena drops!
static func build(id: String) -> Node3D:
	if id == "orbit":
		return _build_orbit_3d()
	if id == "outlander" or not SCENES.has(id):
		return _build_outlander_3d()
	var source := resource_for(id)
	var scene := source as PackedScene
	var model := scene.instantiate() as Node3D
	var mesh: MeshInstance3D
	if model is MeshInstance3D:
		mesh = model
	else:
		mesh = model.find_children("*", "MeshInstance3D", true, false)[0]
	var size := mesh.get_aabb().size
	var scale_factor := (0.65 if id == "bacta" else 0.55) / size.y
	if id == "health":
		scale_factor = 0.45 / size.x
	if id == "thermal":
		scale_factor = 0.62 / size.x
	model.scale = Vector3.ONE * scale_factor
	return model


static func _make_mat(col: Color, rough: float = 0.65, metal: float = 0.15, tex: Texture2D = null, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = false
		m.uv1_scale = Vector3(2.4, 2.4, 2.4)
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m


static func _add_mesh(parent: Node3D, m: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = sc
	parent.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl(r_top: float, r_bot: float, h: float, segs: int = 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	return c


static func _sphere(r: float, segs: int = 20, rings: int = 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = rings
	return s


static func _build_outlander_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "OutlanderPack3D"
	var grain: Texture2D = preload("res://assets/materials/oasis/ochre_sandstone_albedo.jpg")
	var dark_canvas := _make_mat(Color(0.24, 0.21, 0.19), 0.86, 0.06, grain)
	var tan_leather := _make_mat(Color(0.68, 0.36, 0.17), 0.60, 0.08, grain)
	var trim_leather := _make_mat(Color(0.44, 0.24, 0.12), 0.70, 0.08, grain)
	var brass := _make_mat(Color(0.76, 0.56, 0.22), 0.36, 0.82)
	var steel := _make_mat(Color(0.32, 0.34, 0.36), 0.42, 0.78)
	var glow_green := _make_mat(Color(0.18, 0.96, 0.34), 0.20, 0.10, null, 2.8)

	# Main canvas rucksack body + rounded bottom & top roll (~0.52m tall total)
	_add_mesh(root, _box(Vector3(0.38, 0.38, 0.24)), dark_canvas, Vector3(0.0, -0.04, 0.0))
	_add_mesh(root, _cyl(0.12, 0.12, 0.37, 16), dark_canvas, Vector3(0.0, 0.15, 0.0), Vector3(0.0, 0.0, 90.0))
	_add_mesh(root, _box(Vector3(0.39, 0.05, 0.25)), trim_leather, Vector3(0.0, -0.225, 0.0))

	# Warm saddle-leather top flap curving over the front
	_add_mesh(root, _cyl(0.132, 0.132, 0.388, 16), tan_leather, Vector3(0.0, 0.155, 0.006), Vector3(0.0, 0.0, 90.0))
	_add_mesh(root, _box(Vector3(0.386, 0.15, 0.036)), tan_leather, Vector3(0.0, 0.09, 0.118), Vector3(-6.0, 0.0, 0.0))

	# Front lower pouch + glowing green hexagonal clasp
	_add_mesh(root, _box(Vector3(0.28, 0.19, 0.05)), dark_canvas, Vector3(0.0, -0.10, 0.13))
	_add_mesh(root, _cyl(0.052, 0.058, 0.046, 6), steel, Vector3(0.0, 0.015, 0.145), Vector3(90.0, 30.0, 0.0))
	_add_mesh(root, _box(Vector3(0.050, 0.016, 0.014)), glow_green, Vector3(0.0, 0.012, 0.168))

	# Twin ribbed brass vertical straps + buckles wrapping front-to-top
	for sx in [-0.115, 0.115]:
		_add_mesh(root, _box(Vector3(0.044, 0.44, 0.024)), brass, Vector3(sx, -0.02, 0.132))
		_add_mesh(root, _box(Vector3(0.044, 0.22, 0.022)), brass, Vector3(sx, 0.275, 0.01), Vector3(10.0, 0.0, 0.0))
		_add_mesh(root, _box(Vector3(0.060, 0.052, 0.032)), brass, Vector3(sx, -0.02, 0.138))
		_add_mesh(root, _box(Vector3(0.034, 0.028, 0.036)), dark_canvas, Vector3(sx, -0.02, 0.139))

	# Side utility pouches (left & right) with flaps and brass buttons
	for side in [-1.0, 1.0]:
		var px: float = side * 0.215
		_add_mesh(root, _box(Vector3(0.065, 0.19, 0.14)), dark_canvas, Vector3(px, -0.08, 0.0))
		_add_mesh(root, _box(Vector3(0.072, 0.065, 0.148)), trim_leather, Vector3(px, -0.005, 0.0))
		_add_mesh(root, _sphere(0.014, 10, 6), brass, Vector3(px + side * 0.036, -0.02, 0.0))

	# Top carry handle & rear padded shoulder harnesses so the back looks great while spinning!
	_add_mesh(root, _box(Vector3(0.14, 0.026, 0.036)), dark_canvas, Vector3(0.0, 0.285, -0.02))
	for sx in [-0.10, 0.10]:
		_add_mesh(root, _box(Vector3(0.056, 0.36, 0.034)), trim_leather, Vector3(sx, -0.02, -0.135), Vector3(6.0, 0.0, 0.0))
	return root


static func _build_orbit_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "OrbitPack3D"
	var metal_tex: Texture2D = preload("res://assets/materials/chasm/blast_door_albedo.jpg")
	var hull_ivory := _make_mat(Color(0.84, 0.80, 0.74), 0.46, 0.34, metal_tex)
	var hull_orange := _make_mat(Color(0.84, 0.38, 0.10), 0.44, 0.28, metal_tex)
	var dark_steel := _make_mat(Color(0.24, 0.26, 0.29), 0.42, 0.76)
	var lens_dark := _make_mat(Color(0.05, 0.12, 0.24), 0.12, 0.85)
	var cyan_glow := _make_mat(Color(0.14, 0.78, 1.0), 0.15, 0.10, null, 3.0)

	# Spherical droid-core body + orange hazard armor bands
	_add_mesh(root, _sphere(0.22, 24, 16), hull_ivory, Vector3.ZERO)
	_add_mesh(root, _cyl(0.224, 0.224, 0.075, 24), hull_orange, Vector3.ZERO, Vector3(0.0, 0.0, 22.0))
	_add_mesh(root, _box(Vector3(0.20, 0.055, 0.18)), hull_orange, Vector3(0.0, 0.215, 0.01))
	_add_mesh(root, _box(Vector3(0.11, 0.022, 0.04)), cyan_glow, Vector3(0.0, 0.232, 0.075))

	# Front optical photoreceptor eye
	_add_mesh(root, _cyl(0.115, 0.125, 0.055, 20), dark_steel, Vector3(0.0, -0.01, 0.195), Vector3(90.0, 0.0, 0.0))
	_add_mesh(root, _sphere(0.092, 18, 12), lens_dark, Vector3(0.0, -0.01, 0.185))
	_add_mesh(root, _sphere(0.052, 14, 10), cyan_glow, Vector3(0.0, -0.01, 0.222))

	# Side gyro pods with glowing cyan arc slits
	for side in [-1.0, 1.0]:
		var gx: float = side * 0.225
		_add_mesh(root, _cyl(0.082, 0.072, 0.065, 16), dark_steel, Vector3(gx, -0.04, 0.0), Vector3(0.0, 0.0, 90.0))
		_add_mesh(root, _cyl(0.065, 0.065, 0.072, 16), hull_orange, Vector3(gx + side * 0.01, -0.04, 0.0), Vector3(0.0, 0.0, 90.0))
		_add_mesh(root, _cyl(0.048, 0.048, 0.078, 14), cyan_glow, Vector3(gx + side * 0.012, -0.04, 0.0), Vector3(0.0, 0.0, 90.0))

	# Top right telemetry antenna with cyan tip + rear harness mount
	_add_mesh(root, _cyl(0.010, 0.014, 0.15, 10), dark_steel, Vector3(0.145, 0.24, -0.02), Vector3(0.0, 0.0, -10.0))
	_add_mesh(root, _cyl(0.015, 0.015, 0.032, 10), cyan_glow, Vector3(0.158, 0.315, -0.02), Vector3(0.0, 0.0, -10.0))
	_add_mesh(root, _box(Vector3(0.18, 0.20, 0.06)), dark_steel, Vector3(0.0, 0.0, -0.205))
	return root


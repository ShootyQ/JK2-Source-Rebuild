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


# Each supplied GLB contains a single centered, unrotated mesh. Use its bounds
# so the editor and world use the same silhouette regardless of export units.
static func build(id: String) -> Node3D:
	var source := resource_for(id)
	if source is Texture2D:
		var art := Sprite3D.new()
		art.texture = source
		art.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		art.pixel_size = 0.60 / art.texture.get_height()
		art.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		return art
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

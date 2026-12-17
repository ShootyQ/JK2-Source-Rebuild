extends RefCounted

# Matched to KY / KYMP sound classes. Pairs are left then right.
const STEPS := {
	"hard": ["kwalk01.wav", "kwalk02.wav", "kylerun01.wav", "kylerun02.wav"],
	"metal": ["walkmetaldry01.wav", "walkmetaldry02.wav", "runmetaldry01.wav", "runmetaldry02.wav"],
	"earth": ["walkdirt01.wav", "walkdirt02.wav", "rundirt01.wav", "rundirt02.wav"],
	"water": ["fswtr2l.wav", "fswtr2r.wav", "fswtr2l.wav", "fswtr2r.wav"],
	"swim": ["stroke1.wav", "stroke2.wav"],
}
const JUMPS := {"hard":"jumpbasic01.wav", "metal":"jumpmetaldry01.wav", "earth":"jumpdirt01.wav", "water":"fswtr2r.wav"}
const LANDINGS := {"hard":"landbasic01.wav", "metal":"landmetaldry01.wav", "earth":"landdirt01.wav", "water":"fswtr2l.wav"}


static func material_kind(label: String) -> String:
	var lower := label.to_lower()
	for tag in ["met", "deck", "stud", "grt", "gril", "grate", "catwalk", "bridg", "rust", "mach", "haz", "pipe", "door", "trim", "steel"]:
		if lower.contains(tag):
			return "metal"
	for tag in ["sand", "gnd", "dirt", "earth", "mud", "soil", "grass"]:
		if lower.contains(tag):
			return "earth"
	return "hard"


static func floor_kind(pawn: CharacterBody3D, wet: bool) -> String:
	if wet:
		return "water"
	# Query only on a footfall, jump or landing. Converted maps share one
	# trimesh collider, whose face indices follow the mesh surface order.
	var origin := pawn.global_position
	var query := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.35,
			origin + Vector3.DOWN * 0.65, pawn.collision_mask, [pawn.get_rid()])
	var hit := pawn.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return "hard"
	var body: Node = hit.collider
	var model := body.get_parent() as MeshInstance3D
	var face: int = hit.face_index
	if model and model.mesh is ArrayMesh and face >= 0:
		var mesh := model.mesh as ArrayMesh
		for i in mesh.get_surface_count():
			var count := mesh.surface_get_array_index_len(i)
			if count <= 0:
				count = mesh.surface_get_array_len(i)
			if face * 3 < count:
				return material_kind(mesh.surface_get_name(i))
			face -= int(count / 3.0)
	return material_kind(str(body.name) + "/" + str(body.get_parent().name))

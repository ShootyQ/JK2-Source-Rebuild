extends Node3D

const Audio := preload("res://scripts/audio/arena_audio.gd")
const Settings := preload("res://scripts/settings/user_settings.gd")
const LIVE := 0.28
const DAMAGE := 35.0
const PERIOD := 1.0
var panel := Node3D.new()
var arcs := preload("res://scripts/maps/ramp_arcs.gd").new()
var marker := Label3D.new()
var status := Label3D.new()
var indicator := StandardMaterial3D.new()
var powered := false
var remaining := 0.0
var next_pulse := 0.0
var lockout := 0.0
var hit := {}
var binding := ""


func _plate(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = material
	part.position = pos
	parent.add_child(part)


func setup(entry: Array) -> void:
	Settings.ensure_loaded()
	add_child(arcs)
	arcs.setup(entry[3])
	add_child(panel)
	panel.position = entry[1]
	panel.basis = Basis.looking_at(-entry[2],Vector3.UP)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.19,0.24,0.29)
	steel.emission_enabled = true
	steel.emission = Color(0.045,0.065,0.085)
	steel.metallic = 0.65
	steel.roughness = 0.37
	indicator.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_plate(panel,Vector3(0,-0.91,0),Vector3(0.27,1.18,0.24),steel)
	_plate(panel,Vector3(0,-1.32,0),Vector3(0.53,0.26,0.48),steel)
	for i in 3:
		_plate(panel,Vector3(0,-0.57-i*0.09,0),Vector3(0.28,0.035,0.25),indicator)
	_plate(panel,Vector3(0,0.43,0),Vector3(0.74,0.05,0.14),indicator)
	_plate(panel,Vector3.ZERO,Vector3(0.78,0.86,0.11),steel)
	for side in [-1,1]:
		_plate(panel,Vector3(side*0.34,0,0.061),Vector3(0.028,0.72,0.02),indicator)
	for i in 3:
		_plate(panel,Vector3((i-1)*0.16,0.23,0.065),Vector3(0.12,0.075,0.02),indicator)
	for i in 6:
		var socket := Node3D.new()
		add_child(socket)
		socket.position = arcs.ends[i]
		socket.basis = Basis.looking_at(socket.position-arcs.ends[i^1],Vector3.UP)
		_plate(socket,Vector3.ZERO,Vector3(0.22,0.72,0.09),steel)
		_plate(socket,Vector3(0,0,0.06),Vector3(0.075,0.54,0.04),indicator)
	status.pixel_size = 0.00155
	status.font_size = 52
	status.position = Vector3(0,-0.06,0.08)
	panel.add_child(status)
	marker.position = Vector3.UP*0.69
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.pixel_size = 0.0022
	marker.font_size = 56
	marker.outline_size = 14
	marker.visibility_range_end = 14.0
	panel.add_child(marker)
	apply(false,0,false)


func apply(on: bool, duration: float, sound: bool) -> void:
	if sound and powered != on:
		Audio.at(self,panel.global_position,"lvrclik1.wav" if on else "lvrclik2.wav",-4)
	powered = on
	remaining = duration if on else 0.0
	hit.clear()
	indicator.albedo_color = Color(0.18,0.85,1) if on else Color(1,0.49,0.06)
	status.modulate = indicator.albedo_color
	_label()
	arcs.display(remaining)
	if sound and powered:
		Audio.at(self,arcs.to_global(arcs.lights[1].position),"forcelitning02.wav",-7)


func _label() -> void:
	binding = Settings.binding_label("use_grid")
	marker.modulate = indicator.albedo_color
	marker.text = "[%s] %s GRID" % [binding,"DISARM" if powered else "ARM"]
	status.text = "RAMP GRID\n%s\n[%s] %s" % ["LIVE" if powered else "OFF",binding,"DISARM" if powered else "ARM"]


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventKey and binding != Settings.binding_label("use_grid"):
		_label()
	if event.is_action_pressed("use_grid"):
		request.rpc_id(1)


@rpc("any_peer","call_local","reliable")
func request() -> void:
	if not multiplayer.is_server() or lockout > 0:
		return
	var sender := multiplayer.get_remote_sender_id()
	for pawn in get_tree().get_nodes_in_group("players"):
		if pawn.multiplayer != multiplayer or pawn.get_multiplayer_authority() != sender or pawn.is_dead:
			continue
		var eye: Vector3 = pawn.head.global_position
		var target := panel.global_position
		if eye.distance_to(target) > 3.2:
			return
		var query := PhysicsRayQueryParameters3D.create(eye,target,0xffffffff,[pawn.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return
		lockout = 0.4
		_pulse(not powered)
		return


func _pulse(on: bool) -> void:
	next_pulse = PERIOD
	apply(on,LIVE,true)
	for peer in get_parent()._peers:
		_show_pulse.rpc_id(peer,on)


@rpc("authority","call_remote","reliable")
func _show_pulse(on: bool) -> void:
	apply(on,LIVE,true)


func _physics_process(delta: float) -> void:
	lockout = maxf(0,lockout-delta)
	if not powered:
		return
	if multiplayer.is_server():
		next_pulse -= delta
		if next_pulse <= 0.000001:
			_pulse(true)
	if remaining <= 0:
		return
	if multiplayer.is_server():
		for pawn in get_tree().get_nodes_in_group("players"):
			if pawn.multiplayer != multiplayer or pawn.is_dead or hit.has(pawn):
				continue
			var foot := to_local(pawn.global_position)
			for i in range(0,6,2):
				var point := Geometry3D.get_closest_point_to_segment(foot,arcs.ends[i],arcs.ends[i+1])
				var height := point.y-foot.y
				point.y = foot.y
				if height >= -0.13 and height <= 1.93 and point.distance_squared_to(foot) <= 0.36:
					hit[pawn] = true
					pawn.take_damage(DAMAGE,0,"Ramp Grid")
					break
	remaining = maxf(0,remaining-delta)
	arcs.display(remaining)

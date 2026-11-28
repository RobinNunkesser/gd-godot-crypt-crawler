class_name DioramaView3D
extends Node3D

## Top-Down-3D-Diorama-Ansicht für Crypt Crawler (ClanBomber-inspirierte sanfte Modernisierung)
## unter Verwendung von Kenney Modular Dungeon Kit & Blocky Characters (CC0).

const WORLD_SCALE := 1.0 / 32.0

const SCENE_WALL := preload("res://assets/kenney_3d/template-wall.glb")
const SCENE_GATE_LOCKED := preload("res://assets/kenney_3d/gate-door.glb")
const SCENE_GATE_SHUTTER := preload("res://assets/kenney_3d/gate-metal-bars.glb")
const SCENE_GATE_OPEN := preload("res://assets/kenney_3d/gate.glb")
const SCENE_HERO := preload("res://assets/kenney_3d/character-a.glb")

var _world_3d: Node3D
var _camera: Camera3D
var _hero_node: Node3D
var _hero_anim: AnimationPlayer
var _player_ref: Node2D
var _is_zelda_mode: bool = true
var _target_cam_center: Vector3 = Vector3.ZERO

var _door_entries: Array[Dictionary] = [] # {"node2d": Node2D, "node3d": Node3D}
var _key_entries: Array[Dictionary] = []
var _goal_entry: Dictionary = {}
var _spin_time: float = 0.0

func _ready() -> void:
	_setup_lighting()
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.near = 0.2
	_camera.far = 200.0
	_camera.rotation_degrees = Vector3(-63.0, 0.0, 0.0)
	_camera.current = true
	add_child(_camera)

	_world_3d = Node3D.new()
	_world_3d.name = "DioramaWorld"
	add_child(_world_3d)

func _setup_lighting() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.07, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.90)
	env.ambient_light_energy = 0.95

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, 28.0, 0.0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	add_child(sun)

func _to_3d(pos2d: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(pos2d.x * WORLD_SCALE, y, pos2d.y * WORLD_SCALE)

func rebuild_dungeon(graph: DungeonGraph, is_zelda: bool, room_w: float, room_h: float, room_spacing: float, player_node: Node2D, door_nodes: Array, key_nodes: Array, goal_node: Node2D, start_center_2d: Vector2) -> void:
	_is_zelda_mode = is_zelda
	_player_ref = player_node
	_door_entries.clear()
	_key_entries.clear()
	_goal_entry.clear()
	_hero_node = null

	if _world_3d == null:
		return

	for ch in _world_3d.get_children():
		ch.queue_free()

	if graph == null:
		return

	# 1. Räume & Wände bauen
	for r_id: String in graph.rooms.keys():
		var r: DungeonGraph.DungeonRoom = graph.rooms[r_id]
		var rect_2d: Rect2
		if is_zelda:
			var origin := Vector2(r.grid_pos.x * (room_w + room_spacing), r.grid_pos.y * (room_h + room_spacing))
			rect_2d = Rect2(origin, Vector2(room_w, room_h))
		else:
			rect_2d = Rect2(Vector2(r.rect.position) * 32.0, Vector2(r.rect.size) * 32.0)

		var dirs: Array = []
		if is_zelda:
			for door in graph.get_doors_from(r_id):
				var target := graph.get_room(door.to_room)
				if target:
					dirs.append(target.grid_pos - r.grid_pos)

		_build_room_3d(rect_2d, r.room_type, dirs)

	# 2. Türen
	for d_ref in door_nodes:
		if not is_instance_valid(d_ref):
			continue
		var d2d := d_ref as Node2D
		var vis: Node = d2d.get_node_or_null("DoorVisual")
		var locked := bool(vis.get("is_locked")) if vis else false
		var dtype := int(vis.get("door_type")) if vis else 0
		var is_vert := bool(vis.get("is_vertical")) if vis else true

		var d_scene := SCENE_GATE_OPEN
		if locked:
			d_scene = SCENE_GATE_LOCKED
		elif dtype == DungeonGraph.DoorType.SHUTTER:
			d_scene = SCENE_GATE_SHUTTER
		var inst := d_scene.instantiate() as Node3D
		if inst:
			inst.position = _to_3d(d2d.position, 0.0)
			inst.scale = Vector3(0.42, 0.42, 0.42)
			if not is_vert:
				inst.rotation_degrees.y = 90.0
			_world_3d.add_child(inst)
			_door_entries.append({"node2d": d2d, "vis": vis, "node3d": inst, "was_locked": locked})

	# 3. Schlüssel
	for k_ref in key_nodes:
		if not is_instance_valid(k_ref):
			continue
		var k2d := k_ref as Node2D
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.45, 0.45, 0.45)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.85, 0.15)
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.72, 0.05)
		mat.emission_energy_multiplier = 0.65
		bm.material = mat
		mi.mesh = bm
		mi.position = _to_3d(k2d.position, 0.55)
		_world_3d.add_child(mi)
		_key_entries.append({"node2d": k2d, "node3d": mi})

	# 4. Ziel (Triforce-Kristall)
	if is_instance_valid(goal_node):
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.9, 0.9, 0.5)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.90, 0.22)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.82, 0.12)
		mat.emission_energy_multiplier = 0.85
		pm.material = mat
		mi.mesh = pm
		mi.position = _to_3d(goal_node.position, 0.75)
		_world_3d.add_child(mi)
		_goal_entry = {"node2d": goal_node, "node3d": mi}

	# 5. 3D-Held (Kenney Blocky Character)
	_hero_node = SCENE_HERO.instantiate() as Node3D
	_hero_anim = null
	if _hero_node:
		_hero_node.scale = Vector3(0.45, 0.45, 0.45)
		if is_instance_valid(_player_ref):
			_hero_node.position = _to_3d(_player_ref.global_position, 0.0)
		_world_3d.add_child(_hero_node)
		_hero_anim = _hero_node.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _hero_anim:
			for anim_name in ["idle", "walk", "sprint"]:
				if _hero_anim.has_animation(anim_name):
					_hero_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
			if _hero_anim.has_animation("idle"):
				_hero_anim.play("idle")

	focus_room_center(start_center_2d, true)

func focus_room_center(center_2d: Vector2, instant: bool = false) -> void:
	_target_cam_center = _to_3d(center_2d, 0.0)
	if instant and _camera:
		_camera.position = _target_cam_center + Vector3(0.0, 12.2, 6.2)

func _build_room_3d(rect_2d: Rect2, r_type: int, door_dirs: Array) -> void:
	var c := _to_3d(rect_2d.get_center(), -0.15)
	var sz := rect_2d.size * WORLD_SCALE

	var floor_mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(sz.x, 0.3, sz.y)
	var mat := StandardMaterial3D.new()
	var col := Color(0.28, 0.31, 0.38)
	if r_type == DungeonGraph.RoomType.START:
		col = Color(0.24, 0.36, 0.30)
	elif r_type == DungeonGraph.RoomType.KEY:
		col = Color(0.40, 0.36, 0.22)
	elif r_type == DungeonGraph.RoomType.BOSS:
		col = Color(0.42, 0.22, 0.26)
	elif r_type == DungeonGraph.RoomType.GOAL:
		col = Color(0.45, 0.40, 0.18)
	mat.albedo_color = col
	mat.roughness = 0.85
	box.material = mat
	floor_mi.mesh = box
	floor_mi.position = c
	_world_3d.add_child(floor_mi)

	# 3D-Wände (sanfte Blöcke mit Durchgängen)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.44, 0.48, 0.56)
	wall_mat.roughness = 0.78
	var wall_h := 0.95
	var wt := 0.38
	var door_gap := 2.0

	var p0 := Vector2(rect_2d.position.x, rect_2d.position.y) * WORLD_SCALE
	var p1 := Vector2(rect_2d.position.x + rect_2d.size.x, rect_2d.position.y + rect_2d.size.y) * WORLD_SCALE
	var cx := (p0.x + p1.x) * 0.5
	var cz := (p0.y + p1.y) * 0.5

	_add_wall_edge(Vector2(p0.x, p0.y), Vector2(p1.x, p0.y), true, door_dirs.has(Vector2i(0, -1)), cx, door_gap, wt, wall_h, wall_mat)
	_add_wall_edge(Vector2(p0.x, p1.y), Vector2(p1.x, p1.y), true, door_dirs.has(Vector2i(0, 1)), cx, door_gap, wt, wall_h, wall_mat)
	_add_wall_edge(Vector2(p0.x, p0.y), Vector2(p0.x, p1.y), false, door_dirs.has(Vector2i(-1, 0)), cz, door_gap, wt, wall_h, wall_mat)
	_add_wall_edge(Vector2(p1.x, p0.y), Vector2(p1.x, p1.y), false, door_dirs.has(Vector2i(1, 0)), cz, door_gap, wt, wall_h, wall_mat)

func _add_wall_edge(a: Vector2, b: Vector2, horiz: bool, has_door: bool, mid: float, gap: float, wt: float, wh: float, mat: StandardMaterial3D) -> void:
	var segs: Array[Vector2] = []
	if horiz:
		if has_door:
			segs.append(Vector2(a.x, mid - gap * 0.5))
			segs.append(Vector2(mid + gap * 0.5, b.x))
		else:
			segs.append(Vector2(a.x, b.x))
		for s in segs:
			var len_x := s.y - s.x
			if len_x <= 0.05:
				continue
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(len_x, wh, wt)
			bm.material = mat
			mi.mesh = bm
			mi.position = Vector3((s.x + s.y) * 0.5, wh * 0.5, a.y)
			_world_3d.add_child(mi)
	else:
		if has_door:
			segs.append(Vector2(a.y, mid - gap * 0.5))
			segs.append(Vector2(mid + gap * 0.5, b.y))
		else:
			segs.append(Vector2(a.y, b.y))
		for s in segs:
			var len_z := s.y - s.x
			if len_z <= 0.05:
				continue
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(wt, wh, len_z)
			bm.material = mat
			mi.mesh = bm
			mi.position = Vector3(a.x, wh * 0.5, (s.x + s.y) * 0.5)
			_world_3d.add_child(mi)

func _process(delta: float) -> void:
	_spin_time += delta

	if _hero_node and is_instance_valid(_player_ref):
		_hero_node.position = _to_3d(_player_ref.global_position, 0.0)
		var fdir: Vector2 = _player_ref.get("facing_direction")
		if fdir.length_squared() > 0.01:
			var target_yaw := atan2(fdir.x, fdir.y)
			_hero_node.rotation.y = lerp_angle(_hero_node.rotation.y, target_yaw, clampf(delta * 14.0, 0.0, 1.0))
		if _hero_anim:
			var vel: Vector2 = _player_ref.get("velocity") if _player_ref.get("velocity") != null else Vector2.ZERO
			var wanted := "walk" if vel.length() > 15.0 else "idle"
			if _hero_anim.has_animation(wanted) and _hero_anim.current_animation != wanted:
				_hero_anim.play(wanted, 0.12)

	for entry in _door_entries:
		var n2d_ref = entry["node2d"]
		var n3d: Node3D = entry["node3d"]
		if not is_instance_valid(n2d_ref):
			n3d.visible = false
		else:
			var n2d := n2d_ref as Node2D
			var vis_ref = entry.get("vis")
			if bool(entry.get("was_locked", false)) and is_instance_valid(vis_ref) and not bool(vis_ref.get("is_locked")):
				entry["was_locked"] = false
				var open_inst := SCENE_GATE_OPEN.instantiate() as Node3D
				if open_inst:
					open_inst.position = n3d.position
					open_inst.scale = n3d.scale
					open_inst.rotation = n3d.rotation
					_world_3d.add_child(open_inst)
					n3d.queue_free()
					entry["node3d"] = open_inst
					n3d = open_inst
			n3d.visible = n2d.visible

	for entry in _key_entries:
		var k_ref = entry["node2d"]
		var k3d: Node3D = entry["node3d"]
		if not is_instance_valid(k_ref):
			k3d.visible = false
		else:
			k3d.rotation.y = _spin_time * 2.4
			k3d.position.y = 0.55 + sin(_spin_time * 3.0) * 0.1

	if not _goal_entry.is_empty():
		var g_ref = _goal_entry["node2d"]
		var g3d: Node3D = _goal_entry["node3d"]
		if is_instance_valid(g_ref) and is_instance_valid(g3d):
			g3d.rotation.y = _spin_time * 1.6
			g3d.position.y = 0.75 + sin(_spin_time * 2.5) * 0.12

	if _camera:
		var desired_center := _target_cam_center
		if not _is_zelda_mode and is_instance_valid(_player_ref):
			desired_center = _to_3d(_player_ref.global_position, 0.0)
		var desired_pos := desired_center + Vector3(0.0, 12.2, 6.2)
		_camera.position = _camera.position.lerp(desired_pos, clampf(delta * 9.0, 0.0, 1.0))

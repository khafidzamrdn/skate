class_name SkateparkMap
extends Node3D

## Runtime builder for the modular skatepark.
##
## The Bowlpark and Warehouse GLB zones come from
## 3deric/godot-skateboarding-game (MIT). Their `_Col_*` meshes are converted
## into static trimesh colliders at runtime and their `_Rail_*` meshes become
## thin visual rails. The surrounding plaza, boundary wall, and warm-up features
## are generated here so the layout can be tweaked from one place.

const CONCRETE: StandardMaterial3D = preload("res://materials/concrete_floor.tres")
const RAIL_METAL: StandardMaterial3D = preload("res://materials/truck_metal.tres")

const PLAZA_HALF_EXTENTS := Vector2(65.0, 50.0)
const PLAZA_TOP_Y := -0.005
const SLAB_THICKNESS := 0.4
const WALL_HEIGHT := 0.9
const WALL_THICKNESS := 0.5
const HOLE_OVERLAP := 0.25
const RAIL_INTERVAL := 0.25
const RAIL_SIZE := 0.055
const BANK_THICKNESS := 0.18
const BANK_PITCH := 9.0

@export var build_plaza := true
@export var build_colliders := true
@export var build_rails := true
@export var build_features := true
## The Warehouse shell is closed. Removing its outer wall turns the building
## into an open street section that connects to the plaza.
@export var strip_outer_shell := true

var collider_count := 0
var rail_count := 0

var _spawn_point: Marker3D


func _ready() -> void:
	_spawn_point = get_node_or_null("SpawnPoint") as Marker3D
	if _spawn_point != null:
		_spawn_point.add_to_group("board_spawn", true)

	for child in get_children():
		if child is Node3D and child.name.ends_with("Zone"):
			_build_zone(child as Node3D)

	if build_plaza:
		_build_plaza()
	if build_features:
		_build_features()


## World transform of the map spawn marker, used by the skateboard on reset.
func get_spawn_transform() -> Transform3D:
	if _spawn_point != null:
		return _spawn_point.global_transform
	return global_transform


func has_zone(zone_name: String) -> bool:
	return get_node_or_null(zone_name) != null


func _build_zone(zone: Node3D) -> void:
	var is_street := zone.name.begins_with("Street")
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(zone, meshes)

	for mesh_instance in meshes:
		var node_name := String(mesh_instance.name)
		if is_street and strip_outer_shell and node_name.begins_with("WarehouseWallA"):
			mesh_instance.visible = false
			continue
		if "_Col_" in node_name:
			mesh_instance.visible = false
			if build_colliders:
				_add_trimesh_collider(zone, mesh_instance)
		elif "_Rail_" in node_name:
			mesh_instance.visible = false
			if build_rails:
				_add_rail(zone, mesh_instance)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, out)


func _add_trimesh_collider(zone: Node3D, mesh_instance: MeshInstance3D) -> void:
	if mesh_instance.mesh == null:
		return
	var shape := mesh_instance.mesh.create_trimesh_shape()
	if shape == null:
		return
	var body := StaticBody3D.new()
	body.name = "%s_Body" % mesh_instance.name
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = mesh_instance.transform
	var surface_group := _collider_surface_group(String(mesh_instance.name))
	if not surface_group.is_empty():
		body.add_to_group(surface_group, true)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = shape
	body.add_child(collision)
	zone.add_child(body)
	collider_count += 1


## The imported collider meshes are named `_Col_Floor`, `_Col_Wall`, or
## `_Col_Pipe`. The skater controller uses these groups to tell floors, walls,
## and transition pipes apart when it probes for surfaces.
func _collider_surface_group(node_name: String) -> String:
	if "_Col_Wall" in node_name:
		return "wall"
	if "_Col_Pipe" in node_name:
		return "pipe"
	if "_Col_Floor" in node_name:
		return "floor"
	return ""


func _add_rail(zone: Node3D, mesh_instance: MeshInstance3D) -> void:
	if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
		return
	var arrays := mesh_instance.mesh.surface_get_arrays(0)
	if arrays.is_empty():
		return
	var source: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var points := _clean_polyline(source)
	if points.size() < 2:
		return

	var closed := points[0].distance_to(points[points.size() - 1]) < 0.03
	if closed:
		points.remove_at(points.size() - 1)

	var path := Path3D.new()
	path.name = "%s_Path" % mesh_instance.name
	var curve := Curve3D.new()
	for point in points:
		curve.add_point(point)
	curve.closed = closed
	path.curve = curve
	zone.add_child(path)

	var rail := CSGPolygon3D.new()
	rail.name = "%s_CSG" % mesh_instance.name
	rail.mode = CSGPolygon3D.MODE_PATH
	rail.path_interval = RAIL_INTERVAL
	rail.polygon = PackedVector2Array(
		[
			Vector2(-RAIL_SIZE * 0.5, -RAIL_SIZE * 0.5),
			Vector2(-RAIL_SIZE * 0.5, RAIL_SIZE * 0.5),
			Vector2(RAIL_SIZE * 0.5, RAIL_SIZE * 0.5),
			Vector2(RAIL_SIZE * 0.5, -RAIL_SIZE * 0.5),
		]
	)
	# The skater controller detects grind rails through its layer-8 Area3D and
	# the `rampRail` group. The rail itself stays on layer 8 only, so the skater
	# and the camera pass through it until a grind actually starts.
	rail.use_collision = true
	rail.collision_layer = 8
	rail.collision_mask = 0
	rail.add_to_group("rampRail", true)
	rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rail.material = RAIL_METAL
	path.add_child(rail)
	rail.path_node = rail.get_path_to(path)
	rail_count += 1


func _clean_polyline(source: PackedVector3Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for point in source:
		if points.is_empty() or points[points.size() - 1].distance_to(point) > 0.001:
			points.append(point)
	return points


func _build_plaza() -> void:
	var plaza := Node3D.new()
	plaza.name = "Plaza"
	add_child(plaza)

	var half := PLAZA_HALF_EXTENTS
	var bounds := Rect2(-half.x, -half.y, half.x * 2.0, half.y * 2.0)
	var hole := _bowl_ground_rect().grow(-HOLE_OVERLAP)
	if hole.size.x <= 0.0 or hole.size.y <= 0.0 or not bounds.encloses(hole):
		hole = Rect2()

	var west := Rect2(
		bounds.position.x, bounds.position.y, hole.position.x - bounds.position.x, bounds.size.y
	)
	var east := Rect2(hole.end.x, bounds.position.y, bounds.end.x - hole.end.x, bounds.size.y)
	var south := Rect2(
		hole.position.x, bounds.position.y, hole.size.x, hole.position.y - bounds.position.y
	)
	var north := Rect2(hole.position.x, hole.end.y, hole.size.x, bounds.end.y - hole.end.y)

	_add_slab(plaza, "West", west)
	_add_slab(plaza, "East", east)
	_add_slab(plaza, "South", south)
	_add_slab(plaza, "North", north)
	_add_boundary(plaza, bounds)


func _bowl_ground_rect() -> Rect2:
	var ground := get_node_or_null("BowlparkZone/BowlparkGround_Col_Floor") as MeshInstance3D
	if ground == null:
		return Rect2()
	var aabb := ground.get_aabb()
	var base := ground.global_transform
	var min_corner := base * aabb.position
	var max_corner := base * (aabb.position + aabb.size)
	var min_x := minf(min_corner.x, max_corner.x)
	var max_x := maxf(min_corner.x, max_corner.x)
	var min_z := minf(min_corner.z, max_corner.z)
	var max_z := maxf(min_corner.z, max_corner.z)
	return Rect2(min_x, min_z, max_x - min_x, max_z - min_z)


func _add_slab(parent: Node3D, slab_name: String, rect: Rect2) -> void:
	if rect.size.x <= 0.01 or rect.size.y <= 0.01:
		return
	var center := Vector3(
		rect.position.x + rect.size.x * 0.5,
		PLAZA_TOP_Y - SLAB_THICKNESS * 0.5,
		rect.position.y + rect.size.y * 0.5
	)
	var size := Vector3(rect.size.x, SLAB_THICKNESS, rect.size.y)
	_add_box(parent, "%sSlab" % slab_name, center, size, Vector3.ZERO)


func _add_boundary(parent: Node3D, bounds: Rect2) -> void:
	var center_y := PLAZA_TOP_Y + WALL_HEIGHT * 0.5
	var x_size := bounds.size.x + WALL_THICKNESS * 2.0
	var z_size := bounds.size.y + WALL_THICKNESS * 2.0
	var offset := WALL_THICKNESS * 0.5
	_add_box(
		parent,
		"NorthWall",
		Vector3(0.0, center_y, bounds.position.y - offset),
		Vector3(x_size, WALL_HEIGHT, WALL_THICKNESS),
		Vector3.ZERO,
		"wall"
	)
	_add_box(
		parent,
		"SouthWall",
		Vector3(0.0, center_y, bounds.position.y + bounds.size.y + offset),
		Vector3(x_size, WALL_HEIGHT, WALL_THICKNESS),
		Vector3.ZERO,
		"wall"
	)
	_add_box(
		parent,
		"WestWall",
		Vector3(bounds.position.x - offset, center_y, 0.0),
		Vector3(WALL_THICKNESS, WALL_HEIGHT, z_size),
		Vector3.ZERO,
		"wall"
	)
	_add_box(
		parent,
		"EastWall",
		Vector3(bounds.position.x + bounds.size.x + offset, center_y, 0.0),
		Vector3(WALL_THICKNESS, WALL_HEIGHT, z_size),
		Vector3.ZERO,
		"wall"
	)


func _build_features() -> void:
	var features := Node3D.new()
	features.name = "Features"
	add_child(features)
	_add_pad(features, "WarmUpPad", Vector3(3.0, 0.0, 12.0), Vector3(6.0, 0.6, 3.0))
	_add_pad(features, "EastPad", Vector3(30.0, 0.0, -40.0), Vector3(6.0, 0.6, 4.0))
	_add_pad(features, "NorthPad", Vector3(-30.0, 0.0, 40.0), Vector3(8.0, 0.7, 4.0))
	_add_bank(features, "SouthBank", Vector3(-16.0, 0.0, -43.0), 7.0, 5.0, BANK_PITCH, 0.0)
	_add_bank(features, "NorthBank", Vector3(2.0, 0.0, 20.0), 7.0, 5.0, -BANK_PITCH, 0.0)
	_add_bank(features, "EastBank", Vector3(54.0, 0.0, 30.0), 6.0, 4.5, BANK_PITCH, 90.0)


func _add_pad(parent: Node3D, pad_name: String, base: Vector3, size: Vector3) -> void:
	var center := Vector3(base.x, PLAZA_TOP_Y + size.y * 0.5, base.z)
	_add_box(parent, pad_name, center, size, Vector3.ZERO)


func _add_bank(
	parent: Node3D,
	bank_name: String,
	base: Vector3,
	width: float,
	length: float,
	pitch: float,
	yaw: float
) -> void:
	var pitch_rad := deg_to_rad(absf(pitch))
	var center_y := (
		sin(pitch_rad) * (length * 0.5)
		+ cos(pitch_rad) * (BANK_THICKNESS * 0.5)
		+ PLAZA_TOP_Y
		+ 0.01
	)
	var center := Vector3(base.x, center_y, base.z)
	var size := Vector3(width, BANK_THICKNESS, length)
	_add_box(parent, bank_name, center, size, Vector3(pitch, yaw, 0.0))


func _add_box(
	parent: Node3D,
	box_name: String,
	center: Vector3,
	size: Vector3,
	rotation_degrees: Vector3,
	surface_group: String = "floor"
) -> void:
	var body := StaticBody3D.new()
	body.name = box_name
	body.position = center
	body.rotation_degrees = rotation_degrees
	body.collision_layer = 1
	body.collision_mask = 0
	if not surface_group.is_empty():
		body.add_to_group(surface_group, true)

	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)

	var visual := MeshInstance3D.new()
	visual.name = "MeshInstance3D"
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	visual.mesh = box_mesh
	visual.material_override = CONCRETE
	body.add_child(visual)

	parent.add_child(body)

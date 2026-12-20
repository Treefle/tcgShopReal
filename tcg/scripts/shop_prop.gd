class_name ShopProp
extends Node3D

## A placed (or ghost) piece of furniture, decor or a fixture, built from primitives.
## Blocking props get a StaticBody3D so the player and customers collide with them.

var blocks := true
var entry: Dictionary = {}
var _meshes: Array[MeshInstance3D] = []
var _bodies: Array[StaticBody3D] = []


static func create(item: Dictionary) -> ShopProp:
	var prop := ShopProp.new()
	prop.build(item)
	return prop


func build(item: Dictionary) -> void:
	entry = item
	blocks = item["blocks"]
	set_meta("catalog_id", item["id"])
	var size: Vector2 = item["size"]
	var h: float = item["height"]
	var col: Color = item["color"]

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.85
	var box := BoxMesh.new()
	box.size = Vector3(size.x, h, size.y)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = mat
	mi.position.y = h * 0.5
	add_child(mi)
	_meshes.append(mi)

	if item["id"] == "plant":
		var leaves := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.3
		ball.height = 0.6
		var leaf_mat := StandardMaterial3D.new()
		leaf_mat.albedo_color = Color(0.3, 0.5, 0.32)
		leaves.mesh = ball
		leaves.material_override = leaf_mat
		leaves.position.y = h + 0.2
		add_child(leaves)
		_meshes.append(leaves)

	if blocks:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(size.x, h, size.y)
		cs.shape = shape
		cs.position.y = h * 0.5
		sb.add_child(cs)
		add_child(sb)
		_bodies.append(sb)


func footprint() -> Vector2:
	return entry["size"]


## Turn this into a placement preview: no collision, tinted green or red.
func make_ghost() -> void:
	for b in _bodies:
		remove_child(b)
		b.queue_free()
	_bodies.clear()
	blocks = false
	set_ghost_tint(true)


func set_ghost_tint(valid: bool) -> void:
	var tint := Color(0.3, 0.9, 0.4, 0.5) if valid else Color(0.95, 0.25, 0.25, 0.5)
	for m in _meshes:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.material_override = mat

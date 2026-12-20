class_name ShopGrid
extends RefCounted

## Walkable map of the shop floor, one cell per CELL metres.
## "occupied" marks exact footprints (used for placement overlap).
## "solid" in astar is padded by CLEARANCE so customers keep off shelves and counters.

const CELL := 0.5
const HALF := 10.5          # walkable half-extent; walls sit at about +/-10.9
const CLEARANCE := 0.45     # keeps a capsule customer (radius 0.35) off furniture
const SIZE := 42            # cells per axis: HALF * 2 / CELL
const NO_CELL := Vector2i(-1, -1)

var version := 0
var astar := AStarGrid2D.new()
var occupied: Dictionary = {}   # Vector2i -> true


func _init() -> void:
	astar.region = Rect2i(0, 0, SIZE, SIZE)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()


## footprints: Array of [Transform3D, Vector2 size (x = width, y = depth), bool blocks]
func rebuild(footprints: Array) -> void:
	astar.fill_solid_region(astar.region, false)
	occupied.clear()
	for f in footprints:
		if f[2]:
			_stamp(f[0], f[1])
	version += 1


func _stamp(xf: Transform3D, size: Vector2) -> void:
	var inv := xf.affine_inverse()
	var half_x := size.x * 0.5
	var half_z := size.y * 0.5
	for i in range(SIZE):
		for j in range(SIZE):
			var key := Vector2i(i, j)
			var local := inv * _cell_world(key)
			if absf(local.x) <= half_x + CLEARANCE and absf(local.z) <= half_z + CLEARANCE:
				astar.set_point_solid(key, true)
			if absf(local.x) <= half_x and absf(local.z) <= half_z:
				occupied[key] = true


## True if a footprint would overlap something already on the grid.
func overlaps_occupied(xf: Transform3D, size: Vector2) -> bool:
	var inv := xf.affine_inverse()
	for key in occupied:
		var local := inv * _cell_world(key)
		if absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.y * 0.5:
			return true
	return false


## Path of world points from `from` to `to`. Empty if there is no route.
func find_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var start_cell := _nearest_open(_to_cell(from))
	var goal_cell := _nearest_open(_to_cell(to))
	if start_cell == NO_CELL or goal_cell == NO_CELL:
		return out
	for id in astar.get_id_path(start_cell, goal_cell):
		out.append(_cell_world(id))
	if not out.is_empty() and goal_cell == _to_cell(to):
		out[out.size() - 1] = Vector3(to.x, 0.0, to.z)
	return out


func _nearest_open(cell: Vector2i) -> Vector2i:
	if _is_open(cell):
		return cell
	for radius in range(1, 9):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if absi(dx) != radius and absi(dy) != radius:
					continue
				var c := cell + Vector2i(dx, dy)
				if _is_open(c):
					return c
	return NO_CELL


func _is_open(cell: Vector2i) -> bool:
	return astar.is_in_boundsv(cell) and not astar.is_point_solid(cell)


func _to_cell(p: Vector3) -> Vector2i:
	var x := clampi(int(floor((p.x + HALF) / CELL)), 0, SIZE - 1)
	var z := clampi(int(floor((p.z + HALF) / CELL)), 0, SIZE - 1)
	return Vector2i(x, z)


func _cell_world(c: Vector2i) -> Vector3:
	return Vector3(-HALF + (c.x + 0.5) * CELL, 0.0, -HALF + (c.y + 0.5) * CELL)

class_name Nav
extends RefCounted
## Where toys can walk: a half-metre grid carved out of the rooms, with furniture taken away.

const CELL := 0.5
const MARGIN := 0.48

var _grid := AStarGrid2D.new()
var _origin := Vector2.ZERO
var _size := Vector2i.ZERO


func carve(area: Rect2, floors: Array[Rect2], circles: Array[Vector3], boxes: Array[Rect2]) -> void:
	_origin = area.position
	_size = Vector2i((area.size / CELL).ceil())
	_grid.region = Rect2i(Vector2i.ZERO, _size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_grid.fill_solid_region(_grid.region, true)
	for f in floors:
		_fill(f, false)
	for b in boxes:
		_fill(b.grow(MARGIN), true)
	for c in circles:
		var r := c.z + MARGIN
		for x in range(int((c.x - r - _origin.x) / CELL), int((c.x + r - _origin.x) / CELL) + 1):
			for y in range(int((c.y - r - _origin.y) / CELL), int((c.y + r - _origin.y) / CELL) + 1):
				var id := Vector2i(x, y)
				if _grid.is_in_boundsv(id) and _centre(id).distance_to(Vector2(c.x, c.y)) < r:
					_grid.set_point_solid(id, true)


## Close or open a doorway.
func block(r: Rect2, shut: bool) -> void:
	_fill(r, shut)


func _fill(r: Rect2, solid: bool) -> void:
	for x in range(maxi(0, int(floor((r.position.x - _origin.x) / CELL))), mini(_size.x, int(ceil((r.end.x - _origin.x) / CELL)))):
		for y in range(maxi(0, int(floor((r.position.y - _origin.y) / CELL))), mini(_size.y, int(ceil((r.end.y - _origin.y) / CELL)))):
			var id := Vector2i(x, y)
			if r.has_point(_centre(id)):
				_grid.set_point_solid(id, solid)


func _centre(id: Vector2i) -> Vector2:
	return _origin + (Vector2(id) + Vector2(0.5, 0.5)) * CELL


func _id(p: Vector3) -> Vector2i:
	return Vector2i(((Vector2(p.x, p.z) - _origin) / CELL).floor())


func open_at(p: Vector3) -> bool:
	var id := _id(p)
	return _grid.is_in_boundsv(id) and not _grid.is_point_solid(id)


## True if a toy could walk straight from one place to another.
func clear(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 0.3) + 1
	for i in range(1, n + 1):
		if not open_at(a.lerp(b, float(i) / n)):
			return false
	return true


func _nearest_open(p: Vector3) -> Vector2i:
	var id := _id(p)
	for r in range(0, 9):
		var best := Vector2i(-1, -1)
		var close := INF
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var q := id + Vector2i(x, y)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					var d := _centre(q).distance_squared_to(Vector2(p.x, p.z))
					if d < close:
						close = d
						best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := _nearest_open(from)
	var b := _nearest_open(to)
	if a.x < 0 or b.x < 0:
		return out
	var ids := _grid.get_id_path(a, b, true)
	var pts := PackedVector3Array()
	for id in ids:
		var c := _centre(id)
		pts.append(Vector3(c.x, 0, c.y))
	# Straighten: keep only the corners.
	var i := 0
	while i < pts.size() - 1:
		var j := mini(i + 14, pts.size() - 1)
		while j > i + 1 and not clear(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	if out.is_empty():
		out = pts
	return out


## Which way to set off to get there.
func step(from: Vector3, to: Vector3) -> Vector3:
	var d := to - from
	if not clear(from, to):
		for q in path(from, to):
			if Vector2(q.x - from.x, q.z - from.z).length() > 0.5:
				d = q - from
				break
	d.y = 0.0
	return d.normalized()

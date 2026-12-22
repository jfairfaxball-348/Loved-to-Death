class_name FluffTrail
extends MultiMeshInstance3D
## What Scrap leaves behind him. It lasts forty seconds, and anything that crosses it can follow it.

const MAX := 280

var life := 40.0
var clock := 0.0
var _pts := PackedVector3Array()
var _born := PackedFloat32Array()
var _oldest := 0
var _next := 0


func _init() -> void:
	_pts.resize(MAX)
	_born.resize(MAX)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ready() -> void:
	life = Balance.data.player.trail_seconds
	multimesh.mesh = Mats.mesh("puff")
	multimesh.instance_count = MAX
	material_override = Mats.plush
	custom_aabb = AABB(Vector3(-200, -1, -200), Vector3(400, 3, 400))
	wipe()


func wipe() -> void:
	for i in MAX:
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_oldest = _next


func add(p: Vector3) -> void:
	if _next - _oldest >= MAX:
		_oldest += 1
	var i := _next % MAX
	_pts[i] = Vector3(p.x, 0, p.z)
	_born[i] = clock
	_place(i, 1.0)
	_next += 1


func _place(i: int, k: float) -> void:
	var r := fmod(i * 2.399, TAU)
	var s := (0.30 + 0.16 * fmod(i * 0.618, 1.0)) * k
	var b := Basis(Vector3.UP, r).scaled(Vector3(s, s * 0.55, s))
	multimesh.set_instance_transform(i, Transform3D(b, _pts[i] + Vector3(cos(r) * 0.16, 0.035, sin(r) * 0.16)))


func _physics_process(dt: float) -> void:
	clock += dt
	while _oldest < _next and clock - _born[_oldest % MAX] > life:
		_place(_oldest % MAX, 0.0)
		_oldest += 1
	for n in range(_oldest, _next):
		var left := life - (clock - _born[n % MAX])
		if left > 4.0:
			break
		_place(n % MAX, left / 4.0)


func size() -> int:
	return _next - _oldest


## The newest scrap of trail within reach, or -1.
func near(p: Vector3, reach: float) -> int:
	for n in range(_next - 1, _oldest - 1, -1):
		var q := _pts[n % MAX]
		if absf(q.x - p.x) < reach and absf(q.z - p.z) < reach:
			return n
	return -1


func point(n: int) -> Vector3:
	return _pts[n % MAX]


## The next piece along, towards whoever dropped it. -1 at the end.
func after(n: int) -> int:
	if n + 1 >= _next:
		return -1
	return maxi(n + 1, _oldest)

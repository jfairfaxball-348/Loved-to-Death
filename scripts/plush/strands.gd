class_name Strands
extends MeshInstance3D
## The last threads between a toy and what has just been torn off it. They stretch, then go one by one.

const COUNT := 10
const STEPS := 7
const WHIP := 0.26

var _from: Node3D
var _to: Node3D
var _age := 0.0
var _threads: Array[Dictionary] = []
var _im := ImmediateMesh.new()


static func tie(from: Node3D, to: Node3D, size: float) -> void:
	var s := Strands.new()
	s._from = from
	s._to = to
	for i in COUNT:
		var a := TAU * i / COUNT
		var off := Vector3(cos(a), sin(a) * 0.8, sin(a * 2.0) * 0.6) * 0.13 * size
		s._threads.append({a = off, b = off.rotated(Vector3.UP, 0.8) * 0.9, reach = (0.45 + 0.75 * fmod(i * 0.618, 1.0)) * size, curl = 1.0 if i % 2 else -1.0, cut = -1.0})
	(Game.level if Game.level else Game as Node).add_child(s)


func _ready() -> void:
	top_level = true
	mesh = _im
	material_override = Mats.shader("thread")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(dt: float) -> void:
	_age += dt
	_im.clear_surfaces()
	if _age > 0.8 or not is_instance_valid(_from) or not is_instance_valid(_to):
		queue_free()
		return
	var cam := Game.camera
	var look := -cam.global_basis.z if cam else Vector3.DOWN
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# An empty surface is an error, so there is always one thread too small to see.
	_ribbon(_from.global_position, _from.global_position + Vector3(0, 0.001, 0), Vector3.ZERO, look, 0.0001)
	for t in _threads:
		var a: Vector3 = _from.global_position + t.a
		var b: Vector3 = _to.global_position + t.b
		var far := a.distance_to(b)
		if t.cut < 0.0 and far > float(t.reach):
			t.cut = _age
		var bow := look.cross(b - a).normalized() * float(t.curl)
		if t.cut < 0.0:
			_ribbon(a, b, bow * maxf(0.0, float(t.reach) - far) * 0.35, look, 0.017)
		else:
			# Cut: each end whips back to where it was sewn.
			var k: float = (_age - t.cut) / WHIP
			if k < 1.0:
				var half := (b - a) * 0.5 * (1.0 - k)
				_ribbon(a, a + half, bow * 0.22 * k, look, 0.017 * (1.0 - 0.5 * k))
				_ribbon(b, b - half, bow * -0.22 * k, look, 0.017 * (1.0 - 0.5 * k))
	_im.surface_end()


func _ribbon(a: Vector3, b: Vector3, bow: Vector3, look: Vector3, wide: float) -> void:
	var side := look.cross(b - a).normalized() * wide
	var was := a
	for i in range(1, STEPS + 1):
		var k := float(i) / STEPS
		var p := a.lerp(b, k) + bow * sin(k * PI)
		for v: Vector3 in [was - side, was + side, p - side, was + side, p + side, p - side]:
			_im.surface_add_vertex(v)
		was = p

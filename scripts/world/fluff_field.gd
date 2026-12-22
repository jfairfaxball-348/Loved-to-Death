class_name FluffField
extends MultiMeshInstance3D
## Loose stuffing that can be gathered. Bounces, settles, and is drawn in when Scrap is close.

const MAX := 160

var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _worth := PackedFloat32Array()
var _age := PackedFloat32Array()
var _on := PackedByteArray()


func _init() -> void:
	for a: Variant in [_p, _v]:
		a.resize(MAX)
	_p.resize(MAX)
	_v.resize(MAX)
	_worth.resize(MAX)
	_age.resize(MAX)
	_on.resize(MAX)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D


func _ready() -> void:
	multimesh.mesh = Mats.mesh("puff")
	multimesh.instance_count = MAX
	material_override = Mats.plush
	custom_aabb = AABB(Vector3(-200, -1, -200), Vector3(400, 12, 400))
	wipe()


func wipe() -> void:
	for i in MAX:
		_on[i] = 0
		_hide(i)


func _hide(i: int) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


func _slot() -> int:
	for i in MAX:
		if _on[i] == 0:
			return i
	return Game.rng.randi() % MAX


func drop(at: Vector3, worth: float, pieces: int) -> void:
	for n in pieces:
		var i := _slot()
		var a := TAU * n / pieces + Game.rng.randf()
		_on[i] = 1
		_p[i] = at
		_v[i] = Vector3(cos(a) * 2.2, Game.rng.randf_range(3.0, 4.8), sin(a) * 2.2)
		_worth[i] = worth / pieces
		_age[i] = 0.0


## Stuffing that is only for show: it was already counted.
func fly(at: Vector3, pieces: int) -> void:
	for n in pieces:
		var i := _slot()
		_on[i] = 2
		_p[i] = at + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.5), randf_range(-0.4, 0.4))
		_v[i] = Vector3(randf_range(-4, 4), randf_range(2, 6), randf_range(-4, 4))
		_worth[i] = 0.0
		_age[i] = 0.0


func _physics_process(dt: float) -> void:
	var b: Dictionary = Balance.data.fluff
	var who := Game.player
	var there := who != null and not who.dead
	for i in MAX:
		if _on[i] == 0:
			continue
		_age[i] += dt
		var p := _p[i]
		var v := _v[i]
		var near := INF
		if there and _age[i] > (float(b.wait) if _on[i] == 1 else 0.16):
			var to := who.global_position + Vector3(0, 0.6, 0) - p
			near = to.length()
			if near < float(b.pull_radius) or _on[i] == 2:
				v = v.lerp(to.normalized() * float(b.pull_speed), minf(1.0, dt * 9.0))
				if near < float(b.touch):
					_on[i] = 0
					_hide(i)
					if _worth[i] > 0.0:
						who.gain(_worth[i])
						Sfx.at(&"pluck", p, -10.0, randf_range(0.9, 1.3))
					continue
			else:
				v.y -= 14.0 * dt
		else:
			v.y -= 14.0 * dt
		p += v * dt
		if p.y < 0.13:
			p.y = 0.13
			v = Vector3(v.x * 0.55, -v.y * 0.35 if v.y < -1.0 else 0.0, v.z * 0.55)
		_p[i] = p
		_v[i] = v
		var left := float(b.life) - _age[i]
		if left <= 0.0:
			_on[i] = 0
			_hide(i)
			continue
		var s := (0.62 if _on[i] == 1 else 0.42) * minf(1.0, left) * (1.0 + 0.08 * sin(_age[i] * 5.0 + i))
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i + _age[i] * 0.6).scaled(Vector3.ONE * s), p))


## Stuffing left on the floor, for anyone looking for it.
func lying() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in MAX:
		if _on[i] == 1:
			out.append(_p[i])
	return out

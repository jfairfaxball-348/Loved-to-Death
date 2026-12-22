class_name GameCamera
extends Camera3D
## Fixed angle, gentle follow, and a shove when something lands.

var focus := Vector3.ZERO
var boss: Node3D
## When set, look here instead of at Scrap (cutscenes and tests).
var stare: Node3D
var stare_at := Vector3.INF
var zoom := 1.0

var _dist := 18.0
var _kick := Vector3.ZERO
var _kick_v := Vector3.ZERO
var _shake := 0.0
var _punch := 0.0
var _lean := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	fov = Balance.data.camera.fov
	near = 1.0
	far = 120.0
	Game.camera = self
	_dist = Balance.data.camera.distance
	if Game.player:
		snap()
	make_current()


func kick(amount: float, dir := Vector3.ZERO) -> void:
	_shake = minf(0.9, _shake + amount)
	_kick_v += dir * amount * 9.0


func punch(degrees: float) -> void:
	_punch = degrees


func lean_in(at: Vector3) -> void:
	if Game.player:
		_lean = (at - Game.player.global_position) * 0.5
	_punch = -1.6


func _goal() -> Vector3:
	if stare_at.is_finite():
		return stare_at
	if is_instance_valid(stare):
		return stare.global_position
	var p := Game.player
	if p == null:
		return focus
	var g := p.global_position + p.vel * 0.16
	if is_instance_valid(boss):
		var to := boss.global_position - p.global_position
		g += to.limit_length(9.0) * 0.36
	return g + _lean


func snap() -> void:
	focus = _goal()
	_aim(0.0)


func _process(dt: float) -> void:
	# Keep moving through hit-stop, so the shove is felt.
	var real := minf(dt / maxf(Engine.time_scale, 0.02), 0.05)
	_t += real
	var c: Dictionary = Balance.data.camera
	focus = focus.lerp(_goal(), 1.0 - exp(-float(c.follow) * real))
	var want: float = c.boss_distance if is_instance_valid(boss) else c.distance
	_dist = lerpf(_dist, want * zoom, 1.0 - exp(-2.2 * real))
	_lean = _lean.lerp(Vector3.ZERO, 1.0 - exp(-3.0 * real))
	_kick_v += (-_kick * 190.0 - _kick_v * 17.0) * real
	_kick += _kick_v * real
	_shake = move_toward(_shake, 0.0, real * 1.9)
	_punch = lerpf(_punch, 0.0, 1.0 - exp(-7.0 * real))
	_aim(real)


func _aim(_real: float) -> void:
	var c: Dictionary = Balance.data.camera
	var yaw := deg_to_rad(c.yaw)
	var pitch := deg_to_rad(c.pitch)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var at := focus + Vector3(0, 0.7, 0) + _kick * 0.35
	var s := _shake * _shake * 0.55
	at += Vector3(sin(_t * 71.0), sin(_t * 57.0 + 1.0), sin(_t * 63.0 + 2.0)) * s
	look_at_from_position(at + back * _dist, at)
	fov = float(c.fov) + _punch
	var p := Game.player
	RenderingServer.global_shader_parameter_set(&"cut_focus", Vector4(p.global_position.x, 0.8, p.global_position.z, 2.1) if p else Vector4.ZERO)

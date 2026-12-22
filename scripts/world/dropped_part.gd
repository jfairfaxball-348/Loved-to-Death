class_name DroppedPart
extends Node3D
## A limb on the floor, or hanging from a hook. Stand over it to sew it on.

var id: StringName
var stitches := 100.0
## Worn right through: it only falls apart.
var spent := false
## Never tidied away.
var keep := false
var hanging := false
## If set, it can't bounce outside this.
var inside := Rect2()
var vel := Vector3.ZERO

var _mesh: Node3D
var _landed := false
var _age := 0.0
var _halo: MeshInstance3D
var _from := 1.0


static func drop(part: StringName, st: float, at: Vector3, v: Vector3, scale_ := 1.0) -> DroppedPart:
	var p := DroppedPart.new()
	p.id = part
	p.stitches = st
	p.vel = v
	p._from = scale_
	var home: Node = Game.level if Game.level else Game
	home.add_child(p)
	p.global_position = at
	return p


func _ready() -> void:
	add_to_group(&"dropped")
	_mesh = Node3D.new()
	add_child(_mesh)
	var m := Mats.model(id)
	_mesh.add_child(m)
	var tuft := Mats.model("joint_tuft")
	tuft.scale = Vector3.ONE * 0.85
	_mesh.add_child(tuft)
	for x in Mats.meshes_in(_mesh):
		x.material_override = Mats.plush
	_mesh.scale = Vector3.ONE * _from
	_halo = Fx.halo()
	add_child(_halo)
	_halo.visible = false
	_mesh.rotation = Vector3(randf() * 3.0, randf() * 6.0, randf() * 3.0)


## Put it on a hook in the Sewing Room.
func hang() -> void:
	hanging = true
	keep = true
	_landed = true
	_mesh.position.y = 1.72
	_mesh.rotation = Vector3.ZERO
	_mesh.scale = Vector3.ONE * 1.15
	_halo.visible = true


func can_sew() -> bool:
	return _landed and not spent and not is_queued_for_deletion()


func taken() -> void:
	remove_from_group(&"dropped")
	queue_free()


func _rest() -> Array:
	var slot: StringName = Parts.info(id).slot
	if slot == &"arm":
		return [Vector3(deg_to_rad(-8), rotation.y, deg_to_rad(82)), 0.17]
	if slot == &"legs":
		return [Vector3(deg_to_rad(-82), 0, 0), 0.17]
	return [Vector3(deg_to_rad(-14), 0, deg_to_rad(16)), 0.02]


func _physics_process(dt: float) -> void:
	_age += dt
	if hanging:
		_mesh.rotation = Vector3(sin(_age * 1.3) * 0.10, _age * 0.35, sin(_age * 0.9) * 0.08)
		return
	if not _landed:
		vel.y -= 17.0 * dt
		var next := global_position + vel * dt
		if Game.level and not Game.level.nav.open_at(next) and Game.level.nav.open_at(global_position):
			vel.x *= -0.4
			vel.z *= -0.4
			next = global_position + vel * dt
		if inside.size.x > 0.0:
			next.x = clampf(next.x, inside.position.x, inside.end.x)
			next.z = clampf(next.z, inside.position.y, inside.end.y)
		global_position = next
		_mesh.rotation += Vector3(7.0, 4.0, 5.0) * dt
		_mesh.scale = _mesh.scale.move_toward(Vector3.ONE * 1.12, dt * 2.5)
		if global_position.y <= 0.15:
			if vel.y < -4.0:
				vel = Vector3(vel.x * 0.5, -vel.y * 0.32, vel.z * 0.5)
				global_position.y = 0.16
				Sfx.at(&"pat", global_position, -4.0, 0.8)
			else:
				global_position.y = 0.0
				_landed = true
				_halo.visible = not spent
				Fx.burst(&"stuffing", global_position + Vector3(0, 0.2, 0), 4, Vector3.UP)
		return
	var r := _rest()
	_mesh.rotation = _mesh.rotation.lerp(r[0], minf(1.0, dt * 14.0))
	_mesh.position.y = lerpf(_mesh.position.y, r[1], minf(1.0, dt * 14.0))
	_mesh.scale = _mesh.scale.move_toward(Vector3.ONE * 1.12, dt * 2.5)
	var stays: float = Balance.data.sew.floor_seconds
	if spent and _age > 2.5 or (not keep and _age > stays):
		_mesh.scale = _mesh.scale.move_toward(Vector3.ZERO, dt * 3.0)
		_halo.visible = false
		if _age > (3.4 if spent else stays + 1.0):
			queue_free()

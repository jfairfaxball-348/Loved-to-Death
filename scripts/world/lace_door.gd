class_name LaceDoor
extends Node3D
## A doorway that sews itself shut when a fight starts, and comes unpicked when it is won.

const HALF := 1.55
const ROWS := 5

var shut := false
var area := Rect2()
var _k := 0.0
var _laces: Array[MeshInstance3D] = []
var _shape: CollisionShape3D
var _beat := 0


func setup(posts: bool, footprint: Rect2) -> void:
	area = footprint
	if posts:
		for s in [-1.0, 1.0]:
			var p := Mats.model("kit_post")
			for m in Mats.meshes_in(p):
				m.material_override = Mats.world_cut
			p.position.x = s * (HALF + 0.22)
			add_child(p)
	for i in ROWS:
		for side in [1.0, -1.0]:
			var a := Vector3(-HALF * side, 0.30 + i * 0.44, 0.06 * side)
			var b := Vector3(HALF * side, 0.30 + (i + 1) * 0.44, 0.06 * side)
			var m := MeshInstance3D.new()
			m.mesh = Mats.mesh("kit_lace")
			m.material_override = Mats.world
			var d := b - a
			m.transform = Transform3D(Basis(Quaternion(Vector3.RIGHT, d.normalized())), a)
			m.set_meta(&"len", d.length())
			m.visible = false
			add_child(m)
			_laces.append(m)
	var body := StaticBody3D.new()
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(HALF * 2 + 0.6, 3.0, 0.5)
	_shape.shape = box
	_shape.position.y = 1.5
	_shape.disabled = true
	body.add_child(_shape)
	add_child(body)


func close() -> void:
	if shut:
		return
	shut = true
	_beat = 0
	_shape.set_deferred("disabled", false)
	Game.level.nav.block(area, true)


func open() -> void:
	if not shut:
		return
	shut = false
	_shape.set_deferred("disabled", true)
	Game.level.nav.block(area, false)
	Sfx.at(&"unpick", global_position, 1.0)
	Fx.burst(&"thread", global_position + Vector3.UP, 16, Vector3.UP * 2.0)


func _process(dt: float) -> void:
	var goal := 1.0 if shut else 0.0
	if _k == goal:
		return
	_k = move_toward(_k, goal, dt * (1.5 if shut else 3.2))
	for i in _laces.size():
		var k := clampf(_k * (_laces.size() + 1) - i, 0.0, 1.0)
		_laces[i].visible = k > 0.01
		_laces[i].scale = Vector3(maxf(0.01, k) * float(_laces[i].get_meta(&"len")), 1, 1)
	if shut and int(_k * _laces.size()) > _beat:
		_beat = int(_k * _laces.size())
		Sfx.at(&"stitch", global_position, -1.0, 0.7)

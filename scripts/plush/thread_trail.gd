class_name ThreadTrail
extends MeshInstance3D
## The red thread that pays out behind a toy while it unravels.

const LENGTH := 26

var active := false
var _pts: PackedVector3Array = []
var _im := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	mesh = _im
	material_override = Mats.shader("thread")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_dt: float) -> void:
	global_transform = Transform3D.IDENTITY
	var p: Vector3 = (get_parent() as Node3D).global_position + Vector3(0, 0.05, 0)
	if active and (_pts.is_empty() or _pts[-1].distance_to(p) > 0.16):
		_pts.append(p + Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05)))
	if _pts.size() > LENGTH or (not active and not _pts.is_empty()):
		_pts.remove_at(0)
	_im.clear_surfaces()
	if _pts.size() < 3:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _pts.size():
		var a := _pts[maxi(i - 1, 0)]
		var b := _pts[mini(i + 1, _pts.size() - 1)]
		var side := (b - a).cross(Vector3.UP).normalized() * 0.028
		_im.surface_add_vertex(_pts[i] - side)
		_im.surface_add_vertex(_pts[i] + side)
	_im.surface_end()

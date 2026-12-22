class_name Candle
extends Node3D
## A candle in a cotton reel. Hit it hard enough and it goes over, burning.

enum State { LIT, DOWN, OUT }

var state := State.LIT
var relights := true

var _pivot := Node3D.new()
var _flame: MeshInstance3D
var _lamp: OmniLight3D
var _left := 0.0
var _t := randf() * 10.0
var _bright := 1.9
var _shape: CollisionShape3D


func setup(shadow: bool, bright := 1.9) -> void:
	_bright = bright
	add_child(_pivot)
	var m := Mats.model("kit_candle")
	for x in Mats.meshes_in(m):
		x.material_override = Mats.world
		# Its own flame sits right above it: only the moon may cast its shadow.
		x.layers = 2
	_pivot.add_child(m)
	_flame = Fx.flame()
	_flame.position.y = 1.72
	_flame.scale = Vector3.ONE * 1.5
	_pivot.add_child(_flame)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.64, 0.30)
	_lamp.omni_range = 7.5
	_lamp.omni_attenuation = 1.3
	_lamp.position.y = 2.1
	_lamp.shadow_enabled = shadow
	_lamp.shadow_caster_mask = 0xFFFFFFFD
	_lamp.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	_lamp.shadow_blur = 1.6
	_lamp.light_specular = 0.3
	add_child(_lamp)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	_shape = CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.30
	c.height = 1.6
	_shape.shape = c
	_shape.position.y = 0.8
	body.add_child(_shape)
	add_child(body)


func _process(dt: float) -> void:
	_t += dt
	var on := 1.0 if state == State.LIT else 0.0
	var flick := 0.88 + 0.12 * sin(_t * 11.0) * sin(_t * 4.3 + 1.0)
	_lamp.light_energy = lerpf(_lamp.light_energy, _bright * on * flick, minf(1.0, dt * 8.0))


func _physics_process(dt: float) -> void:
	if state == State.LIT:
		return
	_left -= dt
	if _left <= 0.0 and relights:
		_stand()


func topple(dir: Vector3) -> void:
	if state != State.LIT:
		return
	state = State.DOWN
	_left = Balance.data.candle.relight_after
	_shape.set_deferred("disabled", true)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else Vector3(1, 0, 0)
	var axis := Vector3.UP.cross(dir)
	var t := create_tween()
	t.tween_property(_pivot, "quaternion", Quaternion(axis, deg_to_rad(88)), 0.26).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func() -> void:
		_flame.visible = false
		Game.level.fire_at(global_position + dir * 1.35, dir))
	Sfx.at(&"topple", global_position, -2.0)


func put_out() -> void:
	if state != State.LIT:
		return
	state = State.OUT
	_left = Balance.data.candle.relight_after
	_flame.visible = false
	Sfx.at(&"hiss", global_position, -5.0)
	Fx.burst(&"dust", global_position + Vector3(0, 1.8, 0), 6, Vector3.UP * 1.5)


## They never stay out. Nobody has ever seen who lights them.
func _stand() -> void:
	state = State.LIT
	_flame.visible = true
	_shape.set_deferred("disabled", false)
	create_tween().tween_property(_pivot, "quaternion", Quaternion.IDENTITY, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.at(&"ignite", global_position, -12.0, 1.4)

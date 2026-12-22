class_name FirePatch
extends Node3D
## Burning felt. Anything that touches it catches.

var left := 6.0
var reach := 1.5
var _p: Node3D
var _char := Fx.contact_shadow(1.0)
var _heat := 0.0
var _lamp := OmniLight3D.new()
var _out := false


func _ready() -> void:
	var b: Dictionary = Balance.data.candle
	left = b.patch_time
	reach = b.patch_radius
	_p = Fx.floor_fire(reach)
	add_child(_p)
	add_child(_char)
	_char.position.y = 0.047
	_char.scale = Vector3(reach * 1.25, 1, reach * 1.25)
	_lamp.light_color = Color(1.0, 0.45, 0.14)
	_lamp.omni_range = 6.0
	_lamp.position.y = 1.0
	add_child(_lamp)
	Sfx.at(&"ignite", global_position, 0.0)
	Sfx.at(&"fire", global_position, -4.0)


func _physics_process(dt: float) -> void:
	left -= dt
	_lamp.light_energy = maxf(0.0, minf(1.0, left)) * (3.0 + sin(left * 23.0) * 0.6)
	if left > 0.4:
		for p in Game.plushies:
			if not p.dead and not p.flying:
				var d := p.global_position - global_position
				if Vector2(d.x, d.z).length() < reach * float(Balance.data.candle.patch_touch) + p.radius * float(Balance.data.candle.patch_body):
					p.ignite()
	_heat = move_toward(_heat, 1.0 if left > 0.4 else 0.0, dt * (4.0 if left > 0.4 else 1.6))
	_p.set_instance_shader_parameter(&"heat", _heat)
	_p.visible = _heat > 0.01
	if left < -1.2:
		queue_free()


func douse() -> void:
	if not _out:
		_out = true
		left = minf(left, 0.35)
		Sfx.at(&"hiss", global_position, -1.0)
		Fx.burst(&"dust", global_position, 14, Vector3.UP * 2.0)

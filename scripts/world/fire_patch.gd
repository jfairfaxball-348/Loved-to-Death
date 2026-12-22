class_name FirePatch
extends Node3D
## Burning felt. Anything that touches it catches.

var left := 6.0
var reach := 1.5
var _p: GPUParticles3D
var _lamp := OmniLight3D.new()
var _out := false


func _ready() -> void:
	var b: Dictionary = Balance.data.candle
	left = b.patch_time
	reach = b.patch_radius
	_p = Fx.floor_fire(reach)
	add_child(_p)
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
				if Vector2(d.x, d.z).length() < reach * 0.88 + p.radius * 0.35:
					p.ignite()
	elif _p.emitting:
		_p.emitting = false
	if left < -1.2:
		queue_free()


func douse() -> void:
	if not _out:
		_out = true
		left = minf(left, 0.35)
		Sfx.at(&"hiss", global_position, -1.0)
		Fx.burst(&"dust", global_position, 14, Vector3.UP * 2.0)

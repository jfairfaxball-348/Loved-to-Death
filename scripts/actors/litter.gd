class_name Litter
extends Enemy
## The rabbits. They circle in a pack, then dart in a couple at a time.

var _angle := 0.0
var _spin := 1.0
var _bit := false


func _ready() -> void:
	become(&"rabbit", "litter")
	_angle = Game.rng.randf() * TAU
	_spin = 1.0 if Game.rng.randf() < 0.5 else -1.0
	cool = Balance.pick(numbers.dart_every) * float(numbers.first_dart)


func think(dt: float) -> void:
	var p := Game.player
	if act == &"dart":
		var phase := tick_act(dt)
		if act == &"":
			return
		if phase == 1:
			vel = act_dir * float(numbers.dart_speed)
			move(vel, dt)
			if not _bit and gap(p) < float(numbers.dart_touch) and not p.flying:
				_bit = true
				var frays: bool = Game.rng.randf() < float(numbers.unravel_chance)
				if p.take_hit(numbers.damage, global_position, {knock = numbers.dart_knock, unravel = 1 if frays else 0, why = &"dart"}):
					Sfx.at(&"bite", global_position, -6.0, 1.4)
		else:
			move(Vector3.ZERO, dt)
		return
	_angle += _spin * dt * float(numbers.circle_turn)
	var spot := p.global_position + Vector3(cos(_angle), 0, sin(_angle)) * float(numbers.circle_radius)
	if Game.level and not Game.level.nav.open_at(spot):
		_angle += _spin * dt * float(numbers.circle_turn_blocked)
	var away := flat_to(p.global_position).length()
	if cool <= 0.0 and away < float(numbers.dart_within) and _darting() < int(numbers.darting_at_once) and p.mode != Player.Mode.HELD and Game.level.nav.clear(global_position, p.global_position):
		_dart(p)
		return
	go(spot, numbers.speed, dt)
	if away < 6.0 and act == &"":
		facing = flat_to(p.global_position).normalized()


func _darting() -> int:
	var n := 0
	for q in Game.plushies:
		if q is Litter and q.act == &"dart" and not q.dead:
			n += 1
	return n


func _dart(p: Player) -> void:
	_bit = false
	cool = Balance.pick(numbers.dart_every)
	var dir := flat_to(p.global_position + p.vel * float(numbers.dart_lead))
	begin_act(&"dart", {windup = numbers.windup, strike = numbers.dart_time, recover = numbers.dart_recover}, dir, &"crouch")
	mark(&"lane", global_position, dir, float(numbers.dart_speed) * float(numbers.dart_time), numbers.dart_width, numbers.windup)
	Sfx.at(&"chitter", global_position, -9.0)


func strike() -> void:
	rig.jolt(-2.0)
	Sfx.at(&"hop", global_position, -10.0, 1.3)

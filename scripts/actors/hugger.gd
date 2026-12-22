class_name Hugger
extends Enemy
## The bear. It opens its arms, it charges, and if it catches you it will not let go.

var _swat := 0.0
var _squeezed := 0.0
var _missed := false


func _ready() -> void:
	become(&"bear", "hugger")
	turn = numbers.turn
	cool = numbers.first_charge
	_swat = numbers.first_swat


func think(dt: float) -> void:
	var p := Game.player
	_swat -= dt
	match act:
		&"charge":
			var phase := tick_act(dt)
			if act == &"":
				return
			if phase == 0:
				# It can still turn a little while its arms are opening.
				act_dir = act_dir.slerp(flat_to(p.global_position).normalized(), minf(1.0, dt * float(numbers.charge_steer))).normalized()
				facing = act_dir
				move(Vector3.ZERO, dt)
			elif phase == 1:
				vel = act_dir * float(numbers.charge_speed)
				var was := global_position
				move(vel, dt)
				if gap(p) < float(numbers.catch_within) and p.hittable() and not p.flying and p.mode != Player.Mode.HELD:
					_catch(p)
				elif was.distance_to(global_position) < float(numbers.charge_speed) * dt * float(numbers.wall_slows_to):
					_stumble()
			else:
				move(Vector3.ZERO, dt)
			return
		&"squeeze":
			_squeeze(p, dt)
			return
		&"swat":
			tick_act(dt)
			move(Vector3.ZERO, dt)
			return
	var away := gap(p)
	if away < float(numbers.swat_reach) * float(numbers.swat_within) and _swat <= 0.0:
		_swat = numbers.swat_every
		var d := flat_to(p.global_position)
		begin_act(&"swat", {windup = numbers.swat_windup, strike = numbers.swat_strike, recover = numbers.swat_recover}, d, &"sweep", 1 if Game.rng.randf() < 0.5 else -1)
		mark(&"arc", global_position, d, float(numbers.swat_reach) + radius, numbers.swat_arc, numbers.swat_windup)
		Sfx.at(&"growl", global_position, -8.0, 1.2)
		return
	if cool <= 0.0 and away > float(numbers.charge_from[0]) and away < float(numbers.charge_from[1]) and Game.level.nav.clear(global_position, p.global_position):
		cool = Balance.pick(numbers.charge_every)
		var d := flat_to(p.global_position)
		begin_act(&"charge", {windup = numbers.charge_windup, strike = numbers.charge_time, recover = numbers.stumble}, d, &"open_arms")
		mark(&"lane", global_position, d, float(numbers.charge_speed) * float(numbers.charge_time), numbers.charge_width, numbers.charge_windup)
		Sfx.at(&"growl", global_position, -2.0)
		return
	go(p.global_position, numbers.speed, dt)


func strike() -> void:
	if act == &"swat":
		var got := hit_arc(numbers.swat_reach, numbers.swat_arc, numbers.swat_damage, {knock = numbers.swat_knock, why = &"swat"})
		Fx.swipe(self, float(numbers.swat_reach) + radius, numbers.swat_arc, false, act_side)
		Sfx.at(&"thump" if got.size() > 0 else &"swoosh", global_position, -3.0, 0.9)


func _catch(p: Player) -> void:
	_unmark()
	begin_act(&"squeeze", {windup = numbers.squeeze_windup, strike = numbers.squeeze_time, recover = numbers.squeeze_recover}, flat_to(p.global_position), &"squeeze")
	_squeezed = 0.0
	p.seized(self)
	Sfx.at(&"squeeze", global_position, 0.0)
	Game.camera.kick(0.2, act_dir)


func _squeeze(p: Player, dt: float) -> void:
	_squeezed += dt
	rig.clip_t = 1.0 + 0.5 + 0.5 * sin(_squeezed * 7.0)
	p.rig.jolt(sin(_squeezed * 7.0) * 0.35)
	if fmod(_squeezed, 0.4) < dt:
		Fx.burst(&"stuffing", p.centre(), 3, Vector3.UP * 2.0)
	p.lose(float(numbers.squeeze_dps) * dt, false, &"squeeze")
	move(Vector3.ZERO, dt)
	if p.dead or _squeezed > float(numbers.squeeze_time):
		_release(p, numbers.after_squeeze_rest)


func shaken_off() -> void:
	_release(Game.player, numbers.stumble)
	Sfx.at(&"snap", global_position, -2.0)


func _release(p: Player, rest: float) -> void:
	end_act()
	p.let_go(facing)
	cool = maxf(cool, numbers.after_squeeze_charge)
	_swat = maxf(_swat, numbers.after_squeeze_swat)
	stun = maxf(stun, rest)


## Missed, or hit a wall: this is the time to hurt it.
func _stumble() -> void:
	end_act()
	stun = numbers.stumble
	rig.jolt(4.0)
	Sfx.at(&"thump", global_position, -2.0, 0.8)
	Fx.burst(&"dust", global_position, 8, Vector3.UP)


func end_act() -> void:
	var was := act
	super()
	if was == &"squeeze" and Game.player and Game.player.holder == self:
		Game.player.let_go(facing)

class_name Favourite
extends Enemy
## The toy that was loved most. Three phases, one torn arm, and a heart.

signal phase_changed(phase: int)
signal heart_taken

var phase := 1
var _rest := 0.0
var _last: StringName
var _howl := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _left := 0
var _arm := 1
var _drip := 0.0
var _armless := false
var _shed := 0.0


func _ready() -> void:
	become(&"fox", "favourite")
	turn = numbers.turn
	accel = numbers.accel
	_rest = numbers.first_rest
	_howl = numbers.first_howl
	awake = true


func loose_below() -> float:
	return numbers.loose_at


func can_be_soaked() -> bool:
	return true


func lose(amount: float, hit := false, why: StringName = &"leak") -> void:
	if dead or held:
		return
	if loose:
		# Nothing finishes it but the last rip.
		stuffing = maxf(max_stuffing * float(numbers.loose_floor), stuffing - amount * float(numbers.loose_hurt))
		return
	super(amount, hit, why)
	# It was stuffed with better things than anyone else here. Hit it, and some of that is Scrap's.
	_shed += amount
	if _shed >= float(numbers.shed_every):
		_shed -= float(numbers.shed_every)
		Game.level.fluff.drop(centre(), numbers.shed_worth, 3)
	if phase == 1 and fraction() <= float(numbers.phase2):
		_lose_arm()
	elif phase == 2 and fraction() <= float(numbers.phase3):
		_enter(3)


func daze(seconds: float) -> void:
	# Too big to stun for long, and never out of a leap.
	if act in [&"pounce", &"frenzy", &"howl", &"reel"] and act_fired:
		return
	super(seconds * float(numbers.stun_factor))


func _enter(n: int) -> void:
	phase = n
	end_act()
	create_tween().tween_property(rig, "gaping", 0.55 if n == 2 else 1.0, 0.8)
	phase_changed.emit(n)


## At 60% its arm comes away, and Scrap can have it.
func _lose_arm() -> void:
	_enter(2)
	_armless = true
	_arm = -1
	var side := Vector3(-facing.z, 0, facing.x)
	var toward := (flat_to(Game.player.global_position).normalized() * 0.4 + side).normalized()
	rig.set_part(&"arm_r", &"")
	var p := DroppedPart.drop(&"fox_arm", 100.0, centre() + side * radius, toward * 5.0 + Vector3.UP * 7.0, size)
	p.keep = true
	p.inside = home_rect()
	Sfx.at(&"tear", global_position, 5.0, 0.75)
	Sfx.at(&"howl", global_position, 0.0, 0.9)
	Fx.burst(&"stuffing", centre(), 24, Vector3.UP * 4.0)
	Fx.burst(&"gold", centre(), 20, side * 3.0 + Vector3.UP * 3.0)
	Game.hit_stop(int(Balance.data.hit_stop.arm_torn), 0.03)
	Game.camera.kick(0.7, side)
	var n: Dictionary = numbers.arm_torn
	begin_act(&"reel", n, facing, &"reel")
	immune = n.immune
	_howl = n.howl_after


func come_loose() -> void:
	phase = 4
	super()
	_loose_for = INF
	phase_changed.emit(4)
	Sfx.at(&"howl", global_position, -3.0, 0.65)


func think(dt: float) -> void:
	var p := Game.player
	_drip -= dt
	_howl -= dt
	if phase >= 2 and _drip <= 0.0:
		_drip = 0.30 if phase == 2 else 0.10
		Fx.burst(&"stuffing", centre() + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 2, Vector3.ZERO)
		if phase == 3:
			Game.level.boss_trail.add(global_position)
	if act != &"":
		_tick_attack(p, dt)
		return
	_rest -= dt
	var away := gap(p)
	if _rest <= 0.0:
		_choose(p, away)
		return
	var pace: float = numbers.speed[phase - 1]
	if away > float(numbers.stands_within):
		go(p.global_position, pace, dt)
	else:
		facing = facing.slerp(flat_to(p.global_position).normalized(), minf(1.0, dt * 4.0)).normalized()
		move(Vector3.ZERO, dt)


func _choose(p: Player, away: float) -> void:
	var litter := 0
	for q in Game.plushies:
		if q is Litter and not q.dead:
			litter += 1
	var c: Dictionary = numbers.choose
	var pick: StringName
	if phase == 2 and _howl <= 0.0 and litter == 0:
		pick = &"howl"
	elif phase == 3:
		pick = &"frenzy" if _last != &"frenzy" else (&"spin" if away < float(c.spin_within) else &"sweep")
	elif away > float(c.pounce_beyond):
		pick = &"pounce"
	elif away > float(c.near_within):
		pick = &"pounce" if Game.rng.randf() < float(c.pounce_chance) and _last != &"pounce" else &"sweep"
	else:
		var bag: Array[StringName] = [&"sweep", &"sweep", &"slam", &"pounce"]
		if phase == 2:
			bag.append_array([&"spin", &"spin"])
		pick = bag[Game.rng.randi() % bag.size()]
		if pick == _last:
			pick = bag[Game.rng.randi() % bag.size()]
	if pick == &"sweep" and away > float(c.sweep_within):
		pick = &"pounce"
	_last = pick
	_begin(pick, p)


func _begin(id: StringName, p: Player) -> void:
	var n: Dictionary = numbers[id]
	var d := flat_to(p.global_position)
	var quick := 1.0 if phase == 1 else float(numbers.hurry)
	match id:
		&"sweep":
			_left = int(n.swings[phase - 1]) - 1
			_swing(n, d, float(n.windup) * quick)
		&"slam":
			begin_act(id, {windup = float(n.windup) * quick, strike = n.strike, recover = n.recover}, d, &"slam", _arm)
			mark(&"circle", global_position + act_dir * float(n.reach), act_dir, n.radius, 360, act_data.windup)
			Sfx.at(&"growl", global_position, -3.0, 0.8)
		&"pounce":
			begin_act(id, {windup = float(n.windup) * quick, strike = n.strike, recover = n.recover}, d, &"crouch")
			_aim_leap(p, n)
		&"frenzy":
			_left = int(n.count) - 1
			begin_act(id, {windup = float(n.windup), strike = n.strike, recover = n.between}, d, &"crouch")
			_aim_leap(p, numbers.pounce)
		&"spin":
			begin_act(id, {windup = float(n.windup) * quick, strike = n.strike, recover = n.recover}, d, &"spin")
			mark(&"circle", global_position, act_dir, n.radius, 360, act_data.windup)
			Sfx.at(&"heave", global_position, -2.0, 0.7)
		&"howl":
			begin_act(id, {windup = n.windup, strike = n.strike, recover = n.recover}, d, &"howl")


func _swing(n: Dictionary, d: Vector3, windup: float) -> void:
	if not _armless:
		_arm = -_arm
	begin_act(&"sweep", {windup = windup, strike = n.strike, recover = n.recover}, d, &"sweep", _arm)
	mark(&"arc", global_position, act_dir, float(n.reach), n.arc, windup)
	Sfx.at(&"swoosh", global_position, -8.0, 0.6)


func _aim_leap(p: Player, n: Dictionary) -> void:
	_from = global_position
	var lead := p.global_position + p.vel * float(numbers.pounce.lead)
	var r: Rect2 = Game.level.room_rect_at(global_position).grow(-2.5)
	_to = Vector3(clampf(lead.x, r.position.x, r.end.x), 0, clampf(lead.z, r.position.y, r.end.y))
	mark(&"circle", _to, act_dir, n.radius, 360, float(act_data.windup) + float(act_data.strike))
	Sfx.at(&"growl", global_position, -4.0, 1.1)


func _tick_attack(p: Player, dt: float) -> void:
	var was := act
	var ph := tick_act(dt)
	if act == &"":
		_finished(was, p)
		return
	if act in [&"pounce", &"frenzy"]:
		if ph == 1:
			var k := clampf((act_t - float(act_data.windup)) / float(act_data.strike), 0.0, 1.0)
			flying = k < 0.96
			var next := _from.lerp(_to, k)
			vel = Vector3.ZERO
			global_position = next
			rig.hop = sin(k * PI) * 2.6
			if k >= 0.96 and act_data.get("landed", false) == false:
				act_data.landed = true
				_land()
			return
		rig.hop = 0.0
		if ph == 2 and act_data.get("landed", false) == false:
			act_data.landed = true
			_land()
	elif act == &"sweep" and ph == 1:
		vel = act_dir * float(numbers.sweep.step)
	move(vel if act == &"sweep" and ph == 1 else Vector3.ZERO, dt)


func strike() -> void:
	var n: Dictionary = numbers.get(act, {})
	match act:
		&"sweep":
			var got := hit_arc(float(n.reach) - radius, n.arc, n.damage, {knock = n.knock, why = act})
			Fx.swipe(self, n.reach, n.arc, true, act_side)
			Sfx.at(&"swoosh", global_position, 0.0, 0.8)
			if got.size() > 0:
				Sfx.at(&"thump", got[0].global_position)
		&"slam":
			var at := global_position + act_dir * float(n.reach)
			hit_ring(at, n.radius, n.damage, {knock = n.knock, why = act})
			Fx.shockwave(at, n.radius)
			Sfx.at(&"slam", at, 2.0, 0.8)
			Game.camera.kick(0.4, Vector3.DOWN)
		&"spin":
			hit_ring(global_position, n.radius, n.damage, {knock = n.knock, why = act})
			Game.level.knock_candles(global_position, float(n.radius) + float(n.candle_reach), Vector3.ZERO, 360.0)
			Fx.swipe(self, n.radius, 360, true, 1)
			Sfx.at(&"swoosh", global_position, 2.0, 0.65)
			Game.camera.kick(0.35, act_dir)
		&"pounce", &"frenzy":
			_from = global_position
			Sfx.at(&"hop", global_position, -2.0, 0.6)
		&"howl":
			_howl = n.every
			Sfx.at(&"howl", global_position, 3.0)
			Game.camera.kick(0.35, Vector3.UP)
			Game.level.call_litter(int(n.count))


func _land() -> void:
	flying = false
	rig.hop = 0.0
	rig.jolt(5.0)
	var n: Dictionary = numbers.pounce
	var hurt: float = n.damage if act == &"pounce" else numbers.frenzy.damage
	hit_ring(global_position, n.radius, hurt, {knock = n.knock, why = act})
	Fx.shockwave(global_position, n.radius)
	Sfx.at(&"slam", global_position, 1.0, 0.9)
	Game.camera.kick(0.38, Vector3.DOWN)


func _finished(id: StringName, p: Player) -> void:
	if id == &"sweep" and _left > 0 and gap(p) < float(numbers.sweep.again_within):
		_left -= 1
		_swing(numbers.sweep, flat_to(p.global_position), float(numbers.sweep.again) if phase == 1 else float(numbers.sweep.again_hurried))
		return
	if id == &"frenzy" and _left > 0:
		_left -= 1
		begin_act(&"frenzy", {windup = numbers.frenzy.windup, strike = numbers.frenzy.strike, recover = numbers.frenzy.between}, flat_to(p.global_position), &"crouch")
		_aim_leap(p, numbers.pounce)
		return
	_rest = numbers.rest[phase - 1]
	if id == &"frenzy":
		_rest = numbers.frenzy.recover
		rig.play(&"reel")
		rig.clip_t = 1.0
		stun = _rest


func home_rect() -> Rect2:
	return Game.level.room_rect_at(global_position).grow(-4.0)


## The last rip.
func torn(by: Player) -> void:
	held = false
	knock = by.facing * 2.0
	Game.stats.kills += 1
	rig.loose = false
	loose = false
	dead = true
	_unmark()
	collision_layer = 0
	heart_taken.emit()


func _lie(dt: float) -> void:
	_dead_for += dt
	rig.limp = minf(1.0, _dead_for / 1.6)
	rig.lie_flat()
	_dress_statuses(dt * 0.4)
	move(Vector3.ZERO, dt)

class_name Plush
extends CharacterBody3D
## Everyone in the game. One body, one way of being hurt, soaked, burned, unravelled and emptied.

signal died(who: Plush)

enum Team { SCRAP, ATTIC }

var kind: StringName = &"scrap"
var team := Team.ATTIC
var size := 1.0
var radius := 0.42
var weight := 1.0
var max_stuffing := 100.0
var stuffing := 100.0
var rig: PlushRig
var stitches := {}

var unravel := 0.0
var soak := 0.0
var burn := 0.0
var stun := 0.0
var immune := 0.0
var knock := Vector3.ZERO
var vel := Vector3.ZERO
var facing := Vector3(1, 0, 1).normalized()
var dead := false
var loose := false
## In the air: passes over other toys and can't be reached.
var flying := false
var accel := 0.0
var turn := 0.0

## The attack in progress, if any.
var act: StringName
var act_slot: StringName
var act_t := 0.0
var act_dir := Vector3.FORWARD
var act_data := {}
var act_fired := false
var act_side := 1

var _burn_spread := 0.0
var _dead_for := 0.0
var _thread: ThreadTrail
var _flames: Node3D
var _step := 0.0
var _shadow: MeshInstance3D


func setup(body: StringName, wear: Dictionary, scale_: float, radius_: float) -> void:
	kind = body
	accel = Balance.data.body.accel
	turn = Balance.data.body.turn
	size = scale_
	radius = radius_
	rig = PlushRig.make(body, wear)
	rig.scale = Vector3.ONE * size
	rig.heavy = size
	add_child(rig)
	for s in PlushRig.SLOTS:
		stitches[s] = float(Balance.data.stitches.max)
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(radius * 2.0 + 0.2, 1.3 * size)
	var shape := CollisionShape3D.new()
	shape.shape = cap
	shape.position.y = cap.height / 2.0
	add_child(shape)
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_shadow = Fx.contact_shadow(radius * 2.9)
	add_child(_shadow)
	Game.plushies.append(self)


func _exit_tree() -> void:
	Game.plushies.erase(self)


func fraction() -> float:
	return stuffing / max_stuffing


func centre() -> Vector3:
	return global_position + Vector3(0, 0.62 * size + rig.hop, 0)


func flat_to(p: Vector3) -> Vector3:
	var d := p - global_position
	d.y = 0.0
	return d


## How far apart two bodies are, edge to edge.
func gap(o: Plush) -> float:
	return flat_to(o.global_position).length() - radius - o.radius


# ------------------------------------------------------------- being hurt

func leak_rate() -> float:
	return 0.0


func can_be_soaked() -> bool:
	return true


func hittable() -> bool:
	return not dead and immune <= 0.0


## Returns true if it landed. opts: knock, stun, unravel, soaked_factor.
func take_hit(amount: float, from: Vector3, opts := {}) -> bool:
	if not hittable():
		return false
	if soak > 0.0 and opts.has("soaked_factor"):
		amount *= float(opts.soaked_factor)
	var dir := -flat_to(from).normalized()
	knock += dir * float(opts.get("knock", 0.0)) / weight
	if opts.get("stun", 0.0) > 0.0:
		daze(opts.stun)
	if opts.get("unravel", 0) > 0:
		start_unravel()
	# Enough to feel the blow. The bigger the toy, the fainter, or a fast arm would make it strobe.
	rig.flash = 0.6 / size
	rig.jolt(minf(4.5, 1.6 + amount * 0.10), Vector2(randf_range(-1, 1), -1.0) * minf(3.0, 0.8 + amount * 0.06) / sqrt(weight))
	Fx.burst(&"stuffing", centre() + dir * radius * 0.5, clampi(int(amount * 0.7) + 2, 3, 22), dir * 2.0)
	was_hit(amount, from)
	lose(amount, true, opts.get("why", kind))
	return true


func was_hit(_amount: float, _from: Vector3) -> void:
	pass


func daze(seconds: float) -> void:
	stun = maxf(stun, seconds)
	if act != &"":
		end_act()


## Stuffing leaves, by any route.
func lose(amount: float, _hit := false, _why: StringName = &"leak") -> void:
	if dead or amount <= 0.0:
		return
	stuffing = maxf(0.0, stuffing - amount)
	if stuffing <= 0.0:
		die()


func gain(amount: float) -> void:
	stuffing = minf(max_stuffing, stuffing + amount)


func start_unravel() -> void:
	if unravel <= 0.0:
		Sfx.at(&"snap", global_position, -8.0)
	unravel = Balance.data.status.unravel_time


func soak_through() -> void:
	if burn > 0.0:
		burn = 0.0
		Sfx.at(&"hiss", global_position, -4.0)
	if can_be_soaked():
		soak = Balance.data.status.soak_time


func ignite() -> void:
	if dead or soak > 0.0 or immune > 0.0:
		return
	if burn <= 0.0:
		Sfx.at(&"ignite", global_position, -3.0)
	burn = Balance.data.status.burn_time


func die() -> void:
	if dead:
		return
	dead = true
	end_act()
	stun = 0.0
	burn = 0.0
	unravel = 0.0
	loose = false
	rig.loose = false
	collision_layer = 0
	Fx.burst(&"stuffing", centre(), int(22 * size), Vector3.UP * 1.5)
	died.emit(self)


# ------------------------------------------------------------- every tick

func tick_body(dt: float) -> void:
	var s: Dictionary = Balance.data.status
	immune = maxf(0.0, immune - dt)
	stun = maxf(0.0, stun - dt)
	soak = maxf(0.0, soak - dt)
	knock = knock.move_toward(Vector3.ZERO, dt * float(Balance.data.body.knock_fade))
	if not dead:
		var leak := leak_rate()
		if unravel > 0.0:
			unravel -= dt
			leak = maxf(leak, s.base_leak) * float(s.unravel_factor)
		lose(leak * dt, false, &"unravel" if unravel > 0.0 else &"leak")
		if burn > 0.0:
			burn -= dt
			lose(float(s.burn_dps) * dt, false, &"burn")
			_burn_spread -= dt
			if _burn_spread <= 0.0:
				_burn_spread = s.burn_spread_every
				for p in Game.plushies:
					if p != self and not p.dead and p.burn <= 0.0 and gap(p) < float(s.burn_spread_gap):
						p.ignite()
		if Game.level and Game.level.is_wet(global_position) and not flying:
			soak_through()
	_dress_statuses(dt)


func _dress_statuses(dt: float) -> void:
	rig.fill = move_toward(rig.fill, 0.0 if dead else fraction(), dt * 1.6)
	rig.soaked = move_toward(rig.soaked, 1.0 if soak > 0.0 else 0.0, dt * 4.0)
	rig.burning = move_toward(rig.burning, 1.0 if burn > 0.0 else 0.0, dt * 4.0)
	if burn > 0.0 and _flames == null:
		_flames = Fx.body_flames(size)
		add_child(_flames)
	if _flames:
		_flames.visible = rig.burning > 0.02
		_flames.set_instance_shader_parameter(&"heat", rig.burning)
	if unravel > 0.0 and _thread == null:
		_thread = ThreadTrail.new()
		add_child(_thread)
	if _thread:
		_thread.active = unravel > 0.0
	if soak > 0.0 and randf() < dt * 9.0:
		Fx.burst(&"drip", centre(), 1, Vector3.ZERO)


func move(wish: Vector3, dt: float) -> void:
	if soak > 0.0:
		wish *= 1.0 - float(Balance.data.status.soak_slow)
	if stun > 0.0 or dead:
		wish = Vector3.ZERO
	vel = vel.move_toward(wish, accel * dt)
	velocity = vel + knock
	if not flying and not dead:
		velocity += _crowd()
	move_and_slide()
	global_position.y = 0.0
	if Game.level and not flying and (vel + knock).length() > float(Balance.data.candle.topple_speed):
		Game.level.brush(self, vel + knock)
	rig.speed = vel.length() / sqrt(size) if not flying else 0.0
	var yaw := atan2(facing.x, facing.z)
	rig.rotation.y = lerp_angle(rig.rotation.y, yaw, minf(1.0, dt * turn))
	if rig.speed > 0.5:
		_step += vel.length() * dt
		if _step > 0.95 * size:
			_step = 0.0
			footstep()


func footstep() -> void:
	Sfx.at(&"step_wet" if soak > 0.0 else &"step", global_position, -17.0 + 5.0 * (size - 1.0), 1.25 - 0.3 * size)


## Toys are soft: they squash past each other instead of colliding.
func _crowd() -> Vector3:
	var push := Vector3.ZERO
	var b: Dictionary = Balance.data.body
	for p in Game.plushies:
		if p == self or p.dead or p.flying:
			continue
		var d := global_position - p.global_position
		d.y = 0.0
		var want := (radius + p.radius) * float(b.crowd_gap)
		var l := d.length()
		if l < want:
			push += (d / l if l > 0.01 else Vector3(1, 0, 0)) * (want - l) * float(b.crowd_push) * p.weight / (weight + p.weight)
	return push


# ------------------------------------------------------------- attacks

func begin_act(id: StringName, data: Dictionary, dir: Vector3, clip: StringName, side := 1, slot: StringName = &"") -> void:
	act = id
	act_slot = slot
	act_data = data
	act_t = 0.0
	act_fired = false
	act_side = side
	if dir.length() > 0.01:
		act_dir = dir.normalized()
		facing = act_dir
	rig.play(clip, side)


## Moves the attack along. Returns its phase: 0 wind-up, 1 strike, 2 recovery.
func tick_act(dt: float) -> int:
	act_t += dt
	var w: float = act_data.get("windup", 0.1)
	var s: float = act_data.get("strike", 0.1)
	var r: float = act_data.get("recover", 0.1)
	if act_t < w:
		rig.clip_t = act_t / w
		return 0
	if not act_fired:
		act_fired = true
		strike()
		if act == &"":
			return 2
	if act_t < w + s:
		rig.clip_t = 1.0 + (act_t - w) / s
		return 1
	if act_t < w + s + r:
		rig.clip_t = 2.0 + (act_t - w - s) / r
		return 2
	end_act()
	return 2


## The moment an attack lands. Each toy decides what its attacks do.
func strike() -> void:
	pass


func end_act() -> void:
	act = &""
	rig.clip = &""
	flying = false
	rig.hop = 0.0


## Everything this toy could hurt.
func foes() -> Array[Plush]:
	return Game.plushies.filter(func(p: Plush) -> bool: return p.team != team and p.hittable())


func hit_arc(reach: float, degrees: float, damage: float, opts := {}) -> Array[Plush]:
	var got: Array[Plush] = []
	for p in foes():
		var d := flat_to(p.global_position)
		if d.length() - p.radius > reach:
			continue
		var close := d.length() < radius + p.radius + float(Balance.data.body.touching)
		if close or rad_to_deg(act_dir.angle_to(d.normalized())) <= degrees / 2.0:
			if p.take_hit(damage, global_position, opts):
				got.append(p)
	if Game.level:
		Game.level.knock_candles(global_position, reach * float(Balance.data.candle.swing_share), act_dir, degrees)
	return got


func hit_ring(at: Vector3, r: float, damage: float, opts := {}) -> Array[Plush]:
	var got: Array[Plush] = []
	for p in foes():
		var d := p.global_position - at
		d.y = 0.0
		if d.length() - p.radius <= r and p.take_hit(damage, at if d.length() > 0.3 else global_position, opts):
			got.append(p)
	if Game.level:
		Game.level.knock_candles(at, r * float(Balance.data.candle.swing_share), Vector3.ZERO, 360.0)
	return got


## A beat of water in a cone: soaks, shoves and puts out fire. The elephant's head does this on anyone.
func spray_cone(reach: float, degrees: float, damage: float, push := 1.0) -> void:
	for p in foes():
		var d := flat_to(p.global_position)
		if d.length() - p.radius < reach and (rad_to_deg(act_dir.angle_to(d.normalized())) < degrees / 2.0 or d.length() < radius + p.radius):
			p.soak_through()
			p.knock += act_dir * push / p.weight
			p.lose(damage, false, &"spray")
			p.rig.jolt(0.3)
			p.sprayed(damage)
	if Game.level:
		Game.level.douse(global_position, act_dir, reach, degrees)


func sprayed(_damage: float) -> void:
	pass

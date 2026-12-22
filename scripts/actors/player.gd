class_name Player
extends Plush
## Scrap. Turns mouse and keys into movement and attacks, leaks, rips and sews.

enum Mode { FREE, RIP, SEW, HELD }
enum Hold { NONE, WALK, CHASE, STAND }

const ARMS: Array[StringName] = [&"arm_r", &"arm_l"]
const ARM_KEYS: Array[StringName] = [&"arm_right", &"arm_left"]
const MASH: Array[StringName] = [&"arm_right", &"arm_left", &"head", &"legs", &"use", &"move_up", &"move_down", &"move_left", &"move_right"]

var mode := Mode.FREE
var mouse := Vector2(960, 540)
var cool := {&"head": 0.0, &"arm_l": 0.0, &"arm_r": 0.0, &"legs": 0.0}
## The part under Scrap's feet, if there is one.
var over: DroppedPart
## The part being sewn on. It stays the same one however many lie underfoot.
var sewing: DroppedPart
var sew_t := 0.0
var sew_slot: StringName
var rip_target: Enemy
var holder: Enemy
var mash := 0
var safe := false
## Set once the heart is sewn in: nothing leaks any more.
var whole := false
## The fight is over and only the last stitch is left: Scrap may run low, but not out.
var mercy := false

var _hold: Array[Hold] = [Hold.NONE, Hold.NONE]
var _prey: Array[Plush] = [null, null]
var _use_spent := false
var _rip_t := 0.0
var _torn := false
var _freeze := 0
var _combo := 0
var _combo_left := 0.0
var _struck: Array[Plush] = []
var _trail_from := Vector3(9999, 0, 0)
var _stitch_beat := 0.0
var _spray_beat := 0.0
var _below := false
var _nav_dir := Vector3.ZERO
var _nav_left := 0.0


func _ready() -> void:
	team = Team.SCRAP
	var b: Dictionary = Balance.data.player
	max_stuffing = b.max_stuffing
	stuffing = max_stuffing
	setup(&"scrap", {&"arm_l": &"scrap_stump"}, 1.0, b.radius)
	accel = b.accel
	Game.player = self


func _input(e: InputEvent) -> void:
	if e is InputEventMouse:
		mouse = (e as InputEventMouse).position


func leak_rate() -> float:
	return 0.0 if safe or whole or Game.cutscene else float(Balance.data.player.leak)


func can_be_soaked() -> bool:
	return rig.parts[&"legs"] != &"elephant_legs"


func lose(amount: float, hit := false, why: StringName = &"leak") -> void:
	if whole:
		return
	if mercy:
		amount = minf(amount, maxf(0.0, stuffing - 1.0))
	Game.stats.spilled += minf(amount, stuffing)
	Game.stats.why[why] = Game.stats.why.get(why, 0.0) + amount
	super(amount, hit, why)
	Game.stats.lowest = minf(Game.stats.lowest, stuffing)
	if stuffing < 40.0 and not _below:
		_below = true
		Game.stats.lows += 1
	elif stuffing > 45.0:
		_below = false


func _physics_process(dt: float) -> void:
	if dead:
		_dead_for += dt
		rig.limp = minf(1.0, _dead_for / 0.9)
		_dress_statuses(dt)
		move(Vector3.ZERO, dt)
		return
	tick_body(dt)
	if dead:
		return
	if stuffing > 45.0:
		_below = false
	for s: StringName in cool:
		cool[s] = maxf(0.0, cool[s] - dt)
	_combo_left -= dt
	_nav_left -= dt
	if Game.cutscene:
		if act != &"":
			end_act()
		_hold = [Hold.NONE, Hold.NONE]
		move(Vector3.ZERO, dt)
		return
	if not Input.is_action_pressed(&"use"):
		_use_spent = false
	over = _part_underfoot()
	match mode:
		Mode.FREE:
			_tick_free(dt)
		Mode.RIP:
			_tick_rip(dt)
		Mode.SEW:
			_tick_sew(dt)
		Mode.HELD:
			_tick_held(dt)
	_leave_trail()


# ------------------------------------------------------------- aiming

## Where the mouse points on the ground.
func aim() -> Vector3:
	var c := Game.camera
	if c == null:
		return global_position + facing
	var o := c.project_ray_origin(mouse)
	var d := c.project_ray_normal(mouse)
	if absf(d.y) < 0.001:
		return global_position + facing
	return o + d * ((0.3 - o.y) / d.y)


## The enemy under the mouse, with a little forgiveness.
func hover() -> Plush:
	var c := Game.camera
	if c == null:
		return null
	var o := c.project_ray_origin(mouse)
	var d := c.project_ray_normal(mouse)
	var best: Plush = null
	var closest := 1.0
	var kind_: Array = Balance.data.player.mouse_forgives
	for p in Game.plushies:
		if p.team == team or p.dead:
			continue
		var to := p.centre() - o
		var miss := (to - d * to.dot(d)).length() / (p.radius * float(kind_[0]) + float(kind_[1]))
		if miss < closest:
			closest = miss
			best = p
	return best


# ------------------------------------------------------------- moving and fighting

func _tick_free(dt: float) -> void:
	if stun > 0.0:
		move(Vector3.ZERO, dt)
		return
	if Input.is_action_just_pressed(&"use") and _try_rip():
		return
	if Input.is_action_pressed(&"use") and not _use_spent and over and act == &"":
		_start_sew()
		return
	var wish := _wish()
	if Input.is_action_pressed(&"head"):
		use_part(&"head", flat_to(aim()))
	if Input.is_action_just_pressed(&"legs"):
		use_part(&"legs", wish if wish.length() > 0.1 else flat_to(aim()))
	if act != &"":
		var phase := tick_act(dt)
		if act_data.has("distance") and phase == 1 and act != &"":
			_travel(dt)
			return
		if act == &"stomp" and phase == 0:
			flying = true
		if act == &"spray" and phase == 1:
			_spray_beat -= dt
			if _spray_beat <= 0.0:
				_spray_beat = act_data.beat
				spray_cone(act_data.reach, act_data.arc, float(act_data.damage) * float(act_data.beat) / float(act_data.strike), act_data.knock)
		wish *= float(Balance.data.player.act_speed)
	elif wish.length() > 0.1:
		facing = wish.normalized()
	move(wish * float(Balance.data.player.speed), dt)


## Movement from the keys, or from whatever the mouse is holding on to.
func _wish() -> Vector3:
	var k := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var keys := k.length() > 0.2
	# The camera looks along -X-Z, so "up" on the screen is that way on the ground.
	var wish := (Vector3(1, 0, -1) * k.x + Vector3(1, 0, 1) * k.y).normalized() if keys else Vector3.ZERO
	var stand := Input.is_action_pressed(&"stand")
	for i in 2:
		if Input.is_action_just_pressed(ARM_KEYS[i]):
			_prey[i] = hover()
			if _prey[i]:
				_hold[i] = Hold.CHASE
			else:
				_hold[i] = Hold.WALK if i == 0 and not keys and not stand else Hold.STAND
		elif not Input.is_action_pressed(ARM_KEYS[i]):
			_hold[i] = Hold.NONE
		# Keys and Shift overrule the mouse only while they are down. Let go, and it takes over again.
		match Hold.STAND if (keys or stand) and _hold[i] != Hold.NONE else _hold[i]:
			Hold.STAND:
				use_part(ARMS[i], flat_to(aim()))
			Hold.WALK:
				if flat_to(aim()).length() > 0.35:
					wish = _toward(aim())
			Hold.CHASE:
				var p := _prey[i]
				if not is_instance_valid(p) or p.dead:
					_prey[i] = _nearest(Balance.data.player.next_target_within)
					if _prey[i] == null:
						_hold[i] = Hold.NONE
				elif gap(p) <= reach_of(ARMS[i]) * float(Balance.data.player.strike_within):
					use_part(ARMS[i], flat_to(p.global_position))
				elif not keys:
					wish = _toward(p.global_position)
	return wish


## Walk round furniture instead of into it.
func _toward(goal: Vector3) -> Vector3:
	if _nav_left <= 0.0:
		_nav_left = 0.12
		_nav_dir = Game.level.nav.step(global_position, goal) if Game.level else flat_to(goal).normalized()
	return _nav_dir


func _nearest(within: float) -> Plush:
	var best: Plush = null
	for p in Game.plushies:
		if p.team != team and not p.dead and gap(p) < within:
			within = gap(p)
			best = p
	return best


func reach_of(slot: StringName) -> float:
	var d: Dictionary = Balance.data.acts[Parts.info(rig.parts[slot]).act]
	return float(d.get("reach", 1.5)) + float(d.get("radius", 0.0)) * float(Balance.data.player.ring_reach)


func ready_to_use(slot: StringName) -> bool:
	if cool[slot] > 0.0 or mode != Mode.FREE or stun > 0.0:
		return false
	if act == &"":
		return true
	# The end of a swing can be cut short by anything, and a dodge can cut short a wind-up.
	var done := float(act_data.get("windup", 0.0)) + float(act_data.get("strike", 0.0))
	return act_t >= done or (slot == &"legs" and act_slot != &"legs" and act_t < float(act_data.get("windup", 0.0)))


func use_part(slot: StringName, dir: Vector3) -> bool:
	if not ready_to_use(slot):
		return false
	var id: StringName = rig.parts[slot]
	var a: StringName = Parts.info(id).act
	var d: Dictionary = Balance.data.acts[a]
	cool[slot] = d.cooldown
	if a == &"none":
		return false
	if act != &"":
		end_act()
	var clip := a
	if a == &"combo":
		_combo = (_combo + 1) % 3 if _combo_left > 0.0 else 0
		_combo_left = d.window
		clip = [&"combo_a", &"combo_b", &"combo_c"][_combo]
	if dir.length() < 0.05:
		dir = facing
	if d.has("arc") or d.has("radius"):
		dir = _assist(dir.normalized(), float(d.get("reach", 2.0)) + float(Balance.data.player.aim_bend_reach)) if slot != &"legs" else dir
	begin_act(a, d, dir, clip, 1 if slot == &"arm_r" else -1, slot)
	immune = maxf(immune, float(d.get("immune", 0.0)))
	_struck.clear()
	Sfx.at({&"slap": &"swish", &"jab": &"swish", &"slam": &"heave", &"sweep": &"swoosh", &"combo": &"swoosh", &"butt": &"swish", &"shriek": &"inhale",
		&"bite": &"inhale", &"spray": &"inhale", &"dodge": &"roll", &"hop": &"hop", &"barge": &"heave", &"stomp": &"hop"}[a], global_position, -9.0)
	return true


## Bend a swing towards an enemy that is nearly in line with it.
func _assist(dir: Vector3, reach: float) -> Vector3:
	var best := dir
	var score: float = Balance.data.player.aim_bend
	for p in Game.plushies:
		if p.team == team or p.dead or gap(p) > reach:
			continue
		var to := flat_to(p.global_position).normalized()
		if to.dot(dir) > score:
			score = to.dot(dir)
			best = to
	return best


func strike() -> void:
	var d := act_data
	var slot := act_slot
	var stop: Dictionary = Balance.data.hit_stop
	var o := {knock = d.get("knock", 0.0), stun = d.get("stun", 0.0), unravel = d.get("unravel", 0)}
	if d.has("soaked_factor"):
		o.soaked_factor = d.soaked_factor
	var got: Array[Plush] = []
	match act:
		&"slap", &"jab", &"sweep", &"butt", &"combo":
			var hurt: float = d.damage
			var last: bool = act == &"combo" and _combo == 2
			if last:
				hurt *= float(d.finisher)
			got = hit_arc(d.reach, d.arc, hurt, o)
			Fx.swipe(self, d.reach, d.arc, act == &"combo", act_side)
			if got.size() > 0:
				var big := act == &"sweep" or act == &"combo" or act == &"butt"
				Sfx.at(&"thump" if big else &"pat", got[0].global_position, -3.0 if big else -7.0)
				Game.hit_stop(int(stop.heavy if big else stop.light))
				Game.camera.kick(0.10 if big else 0.04, act_dir)
		&"slam":
			var at := global_position + act_dir * float(d.reach)
			got = hit_ring(at, d.radius, d.damage, o)
			Fx.shockwave(at, d.radius)
			Sfx.at(&"slam", at, 0.0)
			Game.camera.kick(0.30, Vector3.DOWN)
			Game.hit_stop(int(stop.slam) if got.size() > 0 else 1)
			rig.jolt(2.0)
		&"shriek":
			for p in foes():
				if gap(p) < float(d.radius):
					p.daze(d.stun)
					p.rig.jolt(2.0)
			Fx.ring(global_position, d.radius, Color(0.95, 0.75, 0.85))
			Sfx.at(&"shriek", global_position, 0.0)
			Game.camera.kick(0.18, Vector3.UP)
		&"bite":
			var best: Plush = null
			var near: float = d.reach
			for p in foes():
				var to := flat_to(p.global_position)
				if gap(p) < near and (rad_to_deg(act_dir.angle_to(to.normalized())) < float(d.arc) / 2.0 or gap(p) < float(d.touch)):
					near = gap(p)
					best = p
			if best and best.take_hit(d.damage, global_position, o):
				gain(d.restore)
				Fx.fly_fluff(best.centre(), self, 5)
				Game.hit_stop(int(stop.bite))
				Game.camera.kick(0.22, act_dir)
				Sfx.at(&"tear", best.global_position, -6.0, 1.3)
			Sfx.at(&"bite", global_position, -2.0)
		&"spray":
			_spray_beat = 0.0
			Sfx.at(&"spray", global_position, -3.0)
			Fx.stream(self, act_dir, d.reach, d.strike)
		&"hop":
			flying = true
		&"stomp":
			flying = false
			hit_ring(global_position, d.radius, d.damage, o)
			Fx.shockwave(global_position, d.radius)
			Sfx.at(&"slam", global_position, -1.0, 0.85)
			Game.camera.kick(0.28, Vector3.DOWN)
	spend(slot, d.cost)


## Dodges, hops and barges carry Scrap along.
func _travel(dt: float) -> void:
	var k := clampf((act_t - float(act_data.windup)) / float(act_data.strike), 0.0, 1.0)
	var pace := float(act_data.distance) / float(act_data.strike) * (1.35 - 0.7 * k)
	if act == &"hop":
		rig.hop = sin(k * PI) * 1.7
	elif act == &"stomp":
		rig.hop = 0.0
		pace = 0.0
	vel = act_dir * pace
	move(vel, dt)
	if act == &"barge":
		for p in foes():
			if p not in _struck and gap(p) < float(act_data.touch):
				_struck.append(p)
				if p.take_hit(act_data.damage, global_position, {knock = act_data.knock, stun = act_data.stun}):
					Sfx.at(&"thump", p.global_position, -1.0)
					Game.hit_stop(int(Balance.data.hit_stop.barge))
					Game.camera.kick(0.2, act_dir)


func end_act() -> void:
	super()
	rig.hop = 0.0


# ------------------------------------------------------------- wear and tear

## Using a part, or being hit in it, loosens its stitches.
func spend(slot: StringName, amount: float) -> void:
	var id: StringName = rig.parts.get(slot, &"")
	if amount <= 0.0 or Parts.is_bare(id) or Parts.info(id).get("eternal", false):
		return
	stitches[slot] = maxf(0.0, stitches[slot] - amount)
	if stitches[slot] <= 0.0:
		fall_off(slot)


func fall_off(slot: StringName) -> void:
	var id: StringName = rig.parts[slot]
	var side := Vector3(-facing.z, 0, facing.x) * (1.0 if slot == &"arm_r" else -1.0)
	var p := DroppedPart.drop(id, 0.0, centre(), side * 2.5 + Vector3.UP * 3.5)
	p.spent = true
	rig.set_part(slot, Parts.bare(slot))
	stitches[slot] = float(Balance.data.stitches.max)
	Game.stats.lost += 1
	Sfx.at(&"snap", global_position, 1.0)
	Sfx.at(&"squeak", global_position, -8.0, 0.7)
	Fx.burst(&"thread", centre(), 10, Vector3.UP * 2.0)
	Fx.burst(&"stuffing", centre(), 8, side)
	Game.camera.kick(0.16, side)
	if Game.main and Game.main.hud:
		Game.main.hud.part_lost(slot, id)


func was_hit(amount: float, _from: Vector3) -> void:
	immune = maxf(immune, float(Balance.data.player.hurt_immune))
	Game.camera.kick(0.12 + amount * 0.012, -flat_to(_from).normalized())
	Sfx.at(&"hurt", global_position, -3.0)
	if amount >= float(Balance.data.hit_stop.hurt_from):
		Game.hit_stop(int(Balance.data.hit_stop.hurt))
	if mode == Mode.SEW:
		_stop_sew()
		_use_spent = true
		Sfx.at(&"snap", global_position, -4.0)
	var worn: Array[StringName] = []
	for s in PlushRig.SLOTS:
		if not Parts.is_bare(rig.parts[s]):
			worn.append(s)
	if worn.size() > 0:
		var b: Dictionary = Balance.data.stitches
		spend(worn[Game.rng.randi() % worn.size()], float(b.hit_base) + amount * float(b.hit_per_damage))


func daze(seconds: float) -> void:
	super(seconds)
	if mode == Mode.SEW:
		_stop_sew()


func die() -> void:
	super()
	mode = Mode.FREE
	holder = null
	Sfx.at(&"come_apart", global_position, 0.0)
	Game.end_hit_stop()
	if Game.main:
		Game.main.player_died()


## Back at the checkpoint in the same parts, held on by half the stitches.
func revive(at: Vector3) -> void:
	dead = false
	_dead_for = 0.0
	stuffing = max_stuffing
	collision_layer = 2
	global_position = at
	vel = Vector3.ZERO
	knock = Vector3.ZERO
	rig.limp = 0.0
	rig.fill = 1.0
	rig.jolt(3.0)
	calm()
	immune = Balance.data.player.restart_immune
	for s in PlushRig.SLOTS:
		cool[s] = 0.0
		stitches[s] = float(Balance.data.player.restart_stitches) if not Parts.is_bare(rig.parts[s]) else float(Balance.data.stitches.max)


## Nothing burning, dripping or unravelling, and nothing half done.
func calm() -> void:
	burn = 0.0
	soak = 0.0
	unravel = 0.0
	stun = 0.0
	if act != &"":
		end_act()
	mode = Mode.FREE
	rig.clip = &""


# ------------------------------------------------------------- rip

func loose_in_reach() -> Enemy:
	var best: Enemy = null
	var near: float = Balance.data.rip.reach
	for p in Game.plushies:
		if p is Enemy and p.loose and not p.dead and not p.flying and gap(p) < near:
			near = gap(p)
			best = p
	return best


func _try_rip() -> bool:
	var p := loose_in_reach()
	if p == null:
		return false
	if act != &"":
		end_act()
	mode = Mode.RIP
	rip_target = p
	_rip_t = 0.0
	_torn = false
	_use_spent = true
	p.held = true
	p.end_act()
	immune = 2.0
	rig.play(&"rip")
	Sfx.at(&"strain", global_position, -2.0)
	Game.camera.lean_in(p.global_position)
	return true


func _tick_rip(dt: float) -> void:
	var r: Dictionary = Balance.data.rip
	_rip_t += dt
	immune = maxf(immune, 0.2)
	if is_instance_valid(rip_target):
		var d := flat_to(rip_target.global_position)
		if d.length() > 0.05:
			facing = d.normalized()
			if not _torn:
				var want := rip_target.global_position - facing * (radius + rip_target.radius) * 0.92
				want.y = 0.0
				global_position = global_position.lerp(want, minf(1.0, dt * 16.0))
				rip_target.facing = -facing
				rip_target.rig.jolt(sin(_rip_t * 60.0) * 0.5, Vector2(sin(_rip_t * 47.0), 0) * 0.6)
	if _rip_t < float(r.tear_at):
		rig.clip_t = 0.8 + 0.8 * _rip_t / float(r.tear_at)
	else:
		if not _torn:
			_torn = true
			_tear()
			# Let it burst first, then stop the world with everything in the air.
			_freeze = int(r.freeze_after)
		elif _freeze > 0:
			_freeze -= 1
			if _freeze == 0:
				Game.hit_stop(int(r.freeze), 0.02)
		rig.clip_t = minf(2.4, 1.6 + 0.8 * (_rip_t - float(r.tear_at)) / 0.2)
	move(Vector3.ZERO, dt)
	if _rip_t >= float(r.time):
		mode = Mode.FREE
		rig.clip = &""
		immune = r.immune_after


func _tear() -> void:
	if not is_instance_valid(rip_target):
		return
	Game.stats.rips += 1
	var at := rip_target.centre()
	rip_target.torn(self)
	gain(Balance.data.fluff.rip_gain)
	Fx.fly_fluff(at, self, 8)
	Fx.burst(&"gush", at, 44, Vector3.UP)
	Fx.burst(&"stuffing", at, 24, -facing * 2.5 + Vector3.UP * 2.0)
	Fx.burst(&"stuffing", at, 24, Vector3.UP * 4.0)
	Fx.burst(&"thread", at, 14, Vector3.UP * 3.0)
	Fx.burst(&"button", at, 4, Vector3.UP * 3.0)
	Sfx.at(&"tear", at, 3.0)
	Sfx.at(&"squeak", at, -4.0, 1.25)
	Game.camera.kick(0.55, -facing)
	Game.camera.punch(-3.2)
	rig.jolt(-3.0, Vector2(0, 2.0))


# ------------------------------------------------------------- sew

func _part_underfoot() -> DroppedPart:
	var best: DroppedPart = null
	var near: float = Balance.data.sew.reach
	for n in get_tree().get_nodes_in_group(&"dropped"):
		var p := n as DroppedPart
		var d := flat_to(p.global_position).length()
		if p.can_sew() and d < near:
			near = d
			best = p
	return best


## Arms go on an empty shoulder first, then replace whichever is more worn.
func slot_for(id: StringName) -> StringName:
	var s: StringName = Parts.info(id).slot
	if s != &"arm":
		return s
	for side: StringName in [&"arm_l", &"arm_r"]:
		if Parts.is_bare(rig.parts[side]):
			return side
	if Parts.info(rig.parts[&"arm_l"]).get("eternal", false):
		return &"arm_r"
	if Parts.info(rig.parts[&"arm_r"]).get("eternal", false):
		return &"arm_l"
	return &"arm_l" if stitches[&"arm_l"] <= stitches[&"arm_r"] else &"arm_r"


func _start_sew() -> void:
	mode = Mode.SEW
	sew_t = 0.0
	sewing = over
	sew_slot = slot_for(over.id)
	_stitch_beat = 0.0
	rig.play(&"sew")
	facing = flat_to(over.global_position).normalized() if flat_to(over.global_position).length() > 0.2 else facing


func _stop_sew() -> void:
	mode = Mode.FREE
	sewing = null
	sew_t = 0.0
	rig.clip = &""


func _tick_sew(dt: float) -> void:
	if not Input.is_action_pressed(&"use") or stun > 0.0 or not is_instance_valid(sewing) or not sewing.can_sew() or flat_to(sewing.global_position).length() > float(Balance.data.sew.reach) + float(Balance.data.sew.slack):
		_stop_sew()
		return
	over = sewing
	# While sewing an arm, the other mouse button moves it to that shoulder.
	if Parts.info(sewing.id).slot == &"arm":
		for i in 2:
			if Input.is_action_just_pressed(ARM_KEYS[i]):
				sew_slot = ARMS[i]
	sew_t += dt
	_stitch_beat -= dt
	if _stitch_beat <= 0.0:
		_stitch_beat = 0.19
		Sfx.at(&"stitch", global_position, -5.0)
		Fx.burst(&"thread", centre(), 1, Vector3.UP)
	rig.clip_t = 1.0 + absf(sin(sew_t * 16.0))
	move(Vector3.ZERO, dt)
	if sew_t >= float(Balance.data.sew.time):
		_use_spent = true
		var p := sewing
		_stop_sew()
		if p.id == &"heart":
			p.taken()
			Game.main.heart_sewn()
			return
		wear(sew_slot, p.id, p.stitches)
		p.taken()
		Game.stats.sewn += 1


func wear(slot: StringName, id: StringName, st: float) -> void:
	var old: StringName = rig.parts[slot]
	if not Parts.is_bare(old):
		DroppedPart.drop(old, stitches[slot], centre(), Vector3(-facing.x, 0, -facing.z) * 2.6 + Vector3.UP * 2.5)
	rig.set_part(slot, id)
	stitches[slot] = st
	cool[slot] = float(Balance.data.sew.ready_after)
	rig.jolt(-2.5)
	rig.glow = 1.0
	create_tween().tween_property(rig, "glow", 0.0, 0.9)
	Sfx.at(&"sewn", global_position, -1.0)
	Fx.burst(&"thread", centre(), 12, Vector3.UP * 2.0)
	Fx.ring(global_position, 1.6, Color(1.0, 0.78, 0.35))
	if Game.main and Game.main.hud:
		Game.main.hud.part_sewn(slot, id)


# ------------------------------------------------------------- being squeezed

func seized(by: Enemy) -> void:
	if act != &"":
		end_act()
	if mode == Mode.SEW:
		_stop_sew()
	mode = Mode.HELD
	holder = by
	mash = 0


func let_go(dir: Vector3) -> void:
	if mode == Mode.HELD:
		mode = Mode.FREE
	holder = null
	knock = dir * float(Balance.data.player.let_go_knock)
	immune = maxf(immune, Balance.data.player.let_go_immune)


func _tick_held(dt: float) -> void:
	if not is_instance_valid(holder) or holder.dead or holder.act != &"squeeze":
		let_go(-facing)
		return
	for a in MASH:
		if Input.is_action_just_pressed(a):
			mash += 1
			rig.jolt(1.2, Vector2(randf_range(-2, 2), 0))
			holder.rig.jolt(0.8)
			Sfx.at(&"squeak", global_position, -9.0, randf_range(1.0, 1.4))
	global_position = holder.global_position + holder.facing * (holder.radius + radius * 0.72)
	facing = -holder.facing
	move(Vector3.ZERO, 0.0001)
	if mash >= int(Balance.data.player.mash_needed):
		(holder as Hugger).shaken_off()


# ------------------------------------------------------------- the trail

func _leave_trail() -> void:
	if safe or whole or Game.level == null:
		return
	if _trail_from.distance_to(global_position) > float(Balance.data.player.trail_spacing):
		_trail_from = global_position
		Game.level.trail.add(global_position)

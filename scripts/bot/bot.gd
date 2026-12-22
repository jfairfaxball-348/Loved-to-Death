class_name Bot
extends Node
## Plays the demo the way a person would. It reads what is on the screen, takes a moment to react,
## makes mistakes, and does everything by sending key presses, mouse clicks and mouse movement.
##   -- --autoplay --seed=N          play to the end, print the result, quit
##   -- --autoplay --idle            wake up and then do nothing at all

signal reported(result: Dictionary)

const DIRS := 8
const MOUSE_SPEED := 5200.0

## Off when something else (the benchmark) is in charge of when to stop.
var report := true
var idle := false
var skill := 0.80
var limit := 2400.0

var _t := 0.0
var _down := {}
var _mouse := Vector2(960, 640)
var _goal := Vector2(960, 640)
var _acts := {}
var _press_t := {}
var _wall := 0.0
var _said := ""
var _lows := 0
var _stuck_from := Vector3.ZERO
var _stuck_t := 0.0
var _free_t := 0.0
var _free_dir := Vector3.ZERO
var _sew_wait := 0.0
var _mash := 0.0
var _path := PackedVector3Array()
var _path_t := 0.0
var _rng := RandomNumberGenerator.new()
var _target: Enemy
var _kill_not_rip := {}
var _done := false
var _log := {}
var _worry := 0.0
var _dead := false
## A tuning run that starts part-way. Never used by the checks, and it says so in its result.
var _practice := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -50
	_rng.seed = hash("bot" + str(Game.args.get("seed", "0")))
	idle = Game.args.has("idle")
	skill = float(Game.args.get("skill", str(skill)))
	limit = float(Game.args.get("limit", str(limit)))
	Game.main.finished.connect(_ending)


# =================================================================== hands

func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)


func _window(p: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * p


func _key(action: StringName, on: bool) -> void:
	if _down.get(action, false) == on:
		return
	_down[action] = on
	_press_t[action] = _t
	var e := InputEventKey.new()
	e.physical_keycode = Game.KEYS[action]
	e.keycode = Game.KEYS[action]
	e.pressed = on
	_send(e)


func _click(action: StringName, on: bool) -> void:
	if _down.get(action, false) == on:
		return
	_down[action] = on
	_press_t[action] = _t
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT if action == &"arm_right" else MOUSE_BUTTON_RIGHT
	e.pressed = on
	e.position = _window(_mouse)
	e.global_position = e.position
	_send(e)


func _move_mouse(dt: float) -> void:
	var to := _goal - _mouse
	var step := to.limit_length(MOUSE_SPEED * dt)
	if step.length() < 0.5:
		return
	_mouse += step
	var e := InputEventMouseMotion.new()
	e.position = _window(_mouse)
	e.global_position = e.position
	e.relative = step
	_send(e)


func _keys_towards(d: Vector3) -> void:
	var k := Vector2(d.x - d.z, d.x + d.z) / sqrt(2.0)
	if k.length() > 0.01:
		k = k.normalized()
	_key(&"move_right", k.x > 0.38)
	_key(&"move_left", k.x < -0.38)
	_key(&"move_down", k.y > 0.38)
	_key(&"move_up", k.y < -0.38)


func _let_go_keys() -> void:
	for a: StringName in [&"move_right", &"move_left", &"move_down", &"move_up"]:
		_key(a, false)


func _let_go() -> void:
	_let_go_keys()
	for a: StringName in [&"head", &"legs", &"use", &"stand"]:
		_key(a, false)
	_click(&"arm_right", false)
	_click(&"arm_left", false)


## Press now and let go shortly after.
func _tap(action: StringName) -> void:
	if not _down.get(action, false) and _t - _press_t.get(action, -1.0) > 0.09:
		_key(action, true)


func _release_taps() -> void:
	for a: StringName in [&"head", &"legs"]:
		if _down.get(a, false) and _t - _press_t[a] > 0.07:
			_key(a, false)


func _point_at(w: Vector3) -> void:
	var c := Game.camera
	if c:
		var s := get_viewport().get_visible_rect().size
		_goal = c.unproject_position(w).clamp(Vector2(24, 24), s - Vector2(24, 24))


# =================================================================== eyes

func _here(e: Node3D) -> Vector3:
	return Game.player.flat_to(e.global_position)


## Notice wind-ups, a little late, and sometimes not at all.
func _watch() -> void:
	for p in Game.plushies:
		if not (p is Enemy) or p.dead:
			continue
		var id := p.get_instance_id()
		if p.act == &"" or p.act == &"reel" or p.act == &"squeeze":
			_acts.erase(id)
		elif not _acts.has(id) or _acts[id].act != p.act or p.act_t < _acts[id].last:
			_acts[id] = {act = p.act, since = _t, wait = _rng.randf_range(0.17, 0.33), heed = _rng.randf() < skill, last = p.act_t}
		else:
			_acts[id].last = p.act_t


func _noticed(e: Enemy) -> bool:
	var a: Dictionary = _acts.get(e.get_instance_id(), {})
	return not a.is_empty() and a.heed and _t - a.since > a.wait


## How dangerous a spot is, given the blows it has noticed. 0 is safe.
func _danger(q: Vector3) -> float:
	var worst := 0.0
	for p in Game.plushies:
		if not (p is Enemy) or p.dead or p.act == &"" or not _noticed(p):
			continue
		worst = maxf(worst, _danger_from(p, q))
	for f in Game.level.fires():
		if is_instance_valid(f) and f.left > 0.3 and Vector2(q.x - f.global_position.x, q.z - f.global_position.z).length() < f.reach + 0.55:
			worst = maxf(worst, 0.9)
	return worst


func _danger_from(e: Enemy, q: Vector3) -> float:
	var a: Dictionary = e.act_data
	if e.act_t > float(a.get("windup", 0.0)) + float(a.get("strike", 0.0)):
		return 0.0
	var d := e.flat_to(q)
	var along := d.dot(e.act_dir)
	var across := (d - e.act_dir * along).length()
	var angle := rad_to_deg(e.act_dir.angle_to(d.normalized())) if d.length() > 0.01 else 0.0
	var n := e.numbers
	var me := Game.player.radius
	match e.act:
		&"dart":
			return 1.0 if along > -0.3 and along < float(n.dart_speed) * float(n.dart_time) + 0.9 and across < e.radius + me + 0.35 else 0.0
		&"charge":
			return 1.4 if along > -0.3 and along < float(n.charge_speed) * float(n.charge_time) + 1.2 and across < e.radius + me + 0.5 else 0.0
		&"swat":
			return 1.0 if d.length() < float(n.swat_reach) + e.radius + me + 0.2 and angle < float(n.swat_arc) / 2.0 + 12.0 else 0.0
		&"weep":
			return 0.8 if d.length() < float(n.spray_reach) + 0.4 and angle < float(n.spray_arc) / 2.0 + 9.0 else 0.0
		&"sweep":
			return 1.2 if d.length() < float(n.sweep.reach) + me + 0.35 and angle < float(n.sweep.arc) / 2.0 + 10.0 else 0.0
		&"slam":
			return 1.2 if (d - e.act_dir * float(n.slam.reach)).length() < float(n.slam.radius) + me + 0.3 else 0.0
		&"spin":
			return 1.2 if d.length() < float(n.spin.radius) + me + 0.4 else 0.0
		&"pounce", &"frenzy":
			var to: Vector3 = (e as Favourite)._to - q
			return 1.3 if Vector2(to.x, to.z).length() < float(n.pounce.radius) + me + 0.4 else 0.0
	return 0.0


## Seconds until the nearest noticed blow that would land here.
func _until_hit(q: Vector3) -> float:
	var soon := INF
	for p in Game.plushies:
		if p is Enemy and not p.dead and p.act != &"" and _noticed(p) and _danger_from(p, q) > 0.0:
			var t := float(p.act_data.get("windup", 0.0)) - p.act_t
			if p.act in [&"pounce", &"frenzy"]:
				t += float(p.act_data.strike)
			elif p.act in [&"dart", &"charge"]:
				t += maxf(0.0, p.gap(Game.player)) / (float(p.numbers.dart_speed) if p.act == &"dart" else float(p.numbers.charge_speed))
			soon = minf(soon, t)
	return soon


## The best of eight ways to step.
func _best_step(reach: float, towards: Vector3) -> Vector3:
	var p := Game.player
	var best := Vector3.ZERO
	var score := -INF
	for i in DIRS:
		var d := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * i / DIRS)
		var q := p.global_position + d * reach
		var s := -8.0 * _danger(q) - 2.5 * _danger(p.global_position + d * reach * 0.5)
		if not Game.level.nav.clear(p.global_position, q):
			s -= 6.0
		for c in Game.level.candles():
			if c.state == Candle.State.LIT and Vector2(q.x - c.global_position.x, q.z - c.global_position.z).length() < 1.3:
				s -= 3.0
		if Game.level.is_wet(q):
			s -= 1.0
		for e in Game.enemies():
			s -= 0.5 * maxf(0.0, 2.2 - e.flat_to(q).length())
		s += 1.6 * d.dot(towards.normalized()) if towards.length() > 0.1 else 0.0
		s += _rng.randf() * 0.4
		if s > score:
			score = s
			best = d
	return best


# =================================================================== mind

func _physics_process(dt: float) -> void:
	_t += dt
	_move_mouse(dt)
	_release_taps()
	var m: Main = Game.main
	if _done or m == null or get_tree().paused:
		return
	_note_the_end(m)
	if report and Game.stats.time > limit:
		_finish("ran out of time")
		return
	if not m.playing:
		_press_button(m.menus.wake)
		return
	if Game.args.has("from") and Game.running and not _practice:
		_practice = true
		m.skip_to(int(Game.args.from), {&"head": &"rabbit_head", &"arm_l": &"rabbit_arm", &"arm_r": &"bear_arm", &"legs": &"rabbit_legs"}, Level.SEWING)
		for r in m.level.rooms:
			if r.index < int(Game.args.from):
				r.state = Room.State.WON
		print("BOT practice run from room ", Game.args.from, ": does not count")
	var p := Game.player
	if not is_instance_valid(p) or p.dead or Game.cutscene or m.ended or Game.camera == null or Game.level.here < 0:
		_let_go()
		_target = null
		if is_instance_valid(p) and p.dead and not _dead:
			_dead = true
			_diary("CAME APART", p)
		if idle and is_instance_valid(p) and p.dead:
			_finish("died of leaking" if Game.stats.kills == 0 and Game.stats.rips == 0 else "died")
		return
	_dead = false
	if idle:
		_let_go()
		return
	_watch()
	_note(p)
	if p.mode == Player.Mode.HELD:
		_struggle()
		return
	if p.mode == Player.Mode.RIP:
		_let_go()
		return
	# Get out of the way first.
	var soon := _until_hit(p.global_position)
	var near_fire := _danger(p.global_position) > 0.0 and soon == INF
	if soon < 1.1 or near_fire:
		_evade(p, soon)
		return
	if p.mode == Player.Mode.SEW:
		_keep_sewing(p)
		return
	var foes := _foes()
	if Game.args.has("trace") and Engine.get_physics_frames() % 60 == 0:
		_trace(p, foes)
	if _try_rip(p):
		return
	if _try_part(p, foes):
		return
	if not foes.is_empty():
		_fight(p, foes)
		return
	_explore(p)


func _press_button(b: Button) -> void:
	if b == null or b.disabled or not b.is_visible_in_tree():
		return
	_goal = b.get_global_rect().get_center()
	if _t < 1.5 or _mouse.distance_to(_goal) > 3.0:
		return
	_click(&"arm_right", not _down.get(&"arm_right", false) if _t - _press_t.get(&"arm_right", -1.0) > 0.12 else _down.get(&"arm_right", false))


func _foes() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for p in Game.plushies:
		if p is Enemy and not p.dead and p.rig.visible and Game.player.gap(p) < 17.0 and Game.level.room_at(p.global_position) == Game.level.here:
			out.append(p)
	return out


func _evade(p: Player, soon: float) -> void:
	_key(&"use", false)
	_click(&"arm_right", false)
	_click(&"arm_left", false)
	# Side-step a spray towards whoever is spraying; get away from anything heavier.
	var towards := Vector3.ZERO
	if is_instance_valid(_target) and not _target.dead and _target is Weeper:
		towards = _here(_target)
	var d := _best_step(2.4, towards)
	_keys_towards(d)
	# Walk if there is time, jump if there isn't.
	if soon < 0.24 and p.ready_to_use(&"legs"):
		_tap(&"legs")


func _struggle() -> void:
	_key(&"use", false)
	_let_go_keys()
	if _t - _mash > 0.055:
		_mash = _t
		var on: bool = _down.get(&"arm_right", false)
		_click(&"arm_right", not on)
		_click(&"arm_left", on)


## Something is coming apart within reach: get close and pull.
func _try_rip(p: Player) -> bool:
	var best: Enemy = null
	var near := 7.0
	for q in Game.plushies:
		if q is Enemy and q.loose and not q.dead and not q.held:
			var id := q.get_instance_id()
			if not _kill_not_rip.has(id):
				_kill_not_rip[id] = _rng.randf() > (0.92 if _needy(p) else 0.62) and not (q is Favourite)
			if _kill_not_rip[id] or (p.gap(q) > near and not (q is Favourite)):
				continue
			near = p.gap(q)
			best = q
	if best == null:
		return false
	_click(&"arm_right", false)
	_click(&"arm_left", false)
	_point_at(best.centre())
	if p.loose_in_reach() == best and p.act == &"":
		_let_go_keys()
		if _down.get(&"use", false):
			_key(&"use", false)
		elif _t - _press_t.get(&"use", -1.0) > 0.12:
			_key(&"use", true)
	else:
		if _down.get(&"use", false):
			_key(&"use", false)
		_walk_keys(p, best.global_position)
	return true


func _needy(p: Player) -> bool:
	for s in PlushRig.SLOTS:
		if Parts.is_bare(p.rig.parts[s]) or p.stitches[s] < 30.0:
			return true
	return false


func _wants(p: Player, d: DroppedPart) -> float:
	if not d.can_sew():
		return 0.0
	if d.id == &"heart":
		return 10.0
	var s := p.slot_for(d.id)
	var now: StringName = p.rig.parts[s]
	if d.id == &"fox_arm":
		return 0.0 if now == &"fox_arm" else 5.0
	if Parts.is_bare(now):
		return 3.0
	if Parts.info(now).get("eternal", false):
		return 0.0
	return 1.5 if d.stitches > p.stitches[s] + 40.0 and p.stitches[s] < 45.0 else 0.0


func _try_part(p: Player, foes: Array[Enemy]) -> bool:
	_sew_wait = maxf(0.0, _sew_wait - 1.0 / 60.0)
	var best: DroppedPart = null
	var top := 0.0
	for n in get_tree().get_nodes_in_group(&"dropped"):
		var d := n as DroppedPart
		var w := _wants(p, d)
		if w <= 0.0 or Game.level.room_at(d.global_position) != Game.level.here:
			continue
		var away := _here(d).length()
		# In a fight, only if nobody is close enough to spoil it.
		for e in foes:
			if not e.loose and e.stun < 0.5:
				w -= clampf(1.2 - 0.16 * e.flat_to(d.global_position).length(), 0.0, 1.2) * (1.2 if e is Favourite else 1.0)
		w -= away * (0.10 if foes.is_empty() else 0.22)
		if w > top:
			top = w
			best = d
	if best == null or _sew_wait > 0.0:
		_key(&"use", false)
		return false
	_click(&"arm_right", false)
	_click(&"arm_left", false)
	if p.over == best and p.vel.length() < 5.5:
		_let_go_keys()
		_key(&"use", true)
		if _t - _press_t[&"use"] > 0.5 and p.mode == Player.Mode.FREE:
			_key(&"use", false)
	else:
		_key(&"use", false)
		_walk_keys(p, best.global_position)
	return true


func _keep_sewing(p: Player) -> void:
	_let_go_keys()
	_key(&"use", true)
	# Think better of it if something is nearly on top of him.
	for e in _foes():
		if not e.loose and e.stun <= 0.0 and p.gap(e) < 0.6 and p.sew_t < 0.6 and _rng.randf() < 0.06:
			_key(&"use", false)
			_sew_wait = 1.6


func _walk_keys(p: Player, goal: Vector3) -> void:
	var d := goal - p.global_position
	if not Game.level.nav.clear(p.global_position, goal):
		d = _next_corner(p, goal) - p.global_position
	d.y = 0.0
	if d.length() > 0.25:
		_keys_towards(d)
	else:
		_let_go_keys()


func _next_corner(p: Player, goal: Vector3) -> Vector3:
	_path_t -= 1.0 / 60.0
	if _path_t <= 0.0 or _path.is_empty():
		_path_t = 0.3
		_path = Game.level.nav.path(p.global_position, goal)
	while _path.size() > 1 and p.flat_to(_path[0]).length() < 0.6:
		_path.remove_at(0)
	return _path[0] if _path.size() > 0 else goal


func _fight(p: Player, foes: Array[Enemy]) -> void:
	_key(&"use", false)
	if not is_instance_valid(_target) or _target.dead or _target not in foes or _rng.randf() < 0.01:
		_target = null
		var top := -INF
		for e in foes:
			var s := -p.gap(e) - 3.0 * float(e.stun <= 0.0 and e is Hugger) + (2.5 if e is Weeper and p.gap(e) < 6.0 else 0.0) + (2.0 if e.loose else 0.0)
			if s > top:
				top = s
				_target = e
	var e := _target
	_point_at(e.centre())
	if _stuck(p, 2.2):
		return
	var away := p.gap(e)
	var right := p.reach_of(&"arm_r")
	var left := p.reach_of(&"arm_l")
	var stump: bool = Parts.info(p.rig.parts[&"arm_l"]).act == &"none"
	# Big things are dangerous to stand beside: hit, then step back out while they recover.
	var over := _mouse.distance_to(_goal) < 40.0
	if _low(p) and e is Hugger and e.act == &"" and e.stun <= 0.0 and away < 2.6 and _worry <= 0.0 and _rng.randf() < 0.03:
		_worry = 0.7
	_worry = maxf(0.0, _worry - 1.0 / 60.0)
	if _worry > 0.0:
		_click(&"arm_right", false)
		_click(&"arm_left", false)
		_keys_towards(_best_step(2.4, -_here(e)))
		return
	_let_go_keys()
	if over:
		# Holding the button on someone walks up to them and keeps swinging.
		if _down.get(&"arm_right", false) and _t - _press_t[&"arm_right"] > 0.1 and p._hold[0] in [Player.Hold.NONE, Player.Hold.WALK]:
			_click(&"arm_right", false)
		else:
			_click(&"arm_right", true)
		_click(&"arm_left", not stump and away < left * 0.95)
	if p.ready_to_use(&"head") and _head_helps(p, e, away, foes):
		_tap(&"head")
	# Close a gap with the legs now and then, when they can hurt.
	var legs: StringName = Parts.info(p.rig.parts[&"legs"]).act
	if legs in [&"barge", &"stomp"] and away < 2.4 and p.ready_to_use(&"legs") and _rng.randf() < 0.02 and right > 0.0:
		_keys_towards(_here(e))
		_tap(&"legs")


func _head_helps(p: Player, e: Enemy, away: float, foes: Array[Enemy]) -> bool:
	match Parts.info(p.rig.parts[&"head"]).act:
		&"butt":
			return away < 1.0
		&"bite":
			return away < 1.5 and not e.loose
		&"spray":
			return away < 5.0 and e.soak <= 0.0
		&"shriek":
			var n := 0
			for f in foes:
				if p.gap(f) < 5.0:
					n += 1
			return n >= 2 or (away < 5.0 and e.act in [&"charge", &"swat", &"weep"])
	return false


func _low(p: Player) -> bool:
	return p.stuffing < 45.0


func _explore(p: Player) -> void:
	_target = null
	_click(&"arm_left", false)
	_key(&"use", false)
	var lv := Game.level
	var room := lv.rooms[lv.here]
	# Pick up what they were carrying.
	if p.stuffing < 97.0:
		var best := Vector3.INF
		var near := 11.0
		for f in lv.fluff.lying():
			if lv.room_at(f) == lv.here and p.flat_to(f).length() < near:
				near = p.flat_to(f).length()
				best = f
		if best.is_finite():
			_travel(p, best)
			return
	if room.data.get("safe", false) and p.stuffing < 98.5:
		_travel(p, room.rect.get_center().x * Vector3(1, 0, 0) + Vector3(2.6, 0, room.rect.get_center().y + 2.4))
		return
	# On to the next fight, or the next door.
	if room.state != Room.State.WON and room.has_fight():
		var z: Rect2 = room.data.fight_at
		_travel(p, Vector3(z.get_center().x, 0, z.get_center().y))
	elif lv.here + 1 < lv.rooms.size():
		_travel(p, lv.start_of(lv.here + 1))


## Hold the left button on the ground ahead, as you do in this sort of game.
func _travel(p: Player, goal: Vector3) -> void:
	if _stuck(p, 1.6):
		return
	var d := p.flat_to(goal)
	if d.length() < 1.6:
		_click(&"arm_right", false)
		_keys_towards(d) if d.length() > 0.3 else _let_go_keys()
		return
	_let_go_keys()
	var next := goal if Game.level.nav.clear(p.global_position, goal) else _next_corner(p, goal)
	var ahead := p.flat_to(next)
	_point_at(p.global_position + ahead.normalized() * clampf(ahead.length(), 1.2, 4.5))
	if p.hover() != null:
		_click(&"arm_right", false)
		_walk_keys(p, goal)
	elif _down.get(&"arm_right", false) and p._hold[0] != Player.Hold.WALK and _t - _press_t[&"arm_right"] > 0.1:
		_click(&"arm_right", false)
	else:
		_click(&"arm_right", true)


## Pushing against something and going nowhere: try another way for a moment.
func _stuck(p: Player, patience: float) -> bool:
	if _free_t > 0.0:
		_free_t -= 1.0 / 60.0
		_click(&"arm_right", false)
		_keys_towards(_free_dir)
		return true
	if p.global_position.distance_to(_stuck_from) > 0.7 or p.act != &"":
		_stuck_from = p.global_position
		_stuck_t = _t
	elif _t - _stuck_t > patience:
		_stuck_t = _t
		_free_t = 0.45
		_free_dir = _best_step(1.6, Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)))
	return false


# =================================================================== keeping notes

func _note(p: Player) -> void:
	var s := "%s %s" % [Game.level.rooms[Game.level.here].data.id, Room.State.keys()[Game.level.rooms[Game.level.here].state]]
	if s != _said:
		_said = s
		_diary(s, p)
	if Game.stats.lows != _lows:
		_lows = Game.stats.lows
		_diary("RUNNING LOW", p)


func _note_the_end(m: Main) -> void:
	if not is_instance_valid(m.level) or not is_instance_valid(m.player):
		return
	var b := m.level.rooms[-1].boss
	if is_instance_valid(b) and b.dead and not _log.has("beaten"):
		_log["beaten"] = true
		_diary("FAVOURITE BEATEN", m.player)
	if m.ended and not _log.has("heart"):
		_log["heart"] = true
		_diary("HEART SEWN IN", m.player)


func _diary(what: String, p: Player) -> void:
	if report:
		var why := PackedStringArray()
		for k: StringName in Game.stats.why:
			why.append("%s %d" % [k, int(Game.stats.why[k])])
		print("BOT %6.1fs  %-16s stuffing %3d  rips %d  sewn %d  lost %d  deaths %d  wearing %s  spilled: %s" % [Game.stats.time, what, int(p.stuffing), Game.stats.rips, Game.stats.sewn, Game.stats.lost, Game.stats.deaths, ", ".join(p.rig.parts.values()), ", ".join(why)])


func _ending() -> void:
	if report:
		_finish("ending")


## For tuning: a line a second on what it can see and what it is doing.
func _trace(p: Player, foes: Array[Enemy]) -> void:
	var who := PackedStringArray()
	for e in foes:
		who.append("%s%s@%.1f:%d%s" % [">" if e == _target else "", String(e.kind), p.gap(e), int(e.stuffing), " LOOSE" if e.loose else (" " + e.act if e.act != &"" else "")])
	print("  %6.1f (%.1f, %.1f) %3d %s%s%s keys=%s | %s" % [Game.stats.time, p.global_position.x, p.global_position.z, int(p.stuffing), "soaked " if p.soak > 0 else "", "burning " if p.burn > 0 else "", p.act, _down.keys().filter(func(k: StringName) -> bool: return _down[k]), "  ".join(who)])


func _finish(how: String) -> void:
	if _done:
		return
	_done = true
	_let_go()
	var s := Game.stats
	var r := {outcome = ("practice: " if _practice else "") + how, seed = Game.args.get("seed", "0"), time = snappedf(s.time, 0.1), rips = s.rips, sewn = s.sewn, lost = s.lost, deaths = s.deaths,
		lowest = snappedf(s.lowest, 0.1), lows = s.lows, kills = s.kills, spilled = int(s.spilled), room = LevelData.NAMES[maxi(Game.level.here, 0)]}
	reported.emit(r)
	print("BOT RESULT ", JSON.stringify(r))
	await get_tree().create_timer(0.5, true, false, true).timeout
	Game.leave(0 if how in ["ending", "died of leaking"] else 1)

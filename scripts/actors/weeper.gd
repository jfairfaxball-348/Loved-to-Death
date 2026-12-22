class_name Weeper
extends Enemy
## The elephant. It keeps its distance, soaks you, and cannot bear to be alone.

var _beat := 0.0
var _side := 1.0
var _side_left := 0.0
var _corner := Vector3.INF


func _ready() -> void:
	become(&"elephant", "weeper")
	cool = numbers.first_spray
	turn = numbers.turn


func alone() -> bool:
	for p in Game.plushies:
		if p is Enemy and p != self and not p.dead:
			return false
	return true


func think(dt: float) -> void:
	var p := Game.player
	var away := gap(p)
	if act == &"weep":
		var phase := tick_act(dt)
		if act == &"":
			return
		if phase == 0:
			act_dir = act_dir.slerp(flat_to(p.global_position).normalized(), minf(1.0, dt * float(numbers.spray_steer))).normalized()
			facing = act_dir
		elif phase == 1:
			_beat -= dt
			if _beat <= 0.0:
				_beat = numbers.spray_beat
				spray_cone(numbers.spray_reach, numbers.spray_arc, float(numbers.damage) * float(numbers.spray_beat) / float(numbers.spray_time), numbers.spray_knock)
		move(Vector3.ZERO, dt)
		return
	var lonely := alone()
	if cool <= 0.0 and away < float(numbers.spray_reach) * float(numbers.spray_within) and (not lonely or away < float(numbers.alone_spray_within)) and Game.level.nav.clear(global_position, p.global_position):
		cool = Balance.pick(numbers.spray_every)
		var d := flat_to(p.global_position)
		begin_act(&"weep", {windup = numbers.windup, strike = numbers.spray_time, recover = numbers.spray_recover}, d, &"spray")
		mark(&"arc", global_position, d, numbers.spray_reach, numbers.spray_arc, numbers.windup)
		Sfx.at(&"sob", global_position, -4.0)
		return
	if lonely:
		_cower(p, dt)
		return
	_side_left -= dt
	if _side_left <= 0.0:
		_side_left = Balance.pick(numbers.side_time)
		_side = -_side
	var to := flat_to(p.global_position).normalized()
	var across := Vector3(-to.z, 0, to.x) * _side
	if away < float(numbers.keep_min):
		go(_open(-to * 3.0 + across * 1.2), numbers.speed, dt)
	elif away > float(numbers.keep_max):
		go(p.global_position, numbers.speed, dt)
	else:
		go(_open(across * 2.0), float(numbers.speed) * float(numbers.strafe_pace), dt)
	if act == &"":
		facing = to


## Nobody left to stand behind. It backs into a corner and shakes until Scrap is almost on it.
func _cower(p: Player, dt: float) -> void:
	if not _corner.is_finite() or (flat_to(p.global_position).length() < float(numbers.flee_within) and flat_to(_corner).length() < 0.9 and Game.rng.randf() < dt * float(numbers.flee_eagerness)):
		_corner = _refuge(p)
	if flat_to(_corner).length() > 0.7:
		go(_corner, numbers.flee_speed, dt)
	else:
		facing = flat_to(_corner + (_corner - p.global_position)).normalized()
		rig.jolt(randf_range(-0.5, 0.5), Vector2(randf_range(-0.4, 0.4), 0))
		move(Vector3.ZERO, dt)


func _open(offset: Vector3) -> Vector3:
	for turn_: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
		var q := global_position + offset.rotated(Vector3.UP, turn_)
		if Game.level.nav.open_at(q):
			return q
	return global_position


## The corner of the room farthest from Scrap.
func _refuge(p: Player) -> Vector3:
	var r: Rect2 = Game.level.room_rect_at(global_position).grow(-2.0)
	var best := global_position
	var far := 0.0
	for q: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		var d := Vector2(p.global_position.x, p.global_position.z).distance_to(q)
		if d > far:
			far = d
			best = Vector3(q.x, 0, q.y)
	return best


func strike() -> void:
	_beat = 0.0
	Sfx.at(&"spray", global_position, -2.0, 0.9)
	Fx.stream(self, act_dir, numbers.spray_reach, numbers.spray_time)

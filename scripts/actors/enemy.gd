class_name Enemy
extends Plush
## What every attic toy shares: noticing Scrap, following his trail, coming Loose, being ripped.

var numbers := {}
var awake := false
var cool := 1.0
## Being ripped: frozen in Scrap's grip.
var held := false
var home := Vector3.ZERO
## The room it belongs to. It never leaves, so no door can shut it out of its own fight.
var den := Rect2()
var following := -1

var _falling := 0.0
var _fall_from := 0.0
var _loose_for := 0.0
var _path := PackedVector3Array()
var _path_left := 0.0
var _straight := true
var _look_left := 0.0
var _roam := Vector3.ZERO
var _roam_left := 0.0
var _mark: Node3D


func become(body: StringName, key: String) -> void:
	numbers = Balance.data[key]
	max_stuffing = numbers.stuffing
	stuffing = max_stuffing
	weight = numbers.weight
	setup(body, {}, numbers.size, numbers.radius)
	_look_left = Game.rng.randf() * float(Balance.data.enemies.look_every)


## Drop out of the dark above the rafters.
func fall_in(delay: float) -> void:
	_falling = float(Balance.data.enemies.fall_time) + delay
	_fall_from = delay
	rig.visible = false
	_shadow.visible = false
	immune = _falling + float(Balance.data.enemies.fall_immune)
	awake = true


func _physics_process(dt: float) -> void:
	if dead:
		_lie(dt)
		return
	if _falling > 0.0:
		_fall(dt)
		return
	tick_body(dt)
	if dead:
		return
	if held:
		return
	if loose and _loose_for > 0.0:
		_loose_for -= dt
		if _loose_for <= 0.0:
			cool = maxf(cool, Balance.data.enemies.after_daze)
	var p := Game.player
	if stun > 0.0 or (loose and _loose_for > 0.0) or p == null or p.dead or Game.cutscene:
		if act != &"":
			end_act()
		move(Vector3.ZERO, dt)
		return
	cool -= dt
	if awake:
		think(dt)
	else:
		_drift(dt)


## What this toy does once it has noticed Scrap.
func think(dt: float) -> void:
	move(Vector3.ZERO, dt)


func _fall(dt: float) -> void:
	_falling -= dt
	var time: float = Balance.data.enemies.fall_time
	var t := time - _falling
	if t < 0.0:
		return
	rig.visible = true
	_shadow.visible = true
	rig.hop = 9.0 * (1.0 - pow(t / time, 2.0))
	if _falling <= 0.0:
		rig.hop = 0.0
		rig.jolt(5.5)
		Sfx.at(&"thump", global_position, -5.0, 1.2 - 0.25 * size)
		Fx.burst(&"dust", global_position, 8, Vector3.UP)
		cool = maxf(cool, Balance.data.enemies.after_landing)


## Not yet noticed anything: potter about, until sight or a trail of fluff says otherwise.
func _drift(dt: float) -> void:
	var p := Game.player
	var e: Dictionary = Balance.data.enemies
	var away := flat_to(p.global_position).length()
	_look_left -= dt
	if _look_left <= 0.0:
		_look_left = e.look_every
		if away < float(numbers.sight) and Game.level.nav.clear(global_position, p.global_position):
			notice()
			return
		if following < 0:
			following = Game.level.trail.near(global_position, e.smells_trail_within)
			if following >= 0:
				Sfx.at(&"sniff", global_position, -6.0)
	var pace: float = float(numbers.speed) * float(e.roam_pace)
	if following >= 0:
		var next: Vector3 = Game.level.trail.point(following)
		if flat_to(next).length() < 0.6:
			following = Game.level.trail.after(following)
		if following >= 0:
			go(next, pace * float(e.trail_pace), dt)
			return
	_roam_left -= dt
	if _roam_left <= 0.0:
		_roam_left = Balance.pick(e.roam_wait)
		var far: float = e.roam_range
		_roam = home + Vector3(Game.rng.randf_range(-far, far), 0, Game.rng.randf_range(-far, far)) if Game.rng.randf() < float(e.roam_chance) else global_position
	if flat_to(_roam).length() > 0.4:
		go(_roam, pace, dt)
	else:
		move(Vector3.ZERO, dt)


func notice() -> void:
	if awake:
		return
	awake = true
	rig.jolt(-3.0)
	Sfx.at(&"squeak", global_position, -8.0, 1.5 - 0.35 * size)
	# One waking wakes the ones beside it.
	for p in Game.plushies:
		if p is Enemy and p != self and not p.dead and not p.awake and flat_to(p.global_position).length() < float(Balance.data.enemies.wakes_others_within):
			p.notice()


## Walk to a place, round whatever is in the way.
func go(goal: Vector3, pace: float, dt: float) -> void:
	goal = indoors(goal)
	if loose:
		pace *= float(Balance.data.loose.slow)
	_path_left -= dt
	if _path_left <= 0.0:
		_path_left = float(Balance.data.enemies.new_path_every) + Game.rng.randf() * 0.1
		_straight = Game.level == null or Game.level.nav.clear(global_position, goal)
		_path = PackedVector3Array() if _straight else Game.level.nav.path(global_position, goal)
	var to := flat_to(goal)
	if not _straight:
		while _path.size() > 0 and flat_to(_path[0]).length() < 0.55:
			_path.remove_at(0)
		if _path.size() > 0:
			to = flat_to(_path[0])
	if to.length() > 0.05:
		if act == &"":
			facing = to.normalized()
		move(to.normalized() * pace, dt)
	else:
		move(Vector3.ZERO, dt)


func indoors(p: Vector3) -> Vector3:
	if den.has_area():
		p.x = clampf(p.x, den.position.x, den.end.x)
		p.z = clampf(p.z, den.position.y, den.end.y)
	return p


## Paint the danger on the floor for as long as the wind-up lasts.
func mark(kind_: StringName, at: Vector3, dir: Vector3, reach: float, degrees: float, seconds: float) -> void:
	_unmark()
	_mark = Fx.mark(kind_, at, dir, reach, degrees, seconds)


func _unmark() -> void:
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


func end_act() -> void:
	super()
	_unmark()


# ------------------------------------------------------------- coming loose

func loose_below() -> float:
	return Balance.data.loose.threshold


func lose(amount: float, hit := false, why: StringName = &"leak") -> void:
	if dead or held:
		return
	if not loose and stuffing - amount < max_stuffing * loose_below():
		stuffing = maxf(stuffing - amount, max_stuffing * float(Balance.data.loose.guard))
		come_loose()
		return
	super(amount, hit, why)


func come_loose() -> void:
	loose = true
	rig.loose = true
	_loose_for = Balance.data.loose.daze
	end_act()
	Sfx.at(&"loosen", global_position, -2.0)
	Fx.burst(&"thread", centre(), 8, Vector3.UP * 2.0)
	Fx.burst(&"stuffing", centre(), 8, Vector3.UP)


func was_hit(_amount: float, _from: Vector3) -> void:
	awake = true
	Sfx.at(&"pat", global_position, -9.0, 1.3 - 0.25 * size)


## Which part gives way: whatever Scrap is most in need of is likeliest.
func weakest_seam(by: Player) -> StringName:
	var best: StringName = &""
	var top := -1.0
	var odds: Dictionary = Balance.data.torn_part_odds
	for s in PlushRig.SLOTS:
		var id: StringName = rig.parts[s]
		if id == &"" or not Parts.DB.has(id):
			continue
		var need := 1.0
		var on: StringName = by.rig.parts[s]
		if s in [&"arm_l", &"arm_r"]:
			if Parts.is_bare(by.rig.parts[&"arm_l"]):
				need = odds.no_left_arm if Game.stats.sewn > 0 else odds.very_first_left_arm
			elif Parts.is_bare(by.rig.parts[&"arm_r"]):
				need = odds.no_right_arm
			need *= float(odds.either_arm)
		elif Parts.is_bare(on):
			need = odds.bare
		if on == id and by.stitches[s] > float(odds.fresh_above):
			need *= float(odds.same_and_fresh)
		elif not Parts.is_bare(on) and by.stitches[s] < float(odds.worn_below):
			need += float(odds.worn_bonus)
		var roll := need * (float(odds.luck) + Game.rng.randf())
		if roll > top:
			top = roll
			best = s
	return best


## Scrap has torn a piece off.
func torn(by: Player) -> void:
	var s := weakest_seam(by)
	if s != &"":
		var id: StringName = rig.parts[s]
		rig.set_part(s, &"")
		var out := Vector3(-by.facing.x, 0, -by.facing.z).rotated(Vector3.UP, Game.rng.randf_range(-0.9, 0.9))
		var at := global_position + rig.joint_at_rest(s).rotated(Vector3.UP, atan2(facing.x, facing.z)) * size
		var p := DroppedPart.drop(id, Balance.data.stitches.max, at, out * 3.2 + Vector3.UP * 5.0, size)
		Strands.tie(rig.sockets[s], p, size)
	held = false
	knock = by.facing * 4.0
	Game.stats.kills += 1
	die()


func die() -> void:
	if dead:
		return
	var ripped := held or stuffing > 0.0
	super()
	_unmark()
	if not ripped:
		Game.stats.kills += 1
		var f: Dictionary = Balance.data.fluff
		if Game.level:
			Game.level.fluff.drop(centre(), Game.rng.randf_range(f.min, f.max), int(f.pieces))
		Sfx.at(&"deflate", global_position, -4.0, 1.4 - 0.3 * size)


## An empty skin on the floor, for a while.
func _lie(dt: float) -> void:
	_dead_for += dt
	rig.limp = minf(1.0, _dead_for / 0.6)
	rig.lie_flat()
	_dress_statuses(dt)
	move(Vector3.ZERO, dt)
	if _dead_for > float(Balance.data.enemies.skin_stays):
		rig.scale = rig.scale.move_toward(Vector3.ONE * 0.01, dt * size)
		if rig.scale.x < 0.05:
			queue_free()

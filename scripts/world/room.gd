class_name Room
extends Node3D
## One room of the cathedral, and the fight in it.

signal won(room: Room)

enum State { QUIET, FIGHT, WON }

var index := 0
var data := {}
var rect := Rect2()
var state := State.QUIET
var wave := -1
var entry: LaceDoor
var exit: LaceDoor
var foes: Array[Enemy] = []
var candles: Array[Candle] = []
## Lamps that throw shadows, but only while Scrap is in the room.
var shadowed: Array[OmniLight3D] = []
var boss: Favourite
var seen := false


## Who comes, where from, and how few must be left before the next lot. From data/balance.json.
func waves() -> Array:
	return Balance.data.waves.get(String(data.id), [])


func has_fight() -> bool:
	return not waves().is_empty() or data.has("boss")


func contains(p: Vector3) -> bool:
	return rect.has_point(Vector2(p.x, p.z))


## Toys already in the room before the fight begins.
func populate() -> void:
	if state == State.WON:
		return
	if data.has("boss"):
		if not is_instance_valid(boss):
			boss = Favourite.new()
			add_child(boss)
			boss.global_position = data.boss
			boss.den = rect.grow(-2.0)
			boss.facing = Vector3(0, 0, 1)
			boss.rig.rotation.y = PI
			boss.set_physics_process(false)
			foes = [boss]
	elif wave < 0 and not waves().is_empty() and waves()[0].how == "wait":
		wave = 0
		_send(waves()[0])


func _physics_process(_dt: float) -> void:
	var p := Game.player
	if p == null or p.dead or Game.cutscene:
		return
	if state == State.QUIET and has_fight():
		var zone: Rect2 = data.fight_at
		if zone.has_point(Vector2(p.global_position.x, p.global_position.z)):
			_begin()
	elif state == State.FIGHT:
		# Thrown or charging, something can still end up in the doorway. Back inside.
		for f: Variant in foes:
			if is_instance_valid(f) and not f.dead and not rect.grow(-0.3).has_point(Vector2(f.global_position.x, f.global_position.z)):
				f.global_position = f.indoors(f.global_position)
		if boss:
			return
		foes = foes.filter(func(f: Variant) -> bool: return is_instance_valid(f) and not f.dead)
		var plan := waves()
		if wave + 1 < plan.size():
			if foes.size() <= int(plan[wave + 1].get("left", 0)):
				wave += 1
				_send(plan[wave])
		elif foes.is_empty():
			win()


func _begin() -> void:
	state = State.FIGHT
	if entry:
		entry.close()
	if exit:
		exit.close()
	Sfx.at(&"toll", Game.player.global_position, -2.0)
	if data.has("boss"):
		Game.main.meet_the_favourite(self)
		return
	if wave < 0:
		wave = 0
		_send(waves()[0])


func _send(w: Dictionary) -> void:
	var i := 0
	var n: Dictionary = Balance.data.enemies
	for f: Array in w.foes:
		var at := Vector3(f[1], 0, f[2])
		var e := spawn(f[0], at)
		match String(w.how):
			"fall":
				e.fall_in(float(n.fall_after) + float(n.fall_apart) * i)
			"prowl":
				e.fall_in(float(n.prowl_after) + float(n.prowl_apart) * i)
				e.awake = false
		i += 1


func spawn(what: String, at: Vector3) -> Enemy:
	var e: Enemy = Litter.new() if what == "litter" else (Hugger.new() if what == "hugger" else Weeper.new())
	add_child(e)
	e.global_position = at
	e.home = at
	e.den = rect.grow(-0.9)
	e.facing = Vector3(Game.rng.randf_range(-1, 1), 0, Game.rng.randf_range(-1, 1)).normalized()
	foes.append(e)
	return e


func win() -> void:
	if state == State.WON:
		return
	state = State.WON
	if entry:
		entry.open()
	if exit:
		exit.open()
	if Game.player:
		Sfx.at(&"toll", Game.player.global_position, -4.0, 1.5)
	won.emit(self)


## Scrap came apart here: put the room back as it was.
func reset() -> void:
	if state == State.WON:
		return
	for f in foes:
		if is_instance_valid(f):
			f.queue_free()
	foes.clear()
	boss = null
	wave = -1
	state = State.QUIET
	if entry:
		entry.open()
	if exit:
		exit.open()

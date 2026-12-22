extends Node
## Rule tests. Each one sets up a small situation in the real game, plays it out, and measures what happened.
## The numbers looked for are the ones in BRIEF.md, written out here, so that balance.json can't drift away from them unnoticed.
##   godot --headless --fixed-fps 60 --path . res://tests/run.tscn [-- --only=load,rules,parts,story]
## The group "close" is separate because it ends the game: it plays for a few seconds, then closes the window.

const TICK := 1.0 / 60.0
const KINDS := {"litter": 24.0, "hugger": 90.0, "weeper": 60.0}

var main: Main
var passed := 0
var failed := 0
## The shortest wind-up of any attack that landed anywhere in these tests, by who and what.
var windups := {}
var _seen := {}
## Game time, which stands still during a hit-stop.
var _clock := 0.0


## A toy that takes everything and does nothing.
class Dummy:
	extends Enemy
	var wants := Vector3.INF
	var body := &"bear"
	var key := "hugger"
	func _ready() -> void:
		become(body, key)
		awake = true
	func think(dt: float) -> void:
		if wants.is_finite():
			go(wants, 3.0, dt)
		else:
			move(Vector3.ZERO, dt)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.args["shots"] = "1"
	if not Game.args.has("seed"):
		Game.args["seed"] = "11"
	var only := String(Game.args.get("only", "load,rules,parts,story")).split(",", false)
	if "load" in only:
		_load_everything()
	if only != PackedStringArray(["load"]):
		main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		add_child(main)
		await until(func() -> bool: return main.menus.title.visible)
		main.begin()
		await until(func() -> bool: return Game.running)
	var groups := {
		"rules": [_leaking, _safe_room, _loose, _rip, _ordinary_kill, _fluff, _sewing, _sewing_interrupted, _stitches, _unravelling, _soaked, _burning, _candles, _trail, _coming_apart],
		"parts": [_every_part, _golden_arm],
		"story": [_level, _lamps, _controls, _doors, _litter, _hugger, _weeper, _pausing, _favourite],
	}
	for g: String in groups:
		if g in only:
			for t: Callable in groups[g]:
				await t.call()
				_let_go()
	if "story" in only:
		var least := INF
		var which := ""
		for k: String in windups:
			if windups[k] < least:
				least = windups[k]
				which = k
		check("every enemy attack seen winds up for at least 0.4 s", least >= 0.399 and windups.size() >= 8, "%d kinds, shortest %.2f s (%s)" % [windups.size(), least, which])
	if "close" in only:
		await until(func() -> bool: return Game.stats.time > 3.0, 5.0)
		check("the game starts and Scrap wakes", Game.running and Game.stats.time > 3.0 and main.level.here == 0, "awake for %.1f s in %s, with music" % [Game.stats.time, LevelData.NAMES[main.level.here]])
	print("TESTS %d passed, %d failed" % [passed, failed])
	if "close" in only:
		# What Windows sends when someone clicks the X. Nothing here quits: if the game doesn't, this never ends.
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		return
	Game.leave(0 if failed == 0 else 1)


## Watch every wind-up in every test.
func _physics_process(dt: float) -> void:
	_clock += dt
	for p in Game.plushies:
		if p is Enemy and p.act != &"" and p.act_fired:
			var id := p.get_instance_id()
			var stamp := "%d %s" % [id, p.act]
			if not _seen.has(stamp) and p.act_t < float(p.act_data.windup) + 0.05:
				_seen[stamp] = true
				if p.act not in [&"squeeze", &"reel"]:
					var k := "%s %s" % [p.kind, p.act]
					windups[k] = minf(windups.get(k, INF), p.act_t)
		elif p is Enemy:
			for k: String in _seen.keys():
				if k.begins_with("%d " % p.get_instance_id()):
					_seen.erase(k)


# =================================================================== helpers

func check(what: String, ok: bool, measured: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("TEST %s  %s: %s" % ["PASS" if ok else "FAIL", what, measured])


func near(what: String, got: float, want: float, slack: float, unit := "") -> void:
	check(what, absf(got - want) <= slack, "%.2f%s (should be %.2f)" % [got, unit, want])


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Game seconds until something is true, or -1 if it never is.
func until(test: Callable, limit := 12.0) -> float:
	var from := _clock
	while not test.call():
		await get_tree().physics_frame
		if _clock - from > limit:
			return -1.0
	return _clock - from


func tap(a: StringName) -> void:
	Input.action_press(a)
	await ticks(2)
	Input.action_release(a)


func _let_go() -> void:
	for a: StringName in [&"use", &"head", &"legs", &"arm_right", &"arm_left", &"stand", &"move_right", &"move_left", &"move_up", &"move_down"]:
		Input.action_release(a)


## An empty room, Scrap in the middle of it, wearing only what we say.
func stage(room := 1, at := Vector3(0, 0, -22), wear := {}) -> Player:
	_let_go()
	Game.end_hit_stop()
	Game.clear_plushies()
	await ticks(2)
	for r in main.level.rooms:
		r.foes.clear()
		r.boss = null
		r.state = Room.State.WON
		for d: LaceDoor in [r.entry, r.exit]:
			if d:
				d.open()
	main.level.restore()
	main.skip_to(room)
	var p := main.player
	for s in PlushRig.SLOTS:
		p.rig.set_part(s, wear.get(s, Parts.bare(s)))
		p.stitches[s] = 100.0
	p.revive(at)
	for s in PlushRig.SLOTS:
		p.stitches[s] = 100.0
	p.facing = Vector3(1, 0, 0)
	p.immune = 0.0
	await ticks(3)
	p.stuffing = 100.0
	return p


func dummy(at: Vector3, body := &"bear", key := "hugger") -> Dummy:
	var d := Dummy.new()
	d.body = body
	d.key = key
	main.level.add_child(d)
	d.global_position = at
	return d


func point_at(q: Vector3) -> void:
	main.player.mouse = main.camera.unproject_position(q)


func parts_lying() -> Array[DroppedPart]:
	var out: Array[DroppedPart] = []
	for n in get_tree().get_nodes_in_group(&"dropped"):
		if not n.hanging and not n.is_queued_for_deletion():
			out.append(n)
	return out


func fluff_lying() -> float:
	var f := main.level.fluff
	var sum := 0.0
	for i in FluffField.MAX:
		if f._on[i] == 1:
			sum += f._worth[i]
	return sum


# =================================================================== C2: everything loads

func _load_everything() -> void:
	var n := {"gd": 0, "tscn": 0, "gdshader": 0, "glb": 0, "png": 0, "wav": 0}
	var bad := PackedStringArray()
	var todo := ["res://"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for f in ResourceLoader.list_directory(dir):
			if f.ends_with("/"):
				if f not in ["build/", "shots/", "addons/"]:
					todo.append(dir.path_join(f))
				continue
			var ext := f.get_extension()
			if not n.has(ext):
				continue
			var path := dir.path_join(f)
			var r := load(path)
			var ok := r != null
			if ok and r is GDScript:
				ok = (r as GDScript).can_instantiate()
			elif ok and r is PackedScene and ext == "glb":
				var made := (r as PackedScene).instantiate()
				ok = made != null
				if made:
					made.free()
			if ok:
				n[ext] += 1
			else:
				bad.append(path)
	check("every script, scene, shader, model, texture and sound loads", bad.is_empty() and n.gd > 30 and n.tscn >= 4, "%d scripts, %d scenes, %d shaders, %d models, %d textures, %d sounds%s" % [n.gd, n.tscn, n.gdshader, n.glb, n.png, n.wav, "" if bad.is_empty() else ", not loading: " + ", ".join(bad)])


# =================================================================== C3: leaking

func _leaking() -> void:
	var p := await stage()
	near("Scrap holds 100 stuffing", p.max_stuffing, 100.0, 0.0)
	var a := p.stuffing
	await ticks(600)
	near("leaks 0.8 a second", (a - p.stuffing) / 10.0, 0.8, 0.005)
	Game.cutscene = true
	a = p.stuffing
	await ticks(300)
	near("doesn't leak in a cutscene", a - p.stuffing, 0.0, 0.0001)
	Game.cutscene = false
	p.stuffing = 20.0
	await ticks(90)
	check("sags as it empties", p.rig.fill < 0.25, "body %.0f%% full at %.0f stuffing" % [p.rig.fill * 100.0, p.stuffing])
	check("below 25 the screen edges fray", main.hud.threads.visible and main.hud.threads.k > 0.05, "fray %.2f" % main.hud.threads.k)


func _safe_room() -> void:
	var p := await stage(Level.SEWING, main.level.start_of(Level.SEWING))
	p.stuffing = 40.0
	var t := await until(func() -> bool: return p.stuffing >= 100.0)
	check("the Sewing Room refills everything", t > 0.0, "40 to 100 in %.1f s" % t)
	await ticks(300)
	near("nothing leaks in the Sewing Room", p.stuffing, 100.0, 0.0)
	check("the Sewing Room is the checkpoint", main.level.checkpoint == Level.SEWING, LevelData.NAMES[main.level.checkpoint])
	var hung := PackedStringArray()
	for n in get_tree().get_nodes_in_group(&"dropped"):
		if n.hanging:
			hung.append(n.id)
	hung.sort()
	check("one of each ordinary arm hangs there", hung == PackedStringArray(["bear_arm", "elephant_arm", "rabbit_arm"]), ", ".join(hung))


# =================================================================== C3: Loose and rip

func _loose() -> void:
	for k: String in KINDS:
		var p := await stage()
		var e := main.level.rooms[1].spawn(k, p.global_position + Vector3(1.8, 0, 0))
		e.set_physics_process(false)
		near("%s starts with" % k, e.max_stuffing, KINDS[k], 0.0)
		e.lose(e.max_stuffing * 0.74)
		var above := e.loose
		await tap(&"use")
		var ripped := p.mode == Player.Mode.RIP
		e.lose(e.max_stuffing * 0.02)
		check("%s is Loose below 25%% and not before" % k, not above and not ripped and e.loose, "at 26%%: loose %s, rip %s; at 24%%: loose %s" % [above, ripped, e.loose])
		var hud_says := await until(func() -> bool: return main.hud.prompt.visible, 1.0)
		check("%s: a prompt appears" % k, hud_says >= 0.0, "after %.2f s" % hud_says)


func _rip() -> void:
	for k: String in KINDS:
		var p := await stage()
		p.stuffing = 50.0
		var e := main.level.rooms[1].spawn(k, p.global_position + Vector3(1.8, 0, 0))
		await ticks(1)
		e.lose(e.max_stuffing * 0.8)
		var own := e.rig.parts.values()
		var before := p.stuffing
		var rips: int = Game.stats.rips
		Input.action_press(&"use")
		await until(func() -> bool: return p.mode == Player.Mode.RIP, 0.5)
		var started := p.mode == Player.Mode.RIP
		var hurt := p.take_hit(30.0, p.global_position + Vector3.LEFT)
		var t := await until(func() -> bool: return p.mode != Player.Mode.RIP)
		Input.action_release(&"use")
		near("ripping a %s takes" % k, t, 0.6, 0.035, " s")
		check("nothing hurts Scrap during a rip", started and not hurt, "hit landed: %s" % hurt)
		near("a rip gives 20", p.stuffing - before + 0.8 * t, 20.0, 0.1)
		await ticks(120)
		var lying := parts_lying()
		check("one of its parts lands on the floor", lying.size() == 1 and lying[0].id in own and lying[0].can_sew(), ", ".join(lying.map(func(d: DroppedPart) -> String: return d.id)))
		check("the %s is dead and counted" % k, e.dead and Game.stats.rips == rips + 1, "dead %s" % e.dead)


func _ordinary_kill() -> void:
	var p := await stage()
	var least := INF
	var most := 0.0
	var parts := 0
	for i in 40:
		main.level.fluff.wipe()
		var e := main.level.rooms[1].spawn(["litter", "hugger", "weeper"][i % 3], p.global_position + Vector3(0, 0, -14))
		e.lose(e.max_stuffing)
		e.lose(e.max_stuffing)
		var worth := fluff_lying()
		least = minf(least, worth)
		most = maxf(most, worth)
		e.queue_free()
	await ticks(100)
	parts = parts_lying().size()
	check("a kill drops fluff worth 8 to 14, and no part", least >= 8.0 and most <= 14.0 and most - least > 2.0 and parts == 0, "40 kills: %.1f to %.1f, %d parts" % [least, most, parts])


func _fluff() -> void:
	var p := await stage()
	p.stuffing = 40.0
	main.level.fluff.drop(p.global_position + Vector3(2.6, 0.5, 0), 12.0, 4)
	await ticks(150)
	near("fluff is pulled in when Scrap is close", p.stuffing - 40.0 + 0.8 * 2.5, 12.0, 0.2)
	p.stuffing = 40.0
	main.level.fluff.drop(p.global_position + Vector3(9.0, 0.5, 0), 12.0, 4)
	await ticks(150)
	check("and not from across the room", p.stuffing < 40.0, "%.1f" % p.stuffing)


# =================================================================== C3: sewing

func lay(id: StringName, at: Vector3) -> DroppedPart:
	var d := DroppedPart.drop(id, 100.0, at + Vector3(0, 0.3, 0), Vector3.ZERO)
	await until(func() -> bool: return d.can_sew())
	return d


func _sewing() -> void:
	var p := await stage(1, Vector3(0, 0, -22), {&"head": &"rabbit_head"})
	var d := await lay(&"bear_head", p.global_position + Vector3(0.5, 0, 0))
	await ticks(2)
	check("standing over a part shows what it does", main.hud.card.visible, "card for %s" % (p.over.id if p.over else &"nothing"))
	Input.action_press(&"use")
	var t := await until(func() -> bool: return p.rig.parts[&"head"] == &"bear_head")
	Input.action_release(&"use")
	near("sewing takes", t, 1.2, 0.035, " s")
	near("the new part has 100 stitches", p.stitches[&"head"], 100.0, 0.0)
	await ticks(100)
	var lying := parts_lying()
	check("the part he had drops to the floor", not is_instance_valid(d) and lying.size() == 1 and lying[0].id == &"rabbit_head", ", ".join(lying.map(func(q: DroppedPart) -> String: return q.id)))


func _sewing_interrupted() -> void:
	var p := await stage()
	var d := await lay(&"rabbit_arm", p.global_position + Vector3(0.4, 0, 0))
	Input.action_press(&"use")
	await ticks(50)
	var was := p.mode
	var landed := p.take_hit(6.0, p.global_position + Vector3.LEFT)
	await ticks(60)
	Input.action_release(&"use")
	check("a hit interrupts sewing", was == Player.Mode.SEW and landed and p.mode == Player.Mode.FREE and p.rig.parts[&"arm_l"] == &"scrap_stump" and d.can_sew(), "hit at 0.8 s, still wearing %s, part still there: %s" % [p.rig.parts[&"arm_l"], d.can_sew()])
	p = await stage()
	d = await lay(&"rabbit_arm", p.global_position + Vector3(0.4, 0, 0))
	Input.action_press(&"use")
	await ticks(60)
	Input.action_release(&"use")
	await ticks(60)
	check("letting go of E stops it too", p.rig.parts[&"arm_l"] == &"scrap_stump" and d.can_sew(), "held 1.0 s, wearing %s" % p.rig.parts[&"arm_l"])


# =================================================================== C3: stitches

func _stitches() -> void:
	var p := await stage(1, Vector3(0, 0, -22), {&"head": &"bear_head"})
	p.take_hit(10.0, p.global_position + Vector3.LEFT)
	var after_hit: float = p.stitches[&"head"]
	check("being hit wears a part", after_hit < 100.0, "100 to %.1f" % after_hit)
	await ticks(60)
	var a := p.stuffing
	await tap(&"head")
	await ticks(40)
	check("using a part wears it", p.stitches[&"head"] < after_hit, "%.1f to %.1f" % [after_hit, p.stitches[&"head"]])
	var hits := 0
	while p.rig.parts[&"head"] == &"bear_head" and hits < 60:
		p.stuffing = 100.0
		p.immune = 0.0
		p.take_hit(10.0, p.global_position + Vector3.LEFT)
		hits += 1
		await ticks(2)
	check("at 0 stitches it falls off and leaves the bare version", p.rig.parts[&"head"] == &"scrap_head" and Game.stats.lost >= 1, "after %d more hits, now %s" % [hits, p.rig.parts[&"head"]])
	await ticks(120)
	var usable := parts_lying().filter(func(d: DroppedPart) -> bool: return d.can_sew()).size()
	check("a worn-out part can't be sewn back on", usable == 0, "%d usable on the floor" % usable)
	if a < 0.0:
		return


# =================================================================== C3: statuses, on Scrap and on them

func _unravelling() -> void:
	var p := await stage()
	var d := dummy(p.global_position + Vector3(0, 0, -9))
	await ticks(2)
	for who: Plush in [p, d]:
		who.stuffing = who.max_stuffing
		var a := who.stuffing
		who.start_unravel()
		who.global_position += Vector3(0.01, 0, 0)
		await ticks(1)
		var thread := [0]
		var t := await until(func() -> bool:
			thread[0] = maxi(thread[0], who._thread._pts.size() if who._thread and who._thread.active else 0)
			return who.unravel <= 0.0)
		var name_ := "Scrap" if who == p else "an enemy"
		near("%s unravels for" % name_, t, 4.0, 0.05, " s")
		near("%s loses stuffing three times as fast" % name_, (a - who.stuffing) / t, 2.4, 0.05, " a second")
		check("%s trails thread" % name_, thread[0] > 0, "red thread laid behind for %.0f s" % t)


func _pace(who: Plush) -> float:
	var a := who.global_position
	await ticks(40)
	return who.global_position.distance_to(a) / (40.0 * TICK)


func _soaked() -> void:
	var p := await stage()
	var d := dummy(p.global_position + Vector3(4, 0, -9))
	d.wants = p.global_position + Vector3(-60, 0, -9)
	Input.action_press(&"move_down")
	await ticks(20)
	var dry := {p: await _pace(p)}
	p.global_position = Vector3(0, 0, -22)
	d.global_position = Vector3(4, 0, -31)
	await ticks(20)
	dry[d] = await _pace(d)
	p.soak_through()
	d.soak_through()
	p.global_position = Vector3(0, 0, -22)
	d.global_position = Vector3(4, 0, -31)
	await ticks(20)
	near("Soaked, Scrap is 35% slower", 1.0 - (await _pace(p)) / dry[p], 0.35, 0.02)
	d.global_position = Vector3(4, 0, -31)
	near("Soaked, an enemy is 35% slower", 1.0 - (await _pace(d)) / dry[d], 0.35, 0.02)
	Input.action_release(&"move_down")
	for who: Plush in [p, d]:
		who.soak = 0.0
		who.burn = 0.0
		who.soak_through()
		who.ignite()
		check("%s can't burn while Soaked" % ("Scrap" if who == p else "an enemy"), who.burn == 0.0, "burn %.1f" % who.burn)
		near("%s stays Soaked for" % ("Scrap" if who == p else "an enemy"), await until(func() -> bool: return who.soak <= 0.0), 5.0, 0.05, " s")
		who.ignite()
		await ticks(5)
		who.soak_through()
		check("water puts %s out" % ("Scrap" if who == p else "an enemy"), who.burn == 0.0, "burn %.1f" % who.burn)


func _burning() -> void:
	var p := await stage()
	var d := dummy(p.global_position + Vector3(0, 0, -9))
	var beside := dummy(p.global_position + Vector3(1.7, 0, -9))
	var far := dummy(p.global_position + Vector3(7, 0, -9))
	await ticks(2)
	p.stuffing = 100.0
	p.ignite()
	d.ignite()
	var caught := await until(func() -> bool: return beside.burn > 0.0, 3.0)
	check("fire spreads to a toy beside it", caught >= 0.0 and far.burn == 0.0, "after %.1f s, and not to one 7 m away" % caught)
	await until(func() -> bool: return p.burn <= 0.0)
	check("Burning is heavy damage", 100.0 - p.stuffing > 25.0, "Scrap lost %.0f, an enemy %.0f" % [100.0 - p.stuffing, d.max_stuffing - d.stuffing])


## Luring them into candles is a real tactic: stand behind one and let a Hugger come.
func _candles() -> void:
	var p := await stage(2, Vector3(1.6, 0, -53.6))
	var h := main.level.rooms[2].spawn("hugger", Vector3(1.6, 0, -60.2)) as Hugger
	h.awake = true
	h.cool = 0.0
	var candle: Candle
	for c in main.level.candles():
		if Vector2(c.global_position.x - 1.6, c.global_position.z + 56.4).length() < 0.3:
			candle = c
	var t := await until(func() -> bool: return h.burn > 0.0, 8.0)
	check("a Hugger that charges through a candle burns", t >= 0.0 and candle.state == Candle.State.DOWN, "alight after %.1f s, candle down: %s" % [t, candle.state == Candle.State.DOWN])
	await ticks(200)
	check("and it hurts it", h.stuffing < h.max_stuffing - 15.0, "%.0f of %.0f left" % [h.stuffing, h.max_stuffing])


# =================================================================== C3: the trail, and coming apart

func _trail() -> void:
	var p := await stage(1, Vector3(0, 0, -14))
	var tr := main.level.trail
	Input.action_press(&"move_up")
	Input.action_press(&"move_right")
	await until(func() -> bool: return p.global_position.z < -36.0 or p.vel.length() < 0.1 and Game.stats.time < 0.0, 7.0)
	_let_go()
	var left := tr.size()
	var e := main.level.rooms[1].spawn("litter", Vector3(p.global_position.x + 0.3, 0, -16.5))
	e.awake = false
	var start := e.global_position
	p.stuffing = 100.0
	var follows := await until(func() -> bool: return e.following >= 0 or e.awake, 5.0)
	var by_trail := e.following >= 0
	await until(func() -> bool: return e.awake or e.dead, 12.0)
	check("a toy that crosses the trail follows it to Scrap", left > 10 and follows >= 0.0 and by_trail and start.distance_to(p.global_position) > float(Balance.data.litter.sight) + 2.0 and e.awake, "%d pieces laid, picked up from %.0f m away, found him" % [left, start.distance_to(p.global_position)])
	e.queue_free()
	tr.wipe()
	tr.add(Vector3(0, 0, -20))
	p.stuffing = 100.0
	await ticks(39 * 60)
	var at39 := tr.near(Vector3(0, 0, -20), 0.4) >= 0
	p.stuffing = 100.0
	await ticks(2 * 60)
	check("the trail lasts 40 seconds", at39 and tr.near(Vector3(0, 0, -20), 0.4) < 0, "there at 39 s: %s, there at 41 s: %s" % [at39, tr.near(Vector3(0, 0, -20), 0.4) >= 0])


func _coming_apart() -> void:
	var p := await stage(1, Vector3(0, 0, -22), {&"head": &"bear_head", &"arm_l": &"rabbit_arm"})
	main.level.checkpoint = Level.BOX
	var deaths: int = Game.stats.deaths
	p.stuffing = 0.5
	var t := await until(func() -> bool: return p.dead, 3.0)
	await ticks(30)
	check("at 0 he comes apart", t >= 0.0 and main.hud.gone.visible and main.hud.gone.text == "You came apart.", "after %.2f s: \"%s\"" % [t, main.hud.gone.text])
	var back := await until(func() -> bool: return not p.dead, 6.0)
	await ticks(5)
	check("and wakes at the last checkpoint", back >= 0.0 and main.level.room_at(p.global_position) == Level.BOX and Game.stats.deaths == deaths + 1, "in %s after %.1f s" % [LevelData.NAMES[main.level.room_at(p.global_position)], back])
	check("in the same parts, at half stitches", p.rig.parts[&"head"] == &"bear_head" and p.rig.parts[&"arm_l"] == &"rabbit_arm" and p.stitches[&"head"] == 50.0 and p.stitches[&"arm_l"] == 50.0, "%s %.0f, %s %.0f" % [p.rig.parts[&"head"], p.stitches[&"head"], p.rig.parts[&"arm_l"], p.stitches[&"arm_l"]])


# =================================================================== C3: every part on every slot it fits

## Wear it, press its button, and see what that does.
func _every_part() -> void:
	var tried := 0
	for id: StringName in Parts.DB:
		if id == &"heart":
			continue
		for slot in PlushRig.SLOTS:
			if not Parts.fits(id, slot):
				continue
			tried += 1
			await _try_part(id, slot)
	check("every part on every slot it fits", tried == 20, "%d combinations" % tried)


func _use(slot: StringName, at: Vector3) -> void:
	point_at(at)
	match slot:
		&"arm_r":
			Input.action_press(&"stand")
			await tap(&"arm_right")
			Input.action_release(&"stand")
		&"arm_l":
			await tap(&"arm_left")
		_:
			await tap(slot)


func _try_part(id: StringName, slot: StringName) -> void:
	var a: StringName = Parts.info(id).act
	var p := await stage(5, Vector3(-54, 0, -84), {slot: id})
	var ahead := dummy(p.global_position + Vector3(1.75, 0, 0))
	var side := dummy(p.global_position + Vector3(0.3, 0, 1.9))
	var beyond := dummy(p.global_position + Vector3(5.2, 0, 0.8))
	await ticks(2)
	for d: Dummy in [ahead, side, beyond]:
		d.stuffing = 90.0
	p.stuffing = 60.0
	var from := p.global_position
	var was := ahead.global_position
	await _use(slot, ahead.global_position)
	var began := p.act
	var label := "%s as %s" % [Parts.info(id).name, Parts.SLOT_NAME[slot]]
	var most := {"stun": 0.0, "side": 0.0, "beyond": 0.0, "hop": 0.0, "flew": false}
	for i in 75:
		await ticks(1)
		most.stun = maxf(most.stun, ahead.stun)
		most.side = maxf(most.side, side.stun)
		most.beyond = maxf(most.beyond, beyond.stun)
		most.hop = maxf(most.hop, p.rig.hop)
		most.flew = most.flew or p.flying
	var lost := 90.0 - ahead.stuffing
	var moved := p.global_position.distance_to(from)
	# "Heavy", "slow" and "strong" mean next to the other parts, so the numbers can be tuned freely.
	var acts: Dictionary = Balance.data.acts
	match a:
		&"none":
			check(label + " does nothing", began == &"" and lost == 0.0, "no attack, no damage")
		&"butt", &"slap":
			check(label + " is feeble", began == a and lost > 0.0 and lost <= 8.0, "%s for %.1f" % [a, lost])
		&"dodge":
			check(label + " is a short dodge", began == a and moved > 1.5 and moved < 3.5, "%.1f m" % moved)
		&"shriek":
			check(label + " stuns everything nearby for 1 s", began == a and absf(most.stun - 1.0) < 0.05 and absf(most.side - 1.0) < 0.05 and absf(most.beyond - 1.0) < 0.05, "three toys, %.2f, %.2f and %.2f s" % [most.stun, most.side, most.beyond])
		&"jab":
			var hits := 0
			var last := ahead.stuffing
			var worst := 0.0
			if slot == &"arm_r":
				Input.action_press(&"stand")
			point_at(ahead.global_position)
			Input.action_press(&"arm_right" if slot == &"arm_r" else &"arm_left")
			for i in 120:
				ahead.stuffing = maxf(ahead.stuffing, 60.0)
				last = ahead.stuffing
				ahead.global_position = p.global_position + Vector3(1.75, 0, 0)
				await ticks(1)
				if last - ahead.stuffing > 2.0:
					hits += 1
					worst = maxf(worst, last - ahead.stuffing)
			_let_go()
			check(label + " jabs very fast and Unravels", began == a and hits >= 8 and ahead.unravel > 0.0 and worst < 7.0, "%d hits in 2 s for %.1f each, unravelling" % [hits, worst])
		&"hop":
			check(label + " hops far, over an enemy", began == a and moved > 4.5 and most.flew and most.hop > 1.2 and p.global_position.x > was.x + 1.0, "%.1f m, %.1f m high" % [moved, most.hop])
		&"bite":
			check(label + " bites one hard and restores 10", began == a and lost > 1.5 * maxf(acts.slam.damage, maxf(acts.sweep.damage, acts.jab.damage)) and side.stuffing == 90.0 and absf(p.stuffing - 60.0 + 77.0 * TICK * 0.8 - 10.0) < 0.3, "%.0f damage, %+.1f stuffing before leaking" % [lost, p.stuffing - 60.0 + 77.0 * TICK * 0.8])
		&"slam":
			var bear := ahead.global_position.distance_to(was)
			var side_lost := 90.0 - side.stuffing
			# How far depends on weight, so throw a light one as well.
			p = await stage(5, Vector3(-54, 0, -84), {slot: id})
			var light := dummy(p.global_position + Vector3(1.75, 0, 0), &"rabbit", "litter")
			await ticks(2)
			var stood := light.global_position
			await _use(slot, stood)
			await ticks(75)
			var rabbit := light.global_position.distance_to(stood)
			check(label + " is slow, hurts an area and throws them back", began == a and lost >= 1.5 * float(acts.sweep.damage) and side_lost > 0.0 and float(acts.slam.windup) > maxf(acts.sweep.windup, maxf(acts.jab.windup, acts.combo.windup)) and bear > 0.15 and rabbit > 1.5, "%.0f and %.0f damage, a rabbit thrown %.1f m, a bear %.1f m" % [lost, side_lost, rabbit, bear])
		&"barge":
			check(label + " knocks them down", began == a and moved > 2.0 and lost > 0.0 and most.stun > 0.8, "%.0f damage, down for %.1f s" % [lost, most.stun])
		&"spray":
			var f := FirePatch.new()
			main.level.add_child(f)
			f.global_position = p.global_position + Vector3(3.0, 0, 0)
			main.level._fires.append(f)
			var soaked: bool = ahead.soak > 0.0 or most.stun > 9.0
			p.cool[&"head"] = 0.0
			await _use(slot, f.global_position)
			await ticks(70)
			check(label + " Soaks them and puts out fire", began == a and soaked and side.soak == 0.0 and (not is_instance_valid(f) or f.left <= 0.4), "Soaked in the cone, dry beside it, fire out")
		&"sweep":
			var dry := lost
			var wide := 90.0 - side.stuffing
			ahead.stuffing = 90.0
			ahead.global_position = p.global_position + Vector3(1.75, 0, 0)
			ahead.soak_through()
			await _use(slot, ahead.global_position)
			await ticks(40)
			near(label + " does double damage to the Soaked", (90.0 - ahead.stuffing) / maxf(dry, 0.01), 2.0, 0.01, " times")
			check(label + " sweeps wide", began == a and wide > 0.0, "%.0f to one in front, %.0f to one beside" % [dry, wide])
		&"stomp":
			p.soak = 0.0
			p.soak_through()
			check(label + " stomps a shockwave, and he can't be Soaked", began == a and lost > 0.0 and side.stuffing < 90.0 and p.soak == 0.0, "%.0f and %.0f damage, soak %.0f" % [lost, 90.0 - side.stuffing, p.soak])
		&"combo":
			var blows := PackedFloat32Array([lost])
			for i in 2:
				ahead.stuffing = 90.0
				ahead.global_position = p.global_position + Vector3(1.75, 0, 0)
				p._combo_left = 0.5
				await _use(slot, ahead.global_position)
				await ticks(26)
				blows.append(90.0 - ahead.stuffing)
			check(label + " is a strong three-hit combo", began == a and blows[0] > float(acts.sweep.damage) and blows[1] > float(acts.sweep.damage) and blows[2] > blows[0] * 1.5 and blows[0] + blows[1] + blows[2] > 2.0 * float(acts.slam.damage), "%.0f, %.0f, %.0f" % [blows[0], blows[1], blows[2]])


func _golden_arm() -> void:
	var p := await stage(1, Vector3(-4, 0, -22), {&"arm_r": &"fox_arm"})
	for i in 40:
		p.stuffing = 100.0
		p.immune = 0.0
		p.take_hit(12.0, p.global_position + Vector3.LEFT)
		p.cool[&"arm_r"] = 0.0
		p.use_part(&"arm_r", Vector3.RIGHT)
		await ticks(6)
	near("The Favourite's arm never loses stitches", p.stitches[&"arm_r"], 100.0, 0.0)


# =================================================================== C3: the rooms, the three enemies, the boss, the ending

func _level() -> void:
	var says := true
	var packs := PackedStringArray()
	var fair := true
	for i in LevelData.ROOMS.size():
		var r: Dictionary = LevelData.ROOMS[i]
		says = says and r.says.size() in [1, 2]
	for room: String in Balance.data.waves:
		var sizes := PackedStringArray()
		for w: Dictionary in Balance.data.waves[room]:
			var n: int = w.foes.filter(func(f: Array) -> bool: return f[0] == "litter").size()
			if n > 0:
				sizes.append(str(n))
				fair = fair and n >= 3 and n <= 5
		packs.append("%s %s" % [room, ", ".join(sizes)])
	fair = fair and int(Balance.data.favourite.howl.count) in [3, 4, 5]
	check("six rooms, each with a line or two of narration", LevelData.ROOMS.size() == 6 and says, ", ".join(LevelData.NAMES))
	check("The Litter hunts in packs of 3 to 5", fair, "%s; called by The Favourite: %d" % ["; ".join(packs), int(Balance.data.favourite.howl.count)])


## Walk into the Nave, clear it, and walk out.
func _doors() -> void:
	var p := await stage(1, Vector3(0, 0, -12))
	var room := main.level.rooms[1]
	room.state = Room.State.QUIET
	room.wave = -1
	main.level.forget()
	await ticks(3)
	var open_before := not room.entry.shut and not room.exit.shut
	p.global_position = Vector3(0, 0, -17)
	var t := await until(func() -> bool: return room.state == Room.State.FIGHT, 2.0)
	await ticks(3)
	var shut := room.entry.shut and room.exit.shut
	var sealed := not main.level.nav.clear(Vector3(0, 0, -40), Vector3(0, 0, -44.5))
	var n := 0
	var waves := room.waves().size()
	for i in 60 * 60:
		p.stuffing = 100.0
		p.immune = 1.0
		for e in room.foes.duplicate():
			if is_instance_valid(e) and not e.dead and e._falling <= 0.0:
				e.held = false
				e.stuffing = 0.0
				e.die()
				n += 1
		if room.state == Room.State.WON:
			break
		await ticks(1)
	await ticks(3)
	check("doors close when a fight starts and open when it is won", open_before and t >= 0.0 and shut and sealed and not room.entry.shut and not room.exit.shut, "open, then shut, then open after %d toys in %d waves" % [n, waves])


func _litter() -> void:
	var p := await stage(1, Vector3(0, 0, -26))
	for i in 5:
		main.level.rooms[1].spawn("litter", p.global_position + Vector3(cos(i * 1.2566), 0, sin(i * 1.2566)) * 4.5).awake = true
	var at_once := 0
	var circled := 0.0
	var darts := 0
	var was := {}
	for i in 60 * 14:
		p.stuffing = 100.0
		var now := 0
		for e in Game.enemies():
			if e.act == &"dart":
				now += 1
				if not was.get(e, false):
					darts += 1
			was[e] = e.act == &"dart"
			if e.act == &"":
				circled += absf(e.flat_to(p.global_position).length() - 3.7)
		at_once = maxi(at_once, now)
		await ticks(1)
	check("The Litter circle, then dart in", darts >= 6 and at_once <= 2 and circled / (60.0 * 14.0 * 5.0) < 1.5, "%d darts in 14 s, never more than %d at once" % [darts, at_once])


func _hugger() -> void:
	var p := await stage(2, Vector3(-1.0, 0, -58.8))
	p.rig.fill = 1.0
	var h := main.level.rooms[2].spawn("hugger", Vector3(4.6, 0, -58.8)) as Hugger
	h.awake = true
	h.cool = 0.0
	h._swat = 99.0
	var t := await until(func() -> bool: return p.mode == Player.Mode.HELD, 12.0)
	var a := p.stuffing
	await ticks(60)
	check("a Hugger charges, grabs and squeezes", t >= 0.0 and p.stuffing < a - 5.0, "caught after %.1f s, losing %.1f a second" % [t, a - p.stuffing])
	var mashes := 0
	while p.mode == Player.Mode.HELD and mashes < 40:
		Input.action_press(&"arm_right" if mashes % 2 else &"arm_left")
		await ticks(1)
		_let_go()
		await ticks(3)
		mashes += 1
	check("mashing gets him out", p.mode == Player.Mode.FREE and mashes <= 15, "%d presses" % mashes)


func _weeper() -> void:
	var p := await stage(1, Vector3(0, 0, -26))
	var w := main.level.rooms[1].spawn("weeper", p.global_position + Vector3(2.0, 0, -1.0)) as Weeper
	var friend := dummy(p.global_position + Vector3(-7, 0, -8))
	w.awake = true
	w.cool = 0.0
	var wet := await until(func() -> bool: return p.soak > 0.0, 10.0)
	await ticks(180)
	var gaps := 0.0
	for i in 240:
		p.stuffing = 100.0
		gaps += w.flat_to(p.global_position).length() / 240.0
		await ticks(1)
	check("a Weeper keeps its distance and sprays water", wet >= 0.0 and gaps > 3.6, "Soaked after %.1f s, stands %.1f m off" % [wet, gaps])
	friend.queue_free()
	await ticks(2)
	w.end_act()
	var from := w.flat_to(p.global_position).length()
	var sprays := 0
	for i in 60 * 5:
		p.stuffing = 100.0
		if w.act == &"weep" and w.act_t < TICK * 1.5:
			sprays += 1
		await ticks(1)
	check("alone, it flees", w.flat_to(p.global_position).length() > from + 3.0 and sprays == 0, "%.1f m away, then %.1f m" % [from, w.flat_to(p.global_position).length()])


func _key_event(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


# =================================================================== the controls table, with real keys and a real pointer

var _over := Vector2.ZERO


func _press(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)


func _click(button: MouseButton, on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = on
	e.position = _over
	e.global_position = _over
	Input.parse_input_event(e)


func _hover(q: Vector3) -> void:
	_over = get_viewport().get_screen_transform() * main.camera.unproject_position(q)
	var e := InputEventMouseMotion.new()
	e.position = _over
	e.global_position = _over
	Input.parse_input_event(e)
	await ticks(2)


## In the middle of the picture, where a player would see him.
func _in_view(at: Vector3, wear: Dictionary) -> Player:
	var p := await stage(5, at, wear)
	main.camera.snap()
	await ticks(2)
	return p


func _controls() -> void:
	# A different part everywhere, so that what happens says which button it was.
	var wear := {&"head": &"bear_head", &"arm_l": &"bear_arm", &"arm_r": &"rabbit_arm", &"legs": &"rabbit_legs"}
	var here := Vector3(-50, 0, -84)
	var p := await _in_view(here, wear)
	await _hover(here + Vector3(3.5, 0, 0))
	_click(MOUSE_BUTTON_LEFT, true)
	await ticks(40)
	var went := p.global_position - here
	check("holding left mouse on the ground walks there", went.x > 1.5 and absf(went.z) < 0.6 and p.act == &"", "%.1f m towards it in 0.7 s" % went.length())
	var from := p.global_position
	_press(KEY_W, true)
	await ticks(40)
	went = p.global_position - from
	check("a key overrides the mouse", went.normalized().dot(Vector3(-1, 0, -1).normalized()) > 0.9 and went.length() > 0.8, "still holding the mouse, W took him %.1f m the other way" % went.length())
	_press(KEY_W, false)
	_click(MOUSE_BUTTON_LEFT, false)
	var ways := PackedStringArray()
	for row: Array in [[KEY_W, Vector3(-1, 0, -1), "up"], [KEY_A, Vector3(-1, 0, 1), "left"], [KEY_S, Vector3(1, 0, 1), "down"], [KEY_D, Vector3(1, 0, -1), "right"]]:
		p = await _in_view(here, wear)
		_press(row[0], true)
		await ticks(30)
		_press(row[0], false)
		went = p.global_position - here
		if went.length() > 1.0 and went.normalized().dot((row[1] as Vector3).normalized()) > 0.98:
			ways.append(row[2])
	check("W A S D moves up, left, down and right on the screen", ways.size() == 4, ", ".join(ways))
	p = await _in_view(here, wear)
	var d := dummy(here + Vector3(5.5, 0, 0))
	await _hover(d.global_position + Vector3(0, 0.6, 0))
	_click(MOUSE_BUTTON_LEFT, true)
	var t := await until(func() -> bool: return d.stuffing < 90.0, 4.0)
	var used := p.act
	_click(MOUSE_BUTTON_LEFT, false)
	check("left mouse on an enemy walks into range, then uses the right arm", t > 0.2 and used == &"jab" and p.global_position.distance_to(here) > 2.0, "walked %.1f m, then %s after %.1f s" % [p.global_position.distance_to(here), used, t])
	p = await _in_view(here, wear)
	d = dummy(here + Vector3(5.5, 0, 0))
	await _hover(d.global_position + Vector3(0, 0.6, 0))
	_press(KEY_SHIFT, true)
	_click(MOUSE_BUTTON_LEFT, true)
	await until(func() -> bool: return p.act != &"", 1.0)
	used = p.act
	await ticks(30)
	_click(MOUSE_BUTTON_LEFT, false)
	_press(KEY_SHIFT, false)
	check("Shift and left mouse attacks on the spot", used == &"jab" and p.global_position.distance_to(here) < 0.3, "%s, having moved %.1f m" % [used, p.global_position.distance_to(here)])
	for row: Array in [["right mouse uses the left arm", MOUSE_BUTTON_RIGHT, KEY_NONE, &"slam"], ["Q uses the head", MOUSE_BUTTON_NONE, KEY_Q, &"bite"], ["Space uses the legs", MOUSE_BUTTON_NONE, KEY_SPACE, &"hop"]]:
		p = await _in_view(here, wear)
		d = dummy(here + Vector3(1.75, 0, 0))
		await _hover(d.global_position)
		for on: bool in [true, false]:
			if row[2] == KEY_NONE:
				_click(row[1], on)
			else:
				_press(row[2], on)
			if on:
				await until(func() -> bool: return p.act != &"", 1.0)
				used = p.act
		check(row[0], used == row[3], String(used))
	p = await _in_view(here, wear)
	d = dummy(here + Vector3(1.4, 0, 0))
	await ticks(2)
	d.stuffing = 20.0
	d.come_loose()
	await ticks(4)
	_press(KEY_E, true)
	await ticks(4)
	_press(KEY_E, false)
	await until(func() -> bool: return d.dead, 2.0)
	check("tapping E rips a loose enemy", d.dead and Game.stats.rips > 0, "torn open")
	p = await _in_view(here, wear)
	lay(&"elephant_head", here + Vector3(0.3, 0, 0))
	await ticks(20)
	_press(KEY_E, true)
	await until(func() -> bool: return p.rig.parts[&"head"] == &"elephant_head", 2.0)
	_press(KEY_E, false)
	check("holding E sews on the part he stands over", p.rig.parts[&"head"] == &"elephant_head", "now wearing %s" % p.rig.parts[&"head"])


## The brief's limits on lighting, room by room.
func _lamps() -> void:
	var worst := 0
	var said := PackedStringArray()
	var suns := 9
	for i in main.level.rooms.size():
		await stage(i, main.level.start_of(i))
		await ticks(3)
		var n := 0
		suns = 0
		for l in main.level.find_children("*", "Light3D", true, false):
			if (l as Light3D).is_visible_in_tree() and (l as Light3D).shadow_enabled:
				if l is DirectionalLight3D:
					suns += 1
				else:
					n += 1
		worst = maxi(worst, n)
		said.append("%s %d" % [LevelData.NAMES[i], n])
	var env: Environment = (main.level.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	check("one shadowed moon and at most four shadowed lamps in view", suns == 1 and worst <= 4, ", ".join(said))
	check("glow on, light fog, no SDFGI", env.glow_enabled and env.fog_enabled and not env.sdfgi_enabled, "glow %s, fog %.4f, SDFGI %s" % [env.glow_enabled, env.fog_density, env.sdfgi_enabled])


func _pausing() -> void:
	var p := await stage()
	await _key_event(KEY_F3)
	var fps := main._fps.visible
	await _key_event(KEY_F3)
	check("F3 shows and hides the frame rate", fps and not main._fps.visible, "on, then off")
	await _key_event(KEY_ESCAPE)
	var up := get_tree().paused and main.menus.pause.visible
	var a := p.stuffing
	var t: float = Game.stats.time
	for i in 120:
		await get_tree().process_frame
	check("Esc pauses everything", up and p.stuffing == a and Game.stats.time == t, "stuffing and clock unchanged for 2 s")
	main.menus._volume.value = 0.5
	near("the volume slider works", Sfx.volume(), 0.5, 0.01)
	main.menus._volume.value = 0.8
	var words := PackedStringArray()
	for b in main.menus.pause.find_children("*", "Button", true, false):
		words.append((b as Button).text)
	check("pause offers resume, restart, fullscreen and quit", words.size() == 4 and words[0] == "Resume" and words[1] == "Restart" and words[2].begins_with("Fullscreen") and words[3] == "Quit", ", ".join(words))
	await _key_event(KEY_ESCAPE)
	await ticks(30)
	check("Esc resumes", not get_tree().paused and not main.menus.pause.visible and p.stuffing < a, "leaking again")
	Game.stats.rips = 5
	main.menus.restart.emit()
	await until(func() -> bool: return Game.running, 8.0)
	check("restart begins again in The Box", Game.stats.rips == 0 and Game.stats.time < 0.5 and main.level.room_at(main.player.global_position) == 0 and main.level.checkpoint == 0, "%d rips, %.1f s, in %s" % [Game.stats.rips, Game.stats.time, LevelData.NAMES[main.level.room_at(main.player.global_position)]])


func _favourite() -> void:
	var p := await stage(5, Vector3(-48, 0, -76), {&"head": &"bear_head", &"arm_l": &"bear_arm", &"arm_r": &"bear_arm", &"legs": &"bear_legs"})
	var room := main.level.rooms[5]
	room.state = Room.State.QUIET
	main.level.forget()
	await ticks(3)
	var b := room.boss
	p.global_position = Vector3(-48, 0, -84)
	await until(func() -> bool: return room.state == Room.State.FIGHT, 3.0)
	var bar := await until(func() -> bool: return not Game.cutscene and main.hud.ribbon.who == b, 14.0)
	check("The Favourite is waiting at the High Altar", b != null and bar >= 0.0 and room.entry.shut and b.phase == 1, "ribbon up after %.1f s, door shut" % bar)
	var keep := func() -> void:
		p.stuffing = 100.0
	var seen := {}
	for i in 60 * 16:
		keep.call()
		if b.act != &"":
			seen[b.act] = true
		await ticks(1)
	check("phase 1: sweeping combos and a pounce", seen.has(&"sweep") and seen.has(&"pounce") and not seen.has(&"spin") and not seen.has(&"frenzy"), ", ".join(seen.keys()))
	b.immune = 0.0
	b.lose(b.stuffing - b.max_stuffing * 0.61)
	var whole: bool = b.phase == 1 and b.rig.parts[&"arm_r"] == &"fox_arm"
	b.lose(b.max_stuffing * 0.02)
	await ticks(150)
	var arm: DroppedPart
	for d in parts_lying():
		if d.id == &"fox_arm":
			arm = d
	check("at 60% its arm tears off and can be sewn on", whole and b.phase == 2 and b.rig.parts[&"arm_r"] == &"" and arm != null and arm.can_sew(), "at 61%%: whole; at 59%%: phase %d, arm on the floor" % b.phase)
	seen.clear()
	var called := 0
	var lit := main.level.candles().filter(func(c: Candle) -> bool: return c.state == Candle.State.LIT).size()
	var least := lit
	for i in 60 * 32:
		keep.call()
		if b.act != &"":
			seen[b.act] = true
		called = maxi(called, Game.enemies().filter(func(q: Plush) -> bool: return q is Litter).size())
		least = mini(least, main.level.candles().filter(func(c: Candle) -> bool: return c.state == Candle.State.LIT).size())
		await ticks(1)
	check("phase 2: calls The Litter and knocks over candles", called >= 3 and least < lit and seen.has(&"spin"), "%d called, %d of %d candles down; %s" % [called, lit - least, lit, ", ".join(seen.keys())])
	b.immune = 0.0
	b.lose(b.stuffing - b.max_stuffing * 0.24)
	check("below 25% it is desperate", b.phase == 3, "phase %d at 24%%" % b.phase)
	seen.clear()
	for i in 60 * 7:
		keep.call()
		if b.act != &"":
			seen[b.act] = true
		await ticks(1)
	check("phase 3: frenzy, trailing stuffing", seen.has(&"frenzy") and main.level.boss_trail.size() > 5, "%s; %d scraps behind it" % [", ".join(seen.keys()), main.level.boss_trail.size()])
	b.immune = 0.0
	b.lose(b.stuffing - b.max_stuffing * 0.105)
	var before := b.loose
	b.lose(b.max_stuffing * 0.01)
	check("it is Loose at 10%", not before and b.loose, "at 10.5%: %s, at 9.5%: %s".replace("%:", "%%:") % [before, b.loose])
	for i in 60:
		b.lose(100.0)
	check("only the last rip can finish it", not b.dead, "%.0f stuffing left after 60 more blows" % b.stuffing)
	p.global_position = b.global_position + Vector3(1.6, 0, 1.0)
	p.stun = 0.0
	await ticks(30)
	p.immune = 1.0
	await tap(&"use")
	var heart: DroppedPart
	await until(func() -> bool: return b.dead, 3.0)
	await ticks(150)
	for d in parts_lying():
		if d.id == &"heart":
			heart = d
	check("the kill pulls out its heart", b.dead and heart != null and heart.can_sew(), "heart on the floor")
	if heart == null:
		return
	p.global_position = heart.global_position + Vector3(0.3, 0, 0.3)
	await ticks(5)
	Input.action_press(&"use")
	var sewn := await until(func() -> bool: return main.ended, 4.0)
	Input.action_release(&"use")
	var a := p.stuffing
	var texts := PackedStringArray()
	var card := -1.0
	for i in 60 * 20:
		var line: String = main.hud.said()
		if line != "" and (texts.is_empty() or texts[-1] != line):
			texts.append(line)
		if main.menus.card.visible:
			card = i * TICK
			break
		await ticks(1)
	check("sewing the heart in stops the leak and the music", sewn >= 0.0 and p.whole and p.stuffing == a and Sfx.playing == &"", "leak 0, music silent")
	check("\"You are loved.\" then \"For now.\"", texts.size() >= 2 and texts[-2] == "You are loved." and texts[-1] == "For now.", " / ".join(texts))
	var rows := PackedStringArray()
	for l in main.menus.card.find_children("*", "Label", true, false):
		rows.append((l as Label).text)
	var words := PackedStringArray()
	for q in main.menus.card.find_children("*", "Button", true, false):
		words.append((q as Button).text)
	var all := " ".join(rows)
	check("then a card with time, rips, parts lost and stuffing spilled", card > 0.0 and "Time" in all and "torn" in all and "lost" in all and "spilled" in all and words.size() == 2, "after %.1f s: %s; buttons: %s" % [card, " | ".join(rows), ", ".join(words)])

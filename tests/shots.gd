extends Node
## Takes the pictures for the art review out of the real game: its own rooms, camera, lights and HUD.
##   godot --path . --rendering-method forward_plus --audio-driver Dummy res://tests/shots.tscn -- --shots --out=shots [--only=nave,rip] [--jpg]

const PLAIN := {}
const WORN := {&"head": &"scrap_head", &"arm_l": &"rabbit_arm", &"arm_r": &"scrap_arm", &"legs": &"scrap_legs"}
const MIXED := {&"head": &"rabbit_head", &"arm_l": &"elephant_arm", &"arm_r": &"bear_arm", &"legs": &"rabbit_legs"}

var main: Main
var out := "res://shots"
var only := PackedStringArray()
var taken := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = Game.args.get("out", out)
	only = String(Game.args.get("only", "")).split(",", false)
	Game.args["shots"] = "1"
	Game.args["seed"] = Game.args.get("seed", "7")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		DisplayServer.window_set_position(DisplayServer.screen_get_position())
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await until(func() -> bool: return main.menus.title.visible)
	for s: String in ["title", "box", "nave", "chapel", "sewing", "font", "altar", "litter", "hugger", "weeper", "fire", "rip", "sew", "hud", "died", "boss", "ending", "pause", "strips", "run"]:
		if (only.is_empty() and s not in ["strips", "run"]) or s in only:
			await call("_" + s)
	print("SHOTS OK: %d" % taken)
	Game.leave()


func until(test: Callable, limit := 20.0) -> void:
	var t := 0.0
	while not test.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > limit:
			push_error("gave up waiting in the picture script")
			return


func secs(t: float) -> void:
	await Game.wait(t, true)


func save(file: String) -> void:
	await RenderingServer.frame_post_draw
	keep(get_viewport().get_texture().get_image(), file)


## Write a picture down, and say how much is in it: a blank one has no contrast.
func keep(img: Image, file: String) -> void:
	if Game.args.has("jpg"):
		img.save_jpg("%s/%s.jpg" % [out, file], 0.9)
	else:
		img.save_png("%s/%s.png" % [out, file])
	taken += 1
	var small := img.duplicate() as Image
	small.resize(64, 36, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	var squares := 0.0
	for y in 36:
		for x in 64:
			var l := small.get_pixel(x, y).get_luminance()
			sum += l
			squares += l * l
	print("SHOT %s %dx%d contrast %.3f" % [file, img.get_width(), img.get_height(), sqrt(maxf(0.0, squares / 2304.0 - pow(sum / 2304.0, 2.0)))])


## Stand Scrap somewhere, dressed, with the story already told.
func stage(room: int, at: Vector3, wear := PLAIN, stuffing := 82.0, face := Vector3(-1, 0, -1)) -> Player:
	if not main.playing:
		main.menus.hide_all()
		main.begin()
		await secs(2.4)
	for r in main.level.rooms:
		r.state = Room.State.QUIET
	main.level.restore()
	for s in PlushRig.SLOTS:
		main.player.rig.set_part(s, wear.get(s, Parts.bare(s)))
	main.skip_to(room)
	var p := main.player
	p.revive(at)
	p.stuffing = stuffing
	p.rig.fill = p.fraction()
	p.facing = face.normalized()
	for s in PlushRig.SLOTS:
		p.stitches[s] = 78.0 if not Parts.is_bare(p.rig.parts[s]) else 100.0
	main.hud.hush()
	main.hud._root.modulate.a = 1.0
	main.camera.snap()
	return p


func foes() -> Array[Plush]:
	return Game.enemies()


func _title() -> void:
	await secs(3.2)
	await save("title")


func _box() -> void:
	await stage(0, Vector3(1.2, 0, 1.6), PLAIN, 96.0, Vector3(-0.3, 0, -1))
	main._told.clear()
	main.hud.tell(LevelData.ROOMS[0].says)
	await secs(1.6)
	await save("room_1_box")


func _nave() -> void:
	await stage(1, Vector3(0.0, 0, -17.8), PLAIN, 90.0)
	await secs(1.5)
	await save("room_2_nave")
	await stage(1, Vector3(0.0, 0, -34.5), WORN, 72.0)
	await secs(1.2)
	await save("room_2_nave_far")


func _chapel() -> void:
	await stage(2, Vector3(0.6, 0, -53.6), WORN, 80.0)
	await secs(1.6)
	await save("room_3_chapel")
	await stage(2, Vector3(-7.4, 0, -61.0), WORN, 66.0)
	await secs(1.0)
	await save("room_3_chapel_far")


func _sewing() -> void:
	await stage(3, Vector3(-22.4, 0, -53.4), WORN, 60.0)
	await secs(1.8)
	await save("room_4_sewing")


func _font() -> void:
	await stage(4, Vector3(-41.0, 0, -52.6), MIXED, 84.0)
	await secs(1.6)
	await save("room_5_font")


func _altar() -> void:
	main._met = true
	var p := await stage(5, Vector3(-46.2, 0, -89.4), MIXED, 90.0, Vector3(-0.3, 0, -1))
	main.hud.hush()
	await secs(0.1)
	main.camera.stare_at = Vector3(-47.6, 0, -94.2)
	main.camera.zoom = 1.25
	main.camera.snap()
	await secs(1.2)
	await save("room_6_altar")
	main.camera.stare_at = Vector3.INF
	main.camera.zoom = 1.0
	p.calm()


func _litter() -> void:
	await stage(1, Vector3(0.0, 0, -22.0), PLAIN, 74.0)
	await until(func() -> bool: return foes().any(func(e: Plush) -> bool: return e.act == &"dart" and e.act_t > 0.38))
	await save("enemy_litter")


func _hugger() -> void:
	var p := await stage(2, Vector3(-1.0, 0, -53.8), WORN, 74.0)
	await until(func() -> bool: return foes().any(func(e: Plush) -> bool: return e.act == &"charge" and e.act_t > 0.66))
	await save("enemy_hugger")
	await until(func() -> bool: return p.mode == Player.Mode.HELD, 8.0)
	await secs(0.5)
	await save("enemy_hugger_squeeze")


func _weeper() -> void:
	await stage(4, Vector3(-44.8, 0, -50.4), WORN, 74.0)
	await until(func() -> bool: return foes().any(func(e: Plush) -> bool: return e is Weeper and e.act == &"weep" and e.act_t > 0.95))
	await save("enemy_weeper")


func _fire() -> void:
	var p := await stage(2, Vector3(-3.8, 0, -55.0), WORN, 74.0)
	await secs(0.5)
	for c in main.level.candles():
		if c.global_position.distance_to(p.global_position) < 4.0:
			c.topple(foes()[0].global_position - c.global_position)
	for e in foes():
		if e is Hugger:
			e.global_position = Vector3(-5.6, 0, -58.6)
			e.ignite()
	await secs(0.9)
	await save("fire")


func _rip() -> void:
	var p := await stage(1, Vector3(0.0, 0, -22.0), WORN, 58.0)
	await secs(0.3)
	var e := main.level.rooms[1].spawn("hugger", p.global_position + Vector3(-1.5, 0, -1.2))
	e.stuffing = 20.0
	e.come_loose()
	await secs(0.9)
	await save("loose")
	p._try_rip()
	await until(func() -> bool: return p._torn and Engine.time_scale < 0.1)
	await save("rip")
	await secs(0.25)
	await save("rip_after")


func _sew() -> void:
	var p := await stage(3, Vector3(-24.0, 0, -52.0), PLAIN, 64.0, Vector3(1, 0, 1))
	var d := DroppedPart.drop(&"rabbit_arm", 100.0, p.global_position + Vector3(0.45, 0.4, 0.45), Vector3.ZERO)
	await until(func() -> bool: return p.over == d)
	await secs(0.5)
	await save("sew_prompt")
	Input.action_press(&"use")
	await until(func() -> bool: return p.sew_t > 0.75)
	await save("sew")
	await until(func() -> bool: return p.mode == Player.Mode.FREE)
	Input.action_release(&"use")
	await secs(0.25)
	await save("sew_done")


func _hud() -> void:
	var p := await stage(1, Vector3(1.0, 0, -30.5), MIXED, 17.0)
	p.stitches[&"arm_r"] = 24.0
	p.stitches[&"head"] = 55.0
	p.start_unravel()
	Input.action_press(&"move_right")
	await secs(1.0)
	Input.action_release(&"move_right")
	await save("hud_low")


func _died() -> void:
	var p := await stage(1, Vector3(1.0, 0, -30.5), MIXED, 3.0)
	p.lose(5.0)
	await secs(1.0)
	await save("came_apart")
	await until(func() -> bool: return not p.dead)


func _boss() -> void:
	main._met = false
	var p := await stage(5, Vector3(-48.0, 0, -84.5), MIXED, 95.0, Vector3(0, 0, -1))
	await secs(3.4)
	await save("boss_meeting")
	await until(func() -> bool: return not Game.cutscene)
	main.player.immune = 999.0
	var b := main.level.rooms[5].boss
	await until(func() -> bool: return b.act == &"sweep" and b.act_fired)
	await save("boss_phase_1")
	p.immune = 0.0
	b.lose(b.stuffing - b.max_stuffing * 0.595)
	await secs(0.75)
	await save("boss_arm_torn")
	p.rig.set_part(&"arm_r", &"fox_arm")
	p.immune = 999.0
	await until(func() -> bool: return b.act in [&"sweep", &"spin", &"slam"] and b.act_t > 0.35, 14.0)
	await save("boss_phase_2")
	b.lose(b.stuffing - b.max_stuffing * 0.245)
	await until(func() -> bool: return b.act == &"frenzy" and b.act_t > 0.25 and b.act_t < 0.5 and b.facing.dot(Vector3(0.7, 0, 0.7)) > 0.2, 16.0)
	await save("boss_phase_3")
	b.end_act()
	b.global_position.y = 0.0
	b.lose(b.stuffing - b.max_stuffing * 0.09)
	p.global_position = b.global_position + Vector3(2.2, 0, 2.2)
	await secs(1.2)
	await save("boss_loose")
	p._try_rip()
	await until(func() -> bool: return b.dead)
	await secs(0.35)
	await save("boss_heart")
	p.immune = 0.0


func _pause() -> void:
	if main.ended:
		await main.start_over(true)
		await until(func() -> bool: return Game.running)
	await stage(2, Vector3(-3.8, 0, -55.0), WORN, 74.0)
	await secs(1.0)
	main.hold(true)
	await secs(0.4)
	await save("pause")
	main.hold(false)


func _ending() -> void:
	var p := main.player
	if main.level.here != 5:
		main._met = true
		p = await stage(5, Vector3(-48.0, 0, -86.0), MIXED, 40.0)
		await until(func() -> bool: return is_instance_valid(main.level.rooms[5].boss) and main.level.rooms[5].state == Room.State.FIGHT and not Game.cutscene)
		p.rig.set_part(&"arm_r", &"fox_arm")
		var b := main.level.rooms[5].boss
		p.immune = 999.0
		b.lose(b.stuffing - b.max_stuffing * 0.595)
		await secs(0.1)
		b.lose(b.stuffing - b.max_stuffing * 0.245)
		await secs(0.1)
		b.lose(b.stuffing - b.max_stuffing * 0.09)
		p.global_position = b.global_position + Vector3(1.6, 0, 1.6)
		p._try_rip()
		await until(func() -> bool: return b.dead)
		await secs(1.2)
	var heart := func() -> DroppedPart:
		for n in get_tree().get_nodes_in_group(&"dropped"):
			if (n as DroppedPart).id == &"heart":
				return n
		return null
	await until(func() -> bool: return heart.call() != null and (heart.call() as DroppedPart).can_sew())
	p.rig.set_part(&"head", &"scrap_head")
	p.global_position = (heart.call() as DroppedPart).global_position + Vector3(0.5, 0, 0.5)
	Input.action_press(&"use")
	await until(func() -> bool: return p.sew_t > 0.7)
	await save("ending_last_stitch")
	await until(func() -> bool: return main.ended)
	Input.action_release(&"use")
	await secs(5.6)
	await save("ending_loved")
	await until(func() -> bool: return main.menus.card.visible)
	await secs(1.4)
	await save("ending_card")


## Film strips: every few ticks of a movement, cut out and laid side by side.
func _strips() -> void:
	var p := await stage(1, Vector3(0.0, 0, -22.0), WORN, 58.0)
	await secs(0.3)
	var e := main.level.rooms[1].spawn("hugger", p.global_position + Vector3(-1.5, 0, -1.2))
	e.stuffing = 20.0
	e.come_loose()
	await secs(0.5)
	p._try_rip()
	await strip("strip_rip", 18, 4)
	p = await stage(1, Vector3(-3.0, 0, -31.0), MIXED, 90.0)
	Input.action_press(&"move_right")
	await secs(0.35)
	await strip("strip_walk", 9, 4)
	Input.action_release(&"move_right")
	await secs(0.4)
	p.use_part(&"arm_r", Vector3(1, 0, 1))
	await strip("strip_slam", 9, 5)
	await secs(0.5)
	p.use_part(&"arm_l", Vector3(1, 0, 1))
	await strip("strip_sweep", 9, 4)
	await secs(0.5)
	p.use_part(&"legs", Vector3(1, 0, -1))
	await strip("strip_hop", 9, 4)


func strip(file: String, n: int, ticks: int) -> void:
	var cut := Vector2i(420, 420)
	var wide := mini(n, 9)
	var sheet := Image.create_empty(cut.x * wide, cut.y * ((n - 1) / wide + 1), false, Image.FORMAT_RGB8)
	for i in n:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var at := Vector2i(main.camera.unproject_position(main.player.global_position + Vector3(-0.4, 0.9, -0.4)))
		sheet.blit_rect(img, Rect2i(at - cut / 2, cut), Vector2i(i % wide, i / wide) * cut)
		for t in ticks:
			await get_tree().physics_frame
	keep(sheet, file)


## The bot plays the whole demo and is photographed as it goes. Only the frames around each picture are drawn,
## so it takes about a minute. Everything in these pictures, the numbers on the last card included, really happened.
##   godot --fixed-fps 60 ... res://tests/shots.tscn -- --only=run --seed=1
func _run() -> void:
	var bot := Bot.new()
	bot.report = false
	main.add_child(bot)
	RenderingServer.render_loop_enabled = false
	var got := {}
	while not main.menus.card.visible:
		await get_tree().process_frame
		var p := main.player
		if not is_instance_valid(p) or not main.playing:
			continue
		var b := main.level.rooms[5].boss
		var now := {
			"run_1_first_rip": [p.mode == Player.Mode.RIP, func() -> bool: return Engine.time_scale < 0.1],
			"run_2_first_sewing": [p.mode == Player.Mode.SEW and p.sew_t > 0.3, func() -> bool: return p.sew_t > 0.8 or p.mode != Player.Mode.SEW],
			"run_3_running_low": [p.stuffing < 22.0 and not p.dead and Game.stats.time > 60.0, func() -> bool: return true],
			"run_4_chapel": [main.level.here == 2 and main.level.rooms[2].state == Room.State.FIGHT and main.level.rooms[2].wave == 3, func() -> bool: return true],
			"run_5_font": [main.level.here == 4 and main.level.rooms[4].state == Room.State.FIGHT and main.level.rooms[4].wave == 2, func() -> bool: return true],
			"run_6_favourite": [main.level.here == 5 and is_instance_valid(b) and b.phase == 2 and b.act != &"" and p.rig.parts.values().has(&"fox_arm"), func() -> bool: return true],
			"run_7_last_rip": [is_instance_valid(b) and b.held, func() -> bool: return Engine.time_scale < 0.1],
			"run_8_loved": [main.ended and main.hud.said() == "You are loved.", func() -> bool: return true],
		}
		for k: String in now:
			if now[k][0] and not got.has(k):
				got[k] = true
				await _snap(k, now[k][1])
	for i in 110:
		await get_tree().process_frame
	await _snap("run_9_card", func() -> bool: return true)
	print("RUN ", JSON.stringify(Game.stats))
	RenderingServer.render_loop_enabled = true


func _snap(file: String, ready: Callable) -> void:
	var n := 0
	while n < 24 or (not ready.call() and n < 120):
		await get_tree().process_frame
		RenderingServer.force_draw(false, 1.0 / 60.0)
		n += 1
	keep(get_viewport().get_texture().get_image(), file)

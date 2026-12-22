class_name Main
extends Node
## The whole demo from title to ending: waking, dying, meeting The Favourite, and the last stitch.

signal finished

var level: Level
var player: Player
var camera: GameCamera
var hud: Hud
var menus := Menus.new()
var playing := false
var ended := false

var _run := 0
var _told := {}
var _met := false
var _look := 0.0
var _beat := 0.0
var _fps := UiKit.label("", 22, UiKit.GOLD)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.main = self
	# Closing the window goes through Game.leave() too, which lets the music go before the engine stops.
	get_tree().auto_accept_quit = false
	add_child(menus)
	menus.begin.connect(begin)
	menus.resume.connect(func() -> void: hold(false))
	menus.restart.connect(func() -> void: start_over(true))
	menus.quit.connect(func() -> void: Game.leave())
	var top := CanvasLayer.new()
	top.layer = 20
	_fps.position = Vector2(20, 14)
	_fps.visible = false
	top.add_child(_fps)
	add_child(top)
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(load("res://assets/textures/cursor.png"), Input.CURSOR_ARROW, Vector2(3, 3))
		Input.set_custom_mouse_cursor(load("res://assets/textures/cursor.png"), Input.CURSOR_POINTING_HAND, Vector2(3, 3))
	Sfx.set_volume(0.8)
	await start_over(false)
	if Game.args.has("benchmark"):
		add_child(Benchmark.new())
	elif Game.args.has("autoplay"):
		add_child(Bot.new())


## Build the cathedral afresh. If waking, skip the title.
func start_over(waking: bool) -> void:
	_run += 1
	get_tree().paused = false
	Game.end_hit_stop()
	Game.running = false
	Game.cutscene = true
	playing = false
	ended = false
	_told.clear()
	_met = false
	menus.hide_all()
	for n: Node in [player, camera, level, hud]:
		if is_instance_valid(n):
			n.queue_free()
	Game.player = null
	Game.level = null
	Game.camera = null
	await get_tree().process_frame
	Game.new_run()
	level = Level.new()
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(level)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = level.start_of(Level.BOX)
	add_child(player)
	Fx.warm_up(player.position + Vector3(0, -2.6, 0))
	player.facing = Vector3(0.75, 0, 0.66)
	player.rig.rotation.y = atan2(player.facing.x, player.facing.z)
	player.rig.sit = 1.0
	camera = GameCamera.new()
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.zoom = 0.62
	add_child(camera)
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hud)
	hud._root.modulate.a = 0.0
	Sfx.music(&"music_attic", 3.0)
	if waking:
		begin()
	else:
		menus.show_title(true)


## Scrap sits up.
func begin() -> void:
	if playing:
		return
	playing = true
	var run := _run
	if menus.title.visible:
		menus.show_title(false)
	hud.tell(LevelData.ROOMS[Level.BOX].says)
	var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_interval(0.5)
	t.tween_property(player.rig, "sit", 0.0, 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(camera, "zoom", 1.0, 2.4).set_trans(Tween.TRANS_SINE)
	await Game.wait(1.9)
	if run != _run:
		return
	player.rig.jolt(3.0)
	Sfx.at(&"squeak", player.global_position, -8.0, 0.9)
	hud.show_all(true, 1.2)
	_told[&"box"] = true
	Game.cutscene = false
	Game.running = true


## For the benchmark and the picture tests only: stand Scrap in a room, dressed.
func skip_to(room: int, clothes := {}, checkpoint := -1) -> void:
	level.checkpoint = room if checkpoint < 0 else checkpoint
	for s: StringName in clothes:
		player.rig.set_part(s, clothes[s])
		player.stitches[s] = float(Balance.data.stitches.max)
	for r in level.rooms:
		r.reset()
	player.revive(level.start_of(room))
	level.forget()
	camera.snap()
	Game.cutscene = false


# ------------------------------------------------------------- pausing

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"pause") and playing and not ended:
		hold(not get_tree().paused)
	elif e.is_action_pressed(&"fps"):
		_fps.visible = not _fps.visible


func hold(on: bool) -> void:
	get_tree().paused = on
	menus.show_pause(on)
	hud.visible = not on
	Game.end_hit_stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Game.leave()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and playing and not ended and not Game.args.has("autoplay") and not Game.args.has("benchmark") and not Game.args.has("shots"):
		if not get_tree().paused:
			hold(true)


# ------------------------------------------------------------- telling the story

func entered(room: Room) -> void:
	if not playing or _told.has(room.data.id):
		return
	_told[room.data.id] = true
	if not room.data.has("boss"):
		hud.hush()
		hud.tell(room.data.says)


func whisper(id: StringName) -> void:
	if not _told.has(id) and playing and not ended:
		_told[id] = true
		hud.tell([LevelData.WHISPERS[id]])


func _process(dt: float) -> void:
	if _fps.visible:
		_fps.text = "%d fps" % Engine.get_frames_per_second()
	if not is_instance_valid(player) or get_tree().paused:
		return
	_look -= dt
	if _look <= 0.0 and Game.running:
		_look = 0.2
		if Game.stats.rips > 0 and not player.dead and Game.stats.sewn == 0:
			whisper(&"part")
		if Game.stats.lost > 0:
			whisper(&"lost")
		if player.fraction() < 0.25 and not player.dead:
			whisper(&"low")
		if not _told.has(&"loose"):
			for p in Game.plushies:
				if p.loose:
					whisper(&"loose")
	# A heart that isn't there yet.
	var low := 1.0 - player.stuffing / float(Balance.data.player.low)
	if low > 0.0 and not player.dead and not player.whole and playing:
		_beat -= dt
		if _beat <= 0.0:
			_beat = lerpf(1.05, 0.55, low)
			Sfx.ui(&"heartbeat", lerpf(-12.0, 1.0, low))


# ------------------------------------------------------------- coming apart

func player_died() -> void:
	var run := _run
	Game.stats.deaths += 1
	camera.boss = null
	hud.ribbon.who = null
	hud.came_apart(true)
	Sfx.music(&"", 0.8)
	await Game.wait(1.6)
	if run != _run:
		return
	menus.dim(1.0, 0.9)
	await Game.wait(1.2)
	if run != _run:
		return
	level.restore()
	player.revive(level.start_of(level.checkpoint))
	level.forget()
	camera.stare = null
	camera.zoom = 1.0
	camera.snap()
	hud.came_apart(false)
	menus.dim(0.0, 0.8)
	Sfx.music(&"music_attic", 2.0)
	Game.cutscene = false


# ------------------------------------------------------------- The Favourite

func meet_the_favourite(room: Room) -> void:
	var run := _run
	var b := room.boss
	b.phase_changed.connect(_boss_phase)
	b.heart_taken.connect(_heart_taken.bind(b))
	Game.cutscene = true
	player.calm()
	Sfx.music(&"", 1.2)
	camera.stare = b
	camera.zoom = 0.74
	hud.show_all(false)
	if not _met:
		_met = true
		hud.hush()
		hud.tell(room.data.says)
		await Game.wait(2.3)
		if run != _run or not is_instance_valid(b):
			return
	create_tween().tween_property(b.rig, "rotation:y", 0.0, 1.5).set_trans(Tween.TRANS_SINE)
	await Game.wait(1.7)
	if run != _run or not is_instance_valid(b):
		return
	b.rig.play(&"howl")
	var t := create_tween()
	t.tween_property(b.rig, "clip_t", 2.0, 0.9)
	t.tween_property(b.rig, "clip_t", 3.0, 0.7)
	Sfx.at(&"howl", b.global_position, 0.0, 1.25)
	camera.kick(0.25, Vector3.UP)
	await Game.wait(1.7)
	if run != _run or not is_instance_valid(b):
		return
	b.rig.clip = &""
	camera.stare = null
	camera.zoom = 1.0
	camera.boss = b
	hud.ribbon.who = b
	hud.show_all(true)
	Sfx.music(&"music_boss", 0.5)
	Game.cutscene = false
	b.set_physics_process(true)


func _boss_phase(n: int) -> void:
	match n:
		2: whisper(&"torn")
		3: whisper(&"desperate")
		4: whisper(&"heart")


## It comes out whole. It squeaks, once.
func _heart_taken(b: Favourite) -> void:
	camera.boss = null
	hud.ribbon.who = null
	hud.hush()
	player.mercy = true
	for e in Game.enemies():
		if e != b:
			e.stuffing = 0.0
			e.die()
	Sfx.at(&"heart_squeak", b.global_position, 4.0)
	Sfx.music(&"music_attic", 2.5)
	Fx.burst(&"gold", b.centre(), 24, Vector3.UP * 4.0)
	var out := player.flat_to(b.global_position).normalized() * -1.0
	var h := DroppedPart.drop(&"heart", 100.0, b.centre() + Vector3.UP * 0.8, out * 2.2 + Vector3.UP * 8.0, 1.0)
	h.keep = true
	h.inside = b.home_rect()
	camera.zoom = 0.86


## The last sewing. For the first time, nothing leaves him.
func heart_sewn() -> void:
	var run := _run
	ended = true
	player.whole = true
	Game.running = false
	Game.cutscene = true
	player.calm()
	Sfx.music(&"", 0.12)
	Sfx.at(&"sewn", player.global_position, 2.0, 0.8)
	Fx.burst(&"gold", player.centre(), 24, Vector3.UP * 2.0)
	hud.show_all(false, 1.0)
	hud.hush()
	player.stuffing = player.max_stuffing
	player.rig.wear_heart()
	player.rig.glow = 1.0
	# He turns round, and the empty ones are not there any more.
	player.facing = Vector3(1, 0, 1).normalized()
	player.turn = 2.2
	for p: Plush in Game.plushies:
		if p is Enemy and not p is Favourite:
			p._dead_for = 8.0
	create_tween().tween_property(player.rig, "glow", 0.25, 5.0)
	create_tween().tween_property(camera, "zoom", 0.5, 7.0).set_trans(Tween.TRANS_SINE)
	await Game.wait(3.2)
	if run != _run:
		return
	hud.tell(["You are loved."])
	await Game.wait(5.6)
	if run != _run:
		return
	hud.tell(["For now."])
	await Game.wait(4.2)
	if run != _run:
		return
	menus.dim(0.55, 1.2)
	menus.show_card(Game.stats)
	finished.emit()

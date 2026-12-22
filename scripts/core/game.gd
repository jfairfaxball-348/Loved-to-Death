extends Node
## The current run: who is alive, what has happened, input actions and hit-stop.

const KEYS := {
	&"move_up": KEY_W, &"move_down": KEY_S, &"move_left": KEY_A, &"move_right": KEY_D,
	&"head": KEY_Q, &"legs": KEY_SPACE, &"use": KEY_E, &"stand": KEY_SHIFT, &"pause": KEY_ESCAPE, &"fps": KEY_F3,
}

var args := {}
var rng := RandomNumberGenerator.new()
var player: Player
var level: Level
var camera: GameCamera
var main: Node
var plushies: Array[Plush] = []
var stats := {}
var cutscene := false
var running := false
var _slow := 0


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for id: StringName in KEYS:
		var e := InputEventKey.new()
		e.physical_keycode = KEYS[id]
		InputMap.add_action(id)
		InputMap.action_add_event(id, e)
	for pair: Array in [[&"arm_right", MOUSE_BUTTON_LEFT], [&"arm_left", MOUSE_BUTTON_RIGHT]]:
		var e := InputEventMouseButton.new()
		e.button_index = pair[1]
		InputMap.add_action(pair[0])
		InputMap.action_add_event(pair[0], e)
	new_run()


func new_run() -> void:
	if args.has("seed"):
		rng.seed = hash("scrap" + str(args.seed))
		seed(int(args.seed))
	else:
		rng.randomize()
	stats = {time = 0.0, rips = 0, sewn = 0, lost = 0, deaths = 0, spilled = 0.0, lowest = 100.0, kills = 0, lows = 0, why = {}}


func _physics_process(_dt: float) -> void:
	if running and not get_tree().paused:
		stats.time += 1.0 / Engine.physics_ticks_per_second
	if _slow > 0:
		_slow -= 1
		if _slow == 0:
			Engine.time_scale = 1.0


## Freeze or slow the world for a number of 60ths of a second.
func hit_stop(ticks: int, speed := 0.04) -> void:
	if ticks > _slow or speed < Engine.time_scale:
		_slow = maxi(_slow, ticks)
		Engine.time_scale = speed


## Wait in real seconds, stopping while paused. Counted in physics ticks, because Godot's own physics timers
## run fast or slow with the frame rate once they ignore hit-stop.
func wait(seconds: float, through_pause := false) -> void:
	var left := int(ceil(seconds * Engine.physics_ticks_per_second))
	while left > 0:
		await get_tree().physics_frame
		if through_pause or not get_tree().paused:
			left -= 1


func end_hit_stop() -> void:
	_slow = 0
	Engine.time_scale = 1.0


## Leave the game, letting go of everything first.
func leave(code := 0) -> void:
	end_hit_stop()
	get_tree().paused = false
	if is_instance_valid(main):
		main.queue_free()
	Sfx.silence()
	UiKit.forget()
	# The sound thread needs a moment of real time to let go of what it was playing.
	for i in 5:
		await get_tree().process_frame
		OS.delay_msec(40)
	get_tree().quit(code)


func enemies() -> Array[Plush]:
	return plushies.filter(func(p: Plush) -> bool: return p.team == Plush.Team.ATTIC and not p.dead)


func clear_plushies() -> void:
	for p in plushies.duplicate():
		if is_instance_valid(p) and p.team == Plush.Team.ATTIC:
			p.queue_free()
	plushies = plushies.filter(func(p: Plush) -> bool: return is_instance_valid(p) and p.team == Plush.Team.SCRAP)

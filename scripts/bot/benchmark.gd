class_name Benchmark
extends Node
## Plays the busiest room and then the boss fight, half a minute each, and writes down how fast it ran.
##   -- --benchmark                  writes benchmark.txt beside the exe
##   -- --benchmark --out=FILE --seconds=N

const PLACES := [4, 5]
const WEAR := {&"head": &"bear_head", &"arm_l": &"elephant_arm", &"arm_r": &"rabbit_arm", &"legs": &"rabbit_legs"}

var each := 30.0
## Draw every frame in full but never send it to the screen. Shows how fast the game itself is when the screen
## can't be trusted (a laptop with its lid shut answers twice a second at best).
var unseen := false
var _bot: Bot
var _t := 0.0
var _place := -1
var _frames: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _code: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _draws := [0, 0]
var _tris := [0, 0]
var _vram := [0, 0]
var _last := 0
var _phys_from := 0
var _phys := 0
var _code_from := 0
var _late := Late.new()
var _split := [Vector3i.ZERO, Vector3i.ZERO]
## With --stalls, the slowest frames and what was going on in them.
var _stalls: Array = []
var _marks := PackedInt64Array([0, 0, 0, 0])
var _new := {}


## Runs after everything else, to close the stopwatch.
class Late:
	extends Node
	var owner_: Benchmark
	func _process(dt: float) -> void:
		owner_.close_frame()
		if owner_.unseen:
			RenderingServer.force_draw(false, dt)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -10000
	process_physics_priority = -10000
	each = float(Game.args.get("seconds", "60")) / 2.0
	# off, unless asked for: on shows how smooth it is the way people play it
	var sync := str(Game.args.get("vsync", "off")) == "on"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if sync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(Game.args.get("cap", "0"))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_late.owner_ = self
	RenderingServer.frame_pre_draw.connect(func() -> void: _marks[2] = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _marks[3] = Time.get_ticks_usec())
	_late.process_priority = 10000
	add_child(_late)
	unseen = Game.args.has("unseen")
	if unseen:
		RenderingServer.render_loop_enabled = false
	if Game.args.has("stalls"):
		get_tree().node_added.connect(func(n: Node) -> void: _new[n.get_class()] = int(_new.get(n.get_class(), 0)) + 1)
	Game.main.menus.hide_all()
	Game.main.begin()
	await get_tree().create_timer(2.5).timeout
	_bot = Bot.new()
	_bot.report = false
	Game.main.add_child(_bot)
	_go(0)


func _go(i: int) -> void:
	_place = i
	_t = -1.5
	Game.main.skip_to(PLACES[i], WEAR)


func _physics_process(_dt: float) -> void:
	_phys_from = Time.get_ticks_usec()


func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	_phys = now - _phys_from if _phys_from > 0 else 0
	_phys_from = 0
	_code_from = now
	if _place < 0:
		_last = now
		return
	_t += dt / maxf(Engine.time_scale, 0.01)
	if _t >= 0.0 and _last > 0:
		_frames[_place].append((now - _last) / 1000.0)
		if now - _last > 25000 and Game.args.has("stalls"):
			_stalls.append("%6.1f ms at %5.2f s in %d: code %.1f, to draw %.1f, draw %.1f, to next %.1f (physics %.1f) gpu %.1f clock %.2f new %s" % [(now - _last) / 1000.0, _t, _place, (_marks[1] - _marks[0]) / 1000.0, (_marks[2] - _marks[1]) / 1000.0, (_marks[3] - _marks[2]) / 1000.0, (now - _marks[3]) / 1000.0, _phys / 1000.0, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), Time.get_unix_time_from_system() - floorf(Time.get_unix_time_from_system() / 1000.0) * 1000.0, _new])
	_last = now
	_marks[0] = now
	_new.clear()
	var room := Game.level.rooms[PLACES[_place]]
	if room.state == Room.State.WON:
		room.state = Room.State.QUIET
		Game.level.restore()
		Game.main.skip_to(PLACES[_place], WEAR)
	if _t >= each:
		if _place + 1 < PLACES.size():
			_go(_place + 1)
		else:
			_write()


func close_frame() -> void:
	if _place < 0 or _t < 0.0:
		return
	_marks[1] = Time.get_ticks_usec()
	_code[_place].append((_marks[1] - _code_from + _phys) / 1000.0)
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	if draws > _draws[_place]:
		_draws[_place] = draws
		var v := get_viewport()
		_split[_place] = Vector3i(v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), v.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), v.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	_tris[_place] = maxi(_tris[_place], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	_vram[_place] = maxi(_vram[_place], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))


func _mean(a: PackedFloat32Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / maxf(1.0, a.size())


func _write() -> void:
	set_process(false)
	_place = -1
	var out := PackedStringArray()
	out.append("Loved to Death benchmark")
	out.append("graphics card: %s" % RenderingServer.get_video_adapter_name())
	out.append("processor: %s" % OS.get_processor_name())
	out.append("resolution: %s" % str(get_viewport().get_texture().get_size() if DisplayServer.get_name() != "headless" else Vector2i.ZERO))
	var all := PackedFloat32Array()
	var data := {}
	for i in PLACES.size():
		all.append_array(_frames[i])
		var name_: String = LevelData.NAMES[PLACES[i]]
		out.append("")
		out.append(name_)
		out.append_array(_speeds(_frames[i]))
		out.append("  most draw calls: %d (scene %d, shadows %d, screen %d)" % [_draws[i], _split[i].x, _split[i].y, _split[i].z])
		out.append("  most triangles: %d" % _tris[i])
		out.append("  most video memory: %.0f MB" % (_vram[i] / 1048576.0))
		out.append("  script and physics time: %.2f ms average" % _mean(_code[i]))
		data[name_] = {draws = _draws[i], triangles = _tris[i], vram_mb = snappedf(_vram[i] / 1048576.0, 0.1), code_ms = snappedf(_mean(_code[i]), 0.001), frames = _frames[i].size()}
	out.append("")
	out.append("Overall")
	out.append_array(_speeds(all))
	var path: String = Game.args.get("out", OS.get_executable_path().get_base_dir().path_join("benchmark.txt"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(out) + "\n")
		f.close()
	print("\n".join(out))
	print("BENCHMARK RESULT ", JSON.stringify(data))
	for s: String in _stalls:
		print("STALL ", s)
	print("written to ", path)
	Game.leave()


func _speeds(ms: PackedFloat32Array) -> PackedStringArray:
	var a := ms.duplicate()
	a.sort()
	var worst := maxi(1, a.size() / 100)
	var slow := 0.0
	for i in worst:
		slow += a[a.size() - 1 - i]
	return PackedStringArray(["  average fps: %.1f" % (1000.0 / maxf(0.001, _mean(ms))), "  1%% low fps: %.1f" % (1000.0 / maxf(0.001, slow / worst))])

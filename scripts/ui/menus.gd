class_name Menus
extends CanvasLayer
## Title, pause and the card at the end.

signal begin
signal resume
signal restart
signal quit

const CONTROLS := [
	["WASD, or hold left mouse on the ground", "Move"],
	["Left mouse", "Right arm"], ["Right mouse", "Left arm"], ["Shift + left mouse", "Strike where you stand"],
	["Q", "Head"], ["Space", "Legs"], ["E", "Rip what is Loose"], ["Hold E", "Sew on a part"],
]

var title := Control.new()
var pause := Control.new()
var card := Control.new()
var name_ := StitchText.new()
var wake: Button
var again: Button
var _dim := ColorRect.new()
var _dimming: Tween
var _full: Button
var _volume: UiKit.Slide
var _card_box := VBoxContainer.new()


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.03, 0.01, 0.03, 0.0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	for c: Control in [title, pause, card]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.visible = false
		add_child(c)
	_make_title()
	_make_pause()
	_make_card()


func _centre(on: Control, y: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER_TOP)
	v.anchor_top = y
	v.anchor_bottom = y
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override(&"separation", 16)
	on.add_child(v)
	return v


func _make_title() -> void:
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.24, 0.42, 0.64, 1.0])
	g.colors = PackedColorArray([Color(0.03, 0.01, 0.03, 0.97), Color(0.03, 0.01, 0.03, 0.10), Color(0.03, 0.01, 0.03, 0.10), Color(0.03, 0.01, 0.03, 0.90)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(shade)
	name_.weight = 0.62
	name_.gap = 2.0
	name_.write("Loved to Death", 17.0, UiKit.RED)
	var v := _centre(title, 0.12)
	v.add_child(name_)
	v.add_child(UiKit.label("Everything in the attic was loved once.", 32, UiKit.CREAM, true))
	var low := _centre(title, 0.735)
	wake = UiKit.button("Wake", func() -> void: begin.emit())
	low.add_child(wake)
	low.add_child(UiKit.button("Quit", func() -> void: quit.emit()))
	low.add_child(UiKit.label("WASD or left mouse to move.  Everything else, you will take from the others.", 20, UiKit.DIM))


func _make_pause() -> void:
	var v := _centre(pause, 0.10)
	var t := StitchText.new()
	t.write("Held together", 8.0, UiKit.GOLD)
	v.add_child(t)
	v.add_child(UiKit.button("Resume", func() -> void: resume.emit()))
	v.add_child(UiKit.button("Restart", func() -> void: restart.emit()))
	v.add_child(UiKit.label("Volume", 22, UiKit.DIM))
	_volume = UiKit.Slide.new()
	_volume.value_changed.connect(func(k: float) -> void: Sfx.set_volume(k))
	v.add_child(_volume)
	_full = UiKit.button("Fullscreen", _swap_full)
	v.add_child(_full)
	v.add_child(UiKit.button("Quit", func() -> void: quit.emit()))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override(&"h_separation", 28)
	for row: Array in CONTROLS:
		var a := UiKit.label(row[0], 20, UiKit.CREAM)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := UiKit.label(row[1], 20, UiKit.GOLD)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(a)
		g.add_child(b)
	v.add_child(g)


func _make_card() -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var felt := UiKit.Felt.new(Color("#2B1522", 0.96))
	felt.set_content_margin_all(44)
	p.add_theme_stylebox_override(&"panel", felt)
	_card_box.add_theme_constant_override(&"separation", 14)
	_card_box.custom_minimum_size.x = 520
	p.add_child(_card_box)
	card.add_child(p)


func dim(to: float, seconds := 0.4) -> void:
	if _dimming:
		_dimming.kill()
	_dimming = create_tween()
	_dimming.tween_property(_dim, "color:a", to, seconds)


func show_title(on: bool) -> void:
	title.visible = true
	title.modulate.a = 0.0 if on else 1.0
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on:
		name_.sewn = 0.0
		create_tween().tween_property(name_, "sewn", 1.0, 2.2).set_delay(0.3)
	else:
		wake.disabled = true
	var t := create_tween()
	t.tween_property(title, "modulate:a", 1.0 if on else 0.0, 0.7)
	if on:
		wake.disabled = false
	else:
		t.tween_callback(func() -> void: title.visible = false)


func show_pause(on: bool) -> void:
	pause.visible = on
	_dim.color.a = 0.72 if on else 0.0
	if on:
		_volume.set_value_no_signal(Sfx.volume())
		_volume.queue_redraw()
		_name_full()


func _is_full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


func _swap_full() -> void:
	if _is_full():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		# Not the size of the whole screen, or its edges could not be reached.
		var room := DisplayServer.screen_get_usable_rect()
		var high := int(room.size.y * 0.8)
		var size := Vector2i(mini(high * 16 / 9, room.size.x), high)
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position(room.position + (room.size - size) / 2)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_name_full()


func _name_full() -> void:
	_full.text = "Fullscreen: on" if _is_full() else "Fullscreen: off"


func show_card(s: Dictionary) -> void:
	for c in _card_box.get_children():
		c.queue_free()
	var t := StitchText.new()
	t.write("For now", 9.0, UiKit.GOLD)
	_card_box.add_child(t)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override(&"v_separation", 10)
	for row: Array in [["Time held together", "%d:%02d" % [int(s.time) / 60, int(s.time) % 60]], ["Others torn open", str(s.rips)], ["Parts sewn on", str(s.sewn)], ["Parts lost", str(s.lost)], ["Times you came apart", str(s.deaths)], ["Stuffing spilled", str(int(s.spilled))]]:
		var a := UiKit.label(row[0], 26, UiKit.DIM)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := UiKit.label(row[1], 28)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(a)
		g.add_child(b)
	_card_box.add_child(g)
	var row := VBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	again = UiKit.button("Play again", func() -> void: restart.emit())
	row.add_child(again)
	row.add_child(UiKit.button("Quit", func() -> void: quit.emit()))
	_card_box.add_child(row)
	card.visible = true
	card.modulate.a = 0.0
	create_tween().tween_property(card, "modulate:a", 1.0, 0.9)


func hide_all() -> void:
	if _dimming:
		_dimming.kill()
	title.visible = false
	pause.visible = false
	card.visible = false
	_dim.color.a = 0.0

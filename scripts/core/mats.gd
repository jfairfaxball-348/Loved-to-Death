extends Node
## Materials and generated models, loaded once and shared.

var plush: ShaderMaterial
var world: ShaderMaterial
var world_cut: ShaderMaterial
var noise: Texture2D
var _scenes := {}
var _meshes := {}


func _enter_tree() -> void:
	noise = load("res://assets/textures/noise.png")
	plush = fabric("res://scripts/shaders/plush.gdshader", 2.3, 0.85)
	plush.set_shader_parameter("noise_tex", noise)
	world = fabric("res://scripts/shaders/world.gdshader", 1.1, 0.9)
	world_cut = world.duplicate()
	world_cut.set_shader_parameter("cutaway", true)


func fabric(path: String, tile: float, bump: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("fabric_albedo", load("res://assets/textures/fabric_albedo.png"))
	m.set_shader_parameter("fabric_normal", load("res://assets/textures/fabric_normal.png"))
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("bump", bump)
	return m


func shader(file: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/shaders/%s.gdshader" % file)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## A generated model by name, from assets/parts or assets/level.
func model(id: String) -> Node3D:
	if not _scenes.has(id):
		var p := "res://assets/parts/%s.glb" % id
		_scenes[id] = load(p if ResourceLoader.exists(p) else "res://assets/level/%s.glb" % id)
	return (_scenes[id] as PackedScene).instantiate()


func mesh(id: String) -> Mesh:
	if not _meshes.has(id):
		var n := model(id)
		_meshes[id] = (meshes_in(n)[0] as MeshInstance3D).mesh
		n.free()
	return _meshes[id]


func meshes_in(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(meshes_in(c))
	return out

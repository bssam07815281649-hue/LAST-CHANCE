extends Node3D

const COURSES := [
	["Fernwood Crossing", "Learn to hook and let go.", "forest", 4],
	["Falls of Pebble Bay", "Swing past the waterfalls.", "falls", 6],
	["Twin Rock Rift", "Climb between the two giant walls.", "rift", 6],
	["Mushroom Caverns", "Try the turning rings under the rock.", "cave", 6],
	["Juniper Valley", "Watch the moving rings and bumpers.", "valley", 7],
	["Cloudstone Summit", "Put all your climbing skills together.", "summit", 8],
]
const MODES := ["Pull", "Swing", "Orbit", "Lift", "Moving"]
const RING_COLORS := [Color("e7b869"), Color("e2a364"), Color("b5a2c1"), Color("d8a189"), Color("8eb5b1")]

var pads: Array[Vector3] = []
var pad_half_sizes: Array[Vector2] = []
var rings: Array[Dictionary] = []
var bumpers: Array[Dictionary] = []
var pickups: Array[MeshInstance3D] = []
var ground_color := Color("729255")
var canyon := false
var landing_decks: Array[Node3D] = []
var _materials := {}
var _mesh_cache := {}
var _environment: Environment

func material(color: Color, flat := false) -> StandardMaterial3D:
	var key := [color, flat]
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.95
		if flat:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[key] = mat
	return _materials[key]

func shape(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = material(color)
	parent.add_child(model)
	model.position = pos
	return model

func box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if not _mesh_cache.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_mesh_cache[size] = mesh
	return shape(parent, _mesh_cache[size], pos, color)

func ball(parent: Node3D, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var key := Vector2(radius, 0.0)
	if not _mesh_cache.has(key):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 16
		mesh.rings = 8
		_mesh_cache[key] = mesh
	return shape(parent, _mesh_cache[key], pos, color)

func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var key := Vector2(radius, height)
	if not _mesh_cache.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius * 1.08
		mesh.height = height
		mesh.radial_segments = 10
		_mesh_cache[key] = mesh
	return shape(parent, _mesh_cache[key], pos, color)

func terrain(parent:Node3D,p:Vector3,r:float,seed_id:int):
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_id+731
	var n:=12
	var radii:=PackedFloat32Array()
	for j in range(n):
		radii.append(r*(1.0+.13*sin(j*TAU/n*3+seed_id)+.08*cos(j*TAU/n*5)))
	var heights: Array[float]=[-17.0-p.y,-8.0,-3.0,-.22,.02,.15]
	var widths: Array[float]=[.86,.94,.88,1.0,1.025,.95]
	var palette: Array[Color]=[Color("9e8270"),Color("a28b79"),Color("ae8c70"),ground_color.darkened(0.14),ground_color]
	for k in range(5):
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(n):
			var a:=float(j)*TAU/n
			var b:=float(j+1)*TAU/n
			var v0:=Vector3(cos(a)*radii[j]*widths[k],heights[k],sin(a)*radii[j]*widths[k])
			var v1:=Vector3(cos(b)*radii[(j+1)%n]*widths[k],heights[k],sin(b)*radii[(j+1)%n]*widths[k])
			var v2:=Vector3(cos(a)*radii[j]*widths[k+1],heights[k+1],sin(a)*radii[j]*widths[k+1])
			var v3:=Vector3(cos(b)*radii[(j+1)%n]*widths[k+1],heights[k+1],sin(b)*radii[(j+1)%n]*widths[k+1])
			for v in [v0,v2,v1,v1,v2,v3]:
				st.add_vertex(v)
		st.generate_normals()
		var m:=shape(parent,st.commit(),p,palette[k])
		_double_sided(m)
	var top:=SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(n):
		var a:=float(j)*TAU/n
		var b:=float(j+1)*TAU/n
		top.add_vertex(Vector3(0,.15,0))
		top.add_vertex(Vector3(cos(a)*radii[j]*.95,.15,sin(a)*radii[j]*.95))
		top.add_vertex(Vector3(cos(b)*radii[(j+1)%n]*.95,.15,sin(b)*radii[(j+1)%n]*.95))
	top.generate_normals()
	var cap:=shape(parent,top.commit(),p,ground_color)
	_double_sided(cap)
	for j in range(2):
		var a:=rng.randf_range(0,TAU)
		var rock:=ball(parent,p+Vector3(cos(a)*r*.9,-2.9-p.y*.4,sin(a)*r*.9),rng.randf_range(.6,1.25),Color("a9bbc2"))
		rock.scale=Vector3(1.2,1.5,.8)
		rock.rotation=Vector3(.2,a,.3)

func _double_sided(model: MeshInstance3D) -> void:
	var mat := model.material_override.duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	model.material_override = mat

func build(course_index: int, low_quality: bool) -> void:
	var course: Array = COURSES[course_index]
	var theme_id: String = course[2]
	var count: int = course[3]
	canyon = theme_id in ["rift", "summit"]
	var sky := Color("abc6ca")
	var rock := Color("917e73")
	match theme_id:
		"falls":
			sky = Color("abcbd2")
			ground_color = Color("648f70")
		"rift":
			sky = Color("cfbeb0")
			ground_color = Color("958851")
			rock = Color("9c8179")
		"cave":
			sky = Color("6e6979")
			ground_color = Color("97858f")
			rock = Color("70627b")
		"valley":
			sky = Color("bdc7ae")
			ground_color = Color("748f66")
		"summit":
			sky = Color("bbc8d9")
			ground_color = Color("c0cccb")
			rock = Color("7f849a")
	var env := WorldEnvironment.new()
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("f4ece1")
	_environment.ambient_light_energy = 0.62
	_environment.fog_enabled = true
	_environment.fog_light_color = sky
	_environment.fog_density = 0.019 if canyon else 0.012
	env.environment = _environment
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0)
	sun.light_color = Color("fff1db")
	sun.light_energy = 0.83
	sun.directional_shadow_max_distance = 28.0
	add_child(sun)
	set_quality(low_quality)
	for step in range(count + 1):
		var point := Vector3.ZERO
		if step > 0:
			var side := 1.0 if step % 2 else -1.0
			if canyon:
				point = Vector3(side * 2.25, step * 3.65, -step * 0.75)
			else:
				point = Vector3(side * (1.15 + course_index * 0.14), step * 0.6 + sin(step * 1.5) * 0.5, -step * 10.2)
		pads.append(point)
		var half := Vector2(1.65, 1.55) if canyon and step > 0 else Vector2(2.9, 2.65)
		pad_half_sizes.append(half)
		if canyon:
			_canyon_landing(point, half, rock, step)
		else:
			terrain(self, point - Vector3.UP * 0.15, 4.45 if step == 0 else 3.8, course_index * 71 + step)
			if theme_id == "cave":
				_cave(point, rock, step)
			else:
				_forest(point, rock, step, theme_id == "falls")
		var marker_parent := landing_decks[step] if canyon else self
		var mark_position := Vector3(0, 0.035, 0.65) + (Vector3.ZERO if canyon else point)
		var mark := box(marker_parent, mark_position, Vector3(1.45, 0.05, 0.8), Color("e9d6a7"))
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if step == count:
			_flag(point)
		if step > 0:
			var token := cylinder(self, point + Vector3(0, 0.68, 0.65), 0.23, 0.075, Color("e9bc62"))
			token.rotation.x = PI / 2.0
			pickups.append(token)
	if canyon:
		_canyon_walls(rock, count)
	else:
		var water := box(self, Vector3(0, -13, -count * 5.1), Vector3(136, 0.3, count * 10.2 + 100), Color("679ea4") if theme_id != "cave" else Color("625d78"))
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for step in range(count):
		_build_gap(course_index, step)

func set_quality(low: bool) -> void:
	for child in get_children():
		if child is DirectionalLight3D:
			child.shadow_enabled = not low
	if _environment:
		_environment.fog_enabled = true
	RenderingServer.directional_shadow_atlas_set_size(1024 if low else 2048, false)

func _forest(point: Vector3, rock: Color, step: int, falls: bool) -> void:
	for side in [-1, 1]:
		var bank := point + Vector3(side * (6.1 + (step % 2) * 0.9), -2.3, -0.7)
		box(self, bank + Vector3.DOWN * 5.5, Vector3(3.2, 11, 4.4), rock.darkened(0.12))
		box(self, bank, Vector3(3.5, 0.56, 4.2), ground_color.darkened(0.1))
		_tree(bank + Vector3(0, 0.3, -0.6), 8.0 + float((step + side + 1) % 3) * 2.5)
		if falls and (step + side) % 2 == 0:
			for band in range(3):
				box(self, bank + Vector3((band - 1) * 0.43, -5.3, 2.24 - band * 0.035), Vector3(0.48, 10.0 + band, 0.14), Color("84bdbe").lightened(band * 0.07))
		for tier in range(2):
			box(self, bank + Vector3(side * (5.0 + tier * 2.6), tier * 3.2 - 5, -5), Vector3(5.5, 9.0 + tier * 4, 11), rock.lightened(tier * 0.1))

func _tree(point: Vector3, height: float) -> void:
	box(self, point + Vector3.UP * height * 0.48, Vector3(1.1, height, 1.1), Color("755846"))
	box(self, point + Vector3(0.57, height * 0.4, 0.15), Vector3(0.16, height * 0.72, 0.33), Color("927356"))
	for tier in range(4):
		var width := 5.25 - tier * 0.88
		box(self, point + Vector3.UP * (height - 2.4 + tier * 1.25), Vector3(width, 1.4, width * 0.88), Color("527452").lightened(tier * 0.085))

func _cave(point: Vector3, rock: Color, step: int) -> void:
	for side in [-1, 1]:
		box(self, point + Vector3(side * 6.4, 5.0, -3.3), Vector3(5.0, 18, 6.0), rock)
		for tier in range(3):
			box(self, point + Vector3(side * (4.4 - tier * 1.6), 8.8 + tier * 1.4, -3), Vector3(3.5, 3.0, 4.0), rock.lightened(tier * 0.085))
		var mushroom := point + Vector3(side * 3.1, 0, float(step % 2) * 1.1)
		cylinder(self, mushroom + Vector3.UP * 0.48, 0.18, 0.96, Color("d6c1b4"))
		var cap := ball(self, mushroom + Vector3.UP * 1.03, 0.67, Color("ba837e"))
		cap.scale.y = 0.42

func _canyon_landing(point: Vector3, half: Vector2, rock: Color, step: int) -> void:
	var deck := Node3D.new()
	add_child(deck)
	deck.position = point
	landing_decks.append(deck)
	box(deck, Vector3.DOWN * 0.18, Vector3(half.x * 2.0, 0.36, half.y * 2.0), rock)
	box(deck, Vector3.DOWN * 0.048, Vector3(half.x * 2.02, 0.085, half.y * 2.02), ground_color)
	if step > 0:
		var side := signf(point.x)
		box(deck, Vector3(side * 1.8, -0.41, -0.80), Vector3(1.35, 0.5, 0.90), rock.darkened(0.12))

func _canyon_walls(rock: Color, count: int) -> void:
	for side in [-1, 1]:
		for tier in range(count + 4):
			var y := tier * 3.7 - 4.8
			var rock_z := -tier * 0.75 - 4.0
			var wall := box(self, Vector3(side * (6.45 + sin(tier * 1.9) * 0.32), y, rock_z), Vector3(4.35, 3.94, 16.0), rock.lightened((tier % 4) * 0.045))
			wall.rotation.z = sin(tier * 2.0) * 0.035
			for layer in range(2):
				box(self, Vector3(side * (4.47 + layer * 0.18), y + layer * 1.2 - 1.0, rock_z + 4.0 - layer * 4.0), Vector3(0.76, 1.4, 5.0), rock.lightened(0.09 + layer * 0.06))
			if tier % 2 == 0:
				var band := Vector3(side * 4.26, y - 1.35, rock_z - 0.9)
				box(self, band, Vector3(0.24, 0.18, 3.6), rock.darkened(0.17))
				box(self, band + Vector3(0.0, 0.28, 0.76), Vector3(0.30, 0.11, 1.7), rock.lightened(0.16))
		_tree(Vector3(side * 5.9, count * 3.65 + 2.0, -count * 0.75 - 3.0), 9.8)

func _flag(point: Vector3) -> void:
	cylinder(self, point + Vector3(0.8, 1.35, -0.9), 0.055, 2.7, Color("f0e5d3"))
	box(self, point + Vector3(1.27, 2.38, -0.9), Vector3(0.92, 0.48, 0.09), Color("bf6751"))

func _build_gap(course_index: int, step: int) -> void:
	var from := pads[step]
	var to := pads[step + 1]
	var mid := from.lerp(to, 0.55)
	var main_side := signf(to.x)
	if canyon:
		mid.y = to.y
		mid.z = to.z - 1.80
	var main_mode := 0
	match course_index:
		0: main_mode = [0, 1, 1, 3][step]
		1: main_mode = [1, 1, 4, 1, 4, 3][step]
		2: main_mode = [3, 0, 3, 1, 4, 3][step]
		3: main_mode = [2, 0, 2, 1, 4, 2][step]
		4, 5: main_mode = [4, 1, 2, 3, 4][step % 5]
	for lane in range(2):
		var side := main_side if lane == 0 else -main_side
		var point := Vector3(side * 2.55, mid.y + 4.25 + lane * 0.46, mid.z - lane * 0.42)
		if canyon:
			point = Vector3(side * 2.10, mid.y + 2.80 - lane * 0.33, mid.z + lane * 0.67)
		var hook := Node3D.new()
		add_child(hook)
		hook.position = point
		var mode := main_mode if lane == 0 else (main_mode + 1) % MODES.size()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.26
		torus.outer_radius = 0.43
		torus.rings = 12
		torus.ring_segments = 8
		var rim := shape(hook, torus, Vector3.ZERO, RING_COLORS[mode])
		rim.rotation.x = PI / 2.0
		rim.material_override = material(RING_COLORS[mode], true)
		var marker := box(hook, Vector3(0, 0.57, 0), Vector3(0.17, 0.17, 0.14), Color("fff1ca"))
		marker.rotation.z = PI / 4.0
		var socket := box(hook, Vector3(side * 0.36, 0, -0.18), Vector3(0.39, 0.27, 0.32), Color("604f44"))
		if canyon:
			box(hook, Vector3(side * 1.26, 0.0, -0.25), Vector3(2.25, 0.22, 0.31), Color("765947"))
		else:
			socket.position.z -= 0.48
			box(self, point + Vector3(side * 1.15, 0, -0.65), Vector3(1.7, 0.22, 0.24), Color("765947"))
			box(self, point + Vector3(side * 2.0, -9.0, -0.65), Vector3(0.42, 18.0, 0.42), Color("866650"))
		rings.append({"node": hook, "rim": rim, "marker": marker, "base": point, "mode": mode, "step": step, "lane": lane})
	if course_index >= 2 and step % 2 == 1:
		var point := from.lerp(to, 0.62) + Vector3(-main_side * 1.65, 1.1, -0.15)
		var bumper := ball(self, point, 0.53, Color("c68367"))
		var band := cylinder(bumper, Vector3.ZERO, 0.54, 0.16, Color("f1c688"))
		band.rotation.z = PI / 2.0
		bumpers.append({"node": bumper, "base": point, "step": step})

func update_elements(elapsed: float, easy: bool, active_step: int, aimed: int) -> void:
	var t := elapsed * (0.7 if easy else 1.0)
	for i in range(rings.size()):
		var ring := rings[i]
		var hook: Node3D = ring.node
		var rim: MeshInstance3D = ring.rim
		var marker: MeshInstance3D = ring.marker
		if ring.mode == 4:
			hook.position = ring.base + Vector3(sin(t * 1.45 + i) * 0.88, sin(t * 1.1 + i) * 0.33, 0)
		var color: Color = RING_COLORS[ring.mode]
		if ring.step != active_step:
			color = color.darkened(0.47)
		rim.material_override = material(color, true)
		marker.visible = ring.step == active_step
		marker.scale = Vector3.ONE * (1.5 if i == aimed else 0.85)
	for bumper in bumpers:
		var node: Node3D = bumper.node
		node.visible = bumper.step == active_step
		node.position = bumper.base + Vector3(sin(t * 1.9 + bumper.step) * 1.15, cos(t + bumper.step) * 0.27, 0)

func clear_camera_sight(eye: Vector3, subject: Vector3) -> void:
	for i in range(landing_decks.size()):
		var point := pads[i]
		var half := pad_half_sizes[i]
		var bounds := AABB(point - Vector3(half.x, 0.37, half.y), Vector3(half.x * 2.0, 0.43, half.y * 2.0))
		var head := subject + Vector3.UP * 0.24
		var feet := subject - Vector3.UP * 0.83
		landing_decks[i].visible = bounds.intersects_segment(eye, head) == null and bounds.intersects_segment(eye, feet) == null

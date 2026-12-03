extends Node3D

const Course := preload("res://climb_world.gd")
const Store := preload("res://climb_save.gd")
const AdventureAudio := preload("res://climb_audio.gd")
const AdventureUI := preload("res://climb_ui.gd")
const FOOT_HEIGHT := 0.71
const GRAVITY := 15.0
const MAX_REACH := 12.4
const AIM_DRAG := 32.0

enum Motion { LANDED, ROPE, AIR, RESCUE, FINISHED }

var save := Store.new()
var audio := AdventureAudio.new()
var ui := AdventureUI.new()
var world: Course
var hero: Node3D
var body: Node3D
var cable: MeshInstance3D
var camera: Camera3D
var motion := Motion.LANDED
var course := 0
var step := 0
var elapsed := 0.0
var state_time := 0.0
var velocity := Vector3.ZERO
var rope_length := 0.0
var attached := -1
var aimed := -1
var assist_flight := false
var air_time := 0.0
var flight_time := 0.0
var flight_target := Vector3.ZERO
var steer := Vector2.ZERO
var looking_at := Vector3.ZERO
var facing := 0.0
var play := false
var paused := false
var pointer_id := -2
var pointer_start := Vector2.ZERO
var pointer_offset := Vector2.ZERO
var rescue_from := Vector3.ZERO
var rescue_target := 0
var rescue_skipped := false
var feedback := ""
var feedback_time := 0.0
var falls_on_step := 0
var mistakes := 0
var guide := false
var tutorial_run := false
var glider_open := false
var glider_used := false
var balloon: Node3D
var glider: Node3D
var experienced := false
var new_tokens := 0
var bobbing_parts: Array[Node3D] = []
var scarf_tail: Node3D

func _ready() -> void:
	save.read()
	add_child(audio)
	camera = Camera3D.new()
	camera.current = true
	get_viewport().size_changed.connect(_adjust_fov)
	_adjust_fov()
	camera.near = 0.15
	camera.far = 145.0
	add_child(camera)
	add_child(ui)
	ui.setup(self)
	audio.sync_settings(save.settings)
	course = save.active_course
	_build(course, save.checkpoint)
	ui.show_page("home")

func _build(level: int, checkpoint: int) -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	world = Course.new()
	add_child(world)
	world.build(level, save.settings.low)
	course = level
	step = clampi(checkpoint, 0, world.pads.size() - 2)
	motion = Motion.LANDED
	elapsed = 0.0
	state_time = 0.0
	velocity = Vector3.ZERO
	attached = -1
	aimed = step * 2
	facing = 0.0
	pointer_id = -2
	steer = Vector2.ZERO
	falls_on_step = 0
	mistakes = 1 if save.helped and checkpoint > 0 else 0
	new_tokens = 0
	feedback_time = 0.0
	glider_open = false
	glider_used = false
	_build_hero()
	hero.position = pad_position(step)
	_update_camera(1.0)
	for i in range(world.pickups.size()):
		world.pickups[i].visible = "%d/%d" % [course, i + 1] not in save.collected
	world.update_elements(elapsed, save.settings.easy, step, aimed)
	_update_hud()

func _build_hero() -> void:
	hero = Node3D.new()
	world.add_child(hero)
	body = Node3D.new()
	hero.add_child(body)
	var cream := Color("eee9df")
	var leather := Color("795744")
	var slate := Color("77748b")
	var scarf_color: Color = Store.SCARF_COLORS[save.equipped]
	world.ball(body, Vector3(0, 0.62, 0), 0.255, cream)
	var jacket := world.ball(body, Vector3(0, 0.095, 0.02), 0.305, slate)
	jacket.scale = Vector3(0.91, 1.25, 0.79)
	var belt := world.ball(body, Vector3(0, -0.105, 0.015), 0.286, leather)
	belt.scale = Vector3(0.94, 0.27, 0.81)
	bobbing_parts.clear()
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		body.add_child(leg)
		leg.position = Vector3(side * 0.145, -0.14, 0)
		var knee := world.ball(leg, Vector3(0, -0.19, 0), 0.124, slate)
		knee.scale.y = 1.85
		var boot := world.ball(leg, Vector3(0, -0.43, -0.045), 0.133, leather)
		boot.scale = Vector3(0.94, 0.94, 1.45)
		bobbing_parts.append(leg)
		var arm := Node3D.new()
		body.add_child(arm)
		arm.position = Vector3(side * 0.29, 0.28, 0.01)
		arm.rotation.z = side * 0.25
		var sleeve := world.ball(arm, Vector3(0, -0.15, 0), 0.105, slate)
		sleeve.scale.y = 1.85
		var cuff := world.ball(arm, Vector3(0, -0.28, 0), 0.11, leather)
		cuff.scale.y = 0.50
		world.ball(arm, Vector3(0, -0.345, 0), 0.112, cream)
		bobbing_parts.append(arm)
	var collar := world.ball(body, Vector3(0, 0.38, 0.035), 0.228, scarf_color)
	collar.scale = Vector3(1.04, 0.44, 0.98)
	scarf_tail = Node3D.new()
	body.add_child(scarf_tail)
	scarf_tail.position = Vector3(0.13, 0.38, 0.18)
	for i in range(4):
		var fabric := world.ball(scarf_tail, Vector3(0.043 * i, -0.085 * i, 0.035 + 0.032 * i), 0.10, scarf_color)
		fabric.scale = Vector3(0.77, 1.2, 0.46)
	cable = world.cylinder(world, Vector3.ZERO, 0.028, 1.0, Color("ddd0a9"))
	cable.material_override = world.material(Color("ddd0a9"), true)
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cable.visible = false
	glider = Node3D.new()
	hero.add_child(glider)
	glider.position = Vector3(0, 1.50, 0)
	var canopy := world.ball(glider, Vector3.ZERO, 0.85, Color("c48251"))
	canopy.scale = Vector3(1.30, 0.19, 0.72)
	for side in [-1.0, 1.0]:
		var strut := world.cylinder(glider, Vector3(side * 0.50, -0.4, 0), 0.014, 0.92, Color("e6d4a9"))
		strut.rotation.z = -side * 0.65
	glider.visible = false
	balloon = Node3D.new()
	hero.add_child(balloon)
	balloon.position = Vector3(0, 1.56, 0)
	var float_bag := world.ball(balloon, Vector3.UP * 0.23, 0.42, Color("d8a15b"))
	float_bag.scale.y = 1.3
	world.cylinder(balloon, Vector3.DOWN * 0.34, 0.014, 0.69, Color("e6d4a9"))
	balloon.visible = false

func pad_position(index: int) -> Vector3:
	return world.pads[index] + Vector3.UP * FOOT_HEIGHT

func start_course(level: int, checkpoint := 0, tutorial := false) -> void:
	if level < 0 or level > save.unlocked_course:
		return
	guide = tutorial or level == 0
	tutorial_run = tutorial
	experienced = false
	if not tutorial_run:
		if level != save.active_course or checkpoint == 0:
			save.helped = false
		save.active_course = level
		save.checkpoint = checkpoint
	play = true
	paused = false
	_build(level, checkpoint)
	ui.show_page("")
	audio.music(true)
	_store_progress()

func play_saved() -> void:
	start_course(save.active_course, save.checkpoint)

func go_home() -> void:
	_store_progress()
	play = false
	paused = false
	pointer_id = -2
	ui.show_page("home")
	audio.music(false)
	_update_camera(1.0)

func toggle_pause() -> void:
	if not play or motion == Motion.FINISHED:
		return
	paused = not paused
	pointer_id = -2
	steer = Vector2.ZERO
	ui.show_page("pause" if paused else "")
	if paused:
		_store_progress()

func toggle_setting(key: String) -> void:
	if not save.settings.has(key):
		return
	save.settings[key] = not save.settings[key]
	audio.sync_settings(save.settings)
	world.set_quality(save.settings.low)
	_store_progress()

func equip_scarf(id: int) -> void:
	if not save.equip_scarf(id):
		return
	var position_before := hero.position
	hero.queue_free()
	cable.queue_free()
	_build_hero()
	hero.position = position_before
	_store_progress()

func _store_progress() -> void:
	var result := save.write()
	if result != OK:
		push_warning("Progress save failed: %s" % error_string(result))

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if play and not paused and motion != Motion.FINISHED:
			toggle_pause()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back()

func handle_back() -> void:
	match ui.page:
		"": toggle_pause()
		"pause": toggle_pause()
		"home": return
		"results": go_home()
		"restart": ui.show_page("pause")
		_: ui.show_page("pause" if paused else "home")

func _input(event: InputEvent) -> void:
	if pointer_id == -2:
		return
	if event is InputEventScreenTouch and event.index == pointer_id and not event.pressed:
		_pointer(event.index, event.position, false, event.canceled)
	elif event is InputEventScreenDrag and event.index == pointer_id:
		_drag(event.position)
	elif event is InputEventMouseButton and pointer_id == -1 and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_pointer(-1, event.position, false)
	elif event is InputEventMouseMotion and pointer_id == -1:
		_drag(event.position)
	else:
		return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			handle_back()
		elif play and not paused and motion != Motion.FINISHED:
			match event.keycode:
				KEY_SPACE: primary_action()
				KEY_TAB: switch_ring()
				KEY_H: help()
		return
	if not play or paused or motion in [Motion.RESCUE, Motion.FINISHED]:
		return
	if event is InputEventScreenTouch and event.pressed:
		_pointer(event.index, event.position, true, event.canceled)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_pointer(-1, event.position, true)

func _pointer(id: int, point: Vector2, pressed: bool, canceled := false) -> void:
	if pressed:
		if pointer_id != -2:
			return
		pointer_id = id
		pointer_start = point
		pointer_offset = Vector2.ZERO
		if motion in [Motion.LANDED, Motion.AIR]:
			_aim_at(point)
	elif pointer_id == id:
		pointer_id = -2
		if not canceled:
			if motion == Motion.ROPE:
				release(steer)
			elif motion != Motion.AIR or pointer_offset.length() < AIM_DRAG:
				attach(aimed)
		steer = Vector2.ZERO

func _drag(point: Vector2) -> void:
	pointer_offset = point - pointer_start
	if motion == Motion.LANDED:
		_aim_at(point)
	else:
		steer = (pointer_offset / 90.0).limit_length()

func _aim_at(point: Vector2) -> void:
	var limit := 100.0
	for ring_index in range(step * 2, mini(step * 2 + 2, world.rings.size())):
		var hook: Node3D = world.rings[ring_index].node
		if camera.is_position_behind(hook.global_position):
			continue
		var distance := camera.unproject_position(hook.global_position).distance_to(point)
		if distance < limit:
			limit = distance
			aimed = ring_index

func primary_action() -> void:
	if motion == Motion.ROPE:
		release(Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down"))
	elif motion in [Motion.LANDED, Motion.AIR]:
		attach(aimed)

func switch_ring() -> void:
	if motion in [Motion.LANDED, Motion.AIR]:
		aimed = step * 2 + (1 if aimed == step * 2 else 0)

func attach(ring_index: int) -> bool:
	if motion not in [Motion.LANDED, Motion.AIR] or ring_index < 0 or ring_index >= world.rings.size():
		return false
	var ring := world.rings[ring_index]
	var hook: Node3D = ring.node
	var distance := hero.position.distance_to(hook.position)
	if ring.step != step or distance > MAX_REACH or distance < 0.15:
		return false
	if motion == Motion.LANDED:
		var forward := (world.pads[step + 1] - world.pads[step]).slide(Vector3.UP).normalized()
		velocity = forward * 3.4 + Vector3.UP * 2.3
	_glider_close()
	rope_length = distance
	attached = ring_index
	aimed = ring_index
	motion = Motion.ROPE
	state_time = 0.0
	assist_flight = false
	audio.effect("hook")
	return true

func _move_rope(dt: float, input: Vector2) -> void:
	var ring := world.rings[attached]
	var hook: Node3D = ring.node
	var radial := (hero.position - hook.position).normalized()
	var along := (world.pads[step + 1] - world.pads[step]).slide(Vector3.UP).normalized()
	var tangent := along.slide(radial)
	var side := along.cross(Vector3.UP)
	var drive := tangent * 7.4
	var reel := 3.9
	match int(ring.mode):
		1:
			drive = tangent * (7.4 + 2.5 * sin(state_time * 3.5))
			reel = 2.7
		2:
			var around := Vector3.UP.cross(radial).normalized()
			drive = around * (-8.2 if ring.lane else 8.2) + tangent * 4.5
			reel = 3.15
		3:
			drive = Vector3.UP.slide(radial) * 10.5 + tangent * 7.5
			reel = 4.6
		4:
			reel = 3.45
	if input.length() > 0.1:
		drive += (side * input.x - along * input.y).slide(radial) * 11.0
	velocity += (Vector3.DOWN * GRAVITY + drive) * dt
	velocity *= pow(0.96, dt * 10.0)
	velocity = velocity.limit_length(13.0)
	var previous := hero.position
	rope_length = maxf(1.9, rope_length - reel * dt)
	var position_after := previous + velocity * dt
	var offset := position_after - hook.position
	if offset.length() > rope_length:
		position_after = hook.position + offset.normalized() * rope_length
	if world.canyon:
		position_after.x = clampf(position_after.x, -3.32, 3.32)
	hero.position = position_after
	velocity = ((hero.position - previous) / dt).limit_length(16.0)
	var hand := hero.position + Vector3(0.20, 0.43, -0.14)
	var rope := hook.position - hand
	cable.visible = rope.length_squared() > 0.001
	if cable.visible:
		cable.position = (hook.position + hand) * 0.5
		cable.scale = Vector3(1.0, rope.length(), 1.0)
		cable.quaternion = Quaternion(Vector3.UP, rope.normalized())

func release(input := Vector2.ZERO) -> void:
	if motion != Motion.ROPE:
		return
	var origin := hero.position
	var next := pad_position(step + 1)
	var toward := (next - pad_position(step)).slide(Vector3.UP).normalized()
	var side := toward.cross(Vector3.UP)
	var centered := input.length() <= 0.25
	flight_target = next
	if not centered:
		flight_target = origin + side * input.x * 7.0 - toward * input.y * 9.0
		flight_target.y = next.y if input.y < 0.0 else minf(origin.y, next.y)
	var drift := (flight_target - origin).slide(Vector3.UP)
	var height := flight_target.y - origin.y
	var hang := clampf(0.96 + drift.length() * 0.045 + maxf(height, 0.0) * 0.055, 1.05, 1.65)
	var ideal := drift / hang
	ideal.y = height / hang + GRAVITY * hang * 0.5
	# The hook gives a kick on release. More of the swing is preserved outside Easy mode.
	var momentum := 0.22 if save.settings.easy and centered else 0.43
	var late := smoothstep(0.20, 0.95, state_time)
	velocity = ideal.lerp(velocity, momentum * late)
	if centered:
		velocity.y = maxf(velocity.y, ideal.y + (0.12 if save.settings.easy else -0.25))
	else:
		velocity.y += maxf(0.0, -input.y) * 3.1
	assist_flight = centered and save.settings.easy
	flight_time = hang
	air_time = 0.0
	state_time = 0.0
	motion = Motion.AIR
	cable.visible = false
	attached = -1
	audio.effect("release")
	experienced = true

func _move_air(dt: float, input: Vector2) -> void:
	air_time += dt
	var previous := hero.position
	if input.length() > 0.15:
		assist_flight = false
		var forward := (world.pads[step + 1] - world.pads[step]).slide(Vector3.UP).normalized()
		velocity += (forward.cross(Vector3.UP) * input.x - forward * input.y) * dt * 7.2
	if assist_flight:
		var remain := maxf(0.16, flight_time - air_time)
		var correction := (flight_target - previous).slide(Vector3.UP) / remain
		var flat := velocity.slide(Vector3.UP).move_toward(correction.limit_length(12.0), dt * 24.0)
		velocity.x = flat.x
		velocity.z = flat.z
	velocity.y -= GRAVITY * dt * (0.40 if glider_open else 1.0)
	if glider_open:
		velocity.y = maxf(velocity.y, -3.1)
		var goal := pad_position(step + 1) - previous
		var flat := velocity.slide(Vector3.UP).move_toward(goal.slide(Vector3.UP).limit_length(5.0), dt * 13.0)
		velocity.x = flat.x
		velocity.z = flat.z
	hero.position += velocity * dt
	if world.canyon and absf(hero.position.x) > 3.32:
		hero.position.x = clampf(hero.position.x, -3.32, 3.32)
		velocity.x *= -0.28
	if velocity.y < 0.0:
		for landing in [step + 1, step]:
			var top := pad_position(landing)
			if previous.y < top.y or hero.position.y > top.y:
				continue
			var portion := (previous.y - top.y) / (previous.y - hero.position.y)
			var contact := previous.lerp(hero.position, portion) - top
			var half := world.pad_half_sizes[landing]
			var grace := 0.28 if save.settings.easy else 0.05
			if absf(contact.x) <= half.x + grace and absf(contact.z) <= half.y + grace:
				_land(landing)
				return
	for bumper in world.bumpers:
		if bumper.step != step:
			continue
		var node: Node3D = bumper.node
		var nearest := Geometry3D.get_closest_point_to_segment(node.position, previous, hero.position)
		if nearest.distance_squared_to(node.position) < 0.63 and not assist_flight:
			_begin_rescue(false)
			return
	if hero.position.y < world.pads[step].y - 4.2 or air_time > (7.0 if glider_open else 4.2):
		_begin_rescue(false)

func _land(landing: int) -> void:
	var progressed := landing > step
	step = landing
	hero.position = pad_position(landing)
	velocity = Vector3.ZERO
	motion = Motion.LANDED
	state_time = 0.0
	cable.visible = false
	balloon.visible = false
	_glider_close()
	aimed = step * 2
	if not progressed:
		_message("Back on the ledge")
		audio.effect("land")
		return
	falls_on_step = 0
	glider_used = false
	var earned := 0
	if tutorial_run or (not rescue_skipped and save.collect(course, landing)):
		world.pickups[landing - 1].visible = false
		earned = 1
		new_tokens += 0 if tutorial_run else 1
	rescue_skipped = false
	var last := world.pads.size() - 1
	if landing == last:
		var stars := 3 if mistakes == 0 else (2 if mistakes <= 2 else 1)
		var bonus := 0 if tutorial_run else save.complete(course, stars)
		motion = Motion.FINISHED
		_store_progress()
		ui.show_results(stars, new_tokens + bonus)
		audio.effect("win")
		return
	if not tutorial_run:
		save.checkpoint = step
		_store_progress()
	_message("Nice grip!" if step % 2 else "That rock rocks!")
	audio.effect("token" if earned else "land")

func help() -> void:
	if motion in [Motion.RESCUE, Motion.FINISHED]:
		return
	if can_glide():
		glider_used = true
		glider_open = true
		glider.visible = true
		_message("Glider open!")
		audio.effect("release")
		return
	if motion == Motion.LANDED and falls_on_step < 2:
		aimed = step * 2
		_message("Try the marked ring")
		audio.effect("click")
		return
	_begin_rescue(motion == Motion.LANDED and falls_on_step >= 2)

func can_glide() -> bool:
	return motion == Motion.AIR and save.best_stars[2] > 0 and not glider_used and hero.position.y > pad_position(step + 1).y

func _glider_close() -> void:
	glider_open = false
	glider.visible = false

func _begin_rescue(skip: bool) -> void:
	if skip:
		rescue_target = mini(step + 1, world.pads.size() - 1)
	else:
		rescue_target = step
		falls_on_step += 1
	mistakes += 1
	if not tutorial_run:
		save.helped = true
	rescue_skipped = skip
	rescue_from = hero.position
	motion = Motion.RESCUE
	state_time = 0.0
	attached = -1
	cable.visible = false
	_glider_close()
	balloon.visible = true
	_message("Balloon ride!" if skip else "Oopsie! Back you go")
	audio.effect("rescue")

func _move_rescue() -> void:
	var portion := clampf(state_time / 0.84, 0.0, 1.0)
	hero.position = rescue_from.lerp(pad_position(rescue_target), smoothstep(0.0, 1.0, portion))
	if not save.settings.reduced_motion:
		hero.position += Vector3.UP * sin(portion * PI)
	if portion >= 1.0:
		var used_balloon := rescue_skipped
		_land(rescue_target)
		if not used_balloon:
			_message("Try Help for a lift" if falls_on_step >= 2 else "Ready to try again")
		rescue_skipped = false

func _message(text: String) -> void:
	feedback = text
	feedback_time = 2.4

func _adjust_fov() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var aspect := maxf(0.34, viewport.x / maxf(1.0, viewport.y))
	camera.fov = maxf(67.0, rad_to_deg(2.0 * atan(tan(deg_to_rad(21.5)) / aspect)))

func _update_camera(weight: float) -> void:
	var pose := hero.position
	var offset := Vector3(0.54, 2.05, 4.70)
	var view := Vector3(0, 0.75, -5.2)
	if world.canyon:
		var on_ledge := motion == Motion.LANDED
		offset = Vector3(-pose.x * (0.72 if on_ledge else 0.14), 2.3, 6.55)
		view = Vector3(-pose.x * (0.88 if on_ledge else 0.27), 2.45, -4.0)
	if not play:
		offset.y = 1.32
		view.y = -2.16
	camera.position = camera.position.lerp(pose + offset, weight)
	looking_at = looking_at.lerp(pose + view, weight)
	camera.look_at(looking_at)
	world.clear_camera_sight(camera.position, pose + Vector3.UP * 0.40)

func _animate(dt: float) -> void:
	var reduced: bool = save.settings.reduced_motion
	var move := 0.0 if reduced else sin(elapsed * 6.7)
	var leaning := clampf(-velocity.x * 0.035, -0.36, 0.36)
	if motion == Motion.RESCUE and not reduced:
		leaning = sin(state_time * 20.0) * 0.26
	var weight := 1.0 - exp(-dt * 9.0)
	var desired_facing := 0.0
	if absf(velocity.x) + absf(velocity.z) > 1.0:
		desired_facing = clampf(atan2(-velocity.x, maxf(1.8, -velocity.z)), -1.15, 1.15)
	facing = lerp_angle(facing, desired_facing, weight)
	hero.rotation.y = facing
	body.rotation.z = lerpf(body.rotation.z, leaning, weight)
	body.scale.y = (0.92 + 0.08 * clampf(state_time / 0.24, 0.0, 1.0)) if motion == Motion.LANDED and not reduced else 1.0
	for i in range(bobbing_parts.size()):
		var part := bobbing_parts[i]
		var pose := 0.0 if reduced else move * 0.11 * (-1.0 if i >= 2 else 1.0)
		if motion in [Motion.ROPE, Motion.AIR]:
			pose += -2.42 if i == 3 and motion == Motion.ROPE else (-0.86 if i % 2 else -0.32)
		part.rotation.x = lerpf(part.rotation.x, pose, weight)
	scarf_tail.rotation.x = 0.0 if reduced else clampf(velocity.length() * 0.045, 0.0, 0.64) + move * 0.12
	for i in range(world.pickups.size()):
		var token := world.pickups[i]
		if token.visible and not reduced:
			token.rotation.y = elapsed * 1.2 + i
			token.position.y = world.pads[i + 1].y + 0.68 + sin(elapsed * 2.2 + i) * 0.17

func _update_hud() -> void:
	if not is_instance_valid(ui):
		return
	var hint := ""
	var action := "Hook"
	match motion:
		Motion.ROPE:
			var mode: int = world.rings[attached].mode
			action = "Let Go"
			hint = "%s • let go to jump" % Course.MODES[mode]
			if guide and not experienced:
				hint = "Hold on, then tap Let Go"
		Motion.AIR:
			action = "Hook"
			hint = "Drag to steer in the air"
		Motion.LANDED:
			hint = "Tap a ring or press Hook" if not guide or step == 0 else ["Choose a ring on either side", "Drag to steer while on the rope", "Reach the flag ahead"][mini(step - 1, 2)]
		Motion.RESCUE:
			action = "Hold on"
	ui.update_hud(Course.COURSES[course][0], step, world.pads.size() - 1, save.tokens,
		feedback if feedback_time > 0.0 else hint, action, motion in [Motion.LANDED, Motion.AIR],
		motion != Motion.RESCUE, save.settings.left_handed, can_glide())

func _physics_process(dt: float) -> void:
	if not play or paused:
		return
	if motion == Motion.FINISHED:
		return
	elapsed += dt
	state_time += dt
	feedback_time = maxf(0.0, feedback_time - dt)
	world.update_elements(elapsed, save.settings.easy, step, aimed)
	var keyboard := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var input := steer if steer.length() > keyboard.length() else keyboard
	match motion:
		Motion.ROPE: _move_rope(dt, input)
		Motion.AIR: _move_air(dt, input)
		Motion.RESCUE: _move_rescue()
	_animate(dt)
	_update_camera(1.0 - exp(-dt * (12.0 if save.settings.reduced_motion else 7.0)))
	_update_hud()

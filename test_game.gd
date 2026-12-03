extends SceneTree

const Game := preload("res://game.gd")
const Store := preload("res://climb_save.gd")
const SAVE_PATH := "user://last_chance_test.cfg"

var game: Game
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _clear_test_save() -> void:
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".legacy"]:
		var path := SAVE_PATH + str(suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _run() -> void:
	_clear_test_save()
	game = preload("res://main.tscn").instantiate()
	game.save.path = SAVE_PATH
	game.save.legacy_path = SAVE_PATH + ".legacy"
	game.save.settings.music = false
	game.save.settings.sound = false
	root.add_child(game)
	game.set_physics_process(false)
	_check(game.ui.page == "home", "Home should be visible at launch")
	if "--capture" in OS.get_cmdline_user_args():
		await _capture()
		await _close()
		return
	_test_courses()
	_test_rescue_and_input()
	_test_save()
	await _close()

func _close() -> void:
	_clear_test_save()
	game.audio._music_player.stop()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS: course traversal, menus, touch, rescue, rewards and save recovery")
	else:
		for issue in failures:
			push_error(issue)
	quit(0 if failures.is_empty() else 1)

func _tick(times: int) -> void:
	for frame in range(times):
		game._physics_process(1.0 / 60.0)

func _hop(hold: int) -> bool:
	var previous := game.step
	var rings := game.world.rings
	_check(game.aimed >= 0 and game.aimed < rings.size(), "Active ring should exist")
	if not game.attach(game.aimed):
		return false
	_tick(hold)
	game.release()
	_tick(160)
	return game.step == previous + 1

func _test_courses() -> void:
	for course in range(6):
		game.start_course(course)
		var count := game.world.pads.size() - 1
		for step in range(count):
			var hold: int = [12, 30, 55, 90][step % 4]
			_check(_hop(hold), "Easy primary route: trail %d ledge %d hold %d" % [course + 1, step + 1, hold])
			if game.step != step + 1:
				break
		_check(game.motion == Game.Motion.FINISHED and game.ui.page == "results", "Results should open for every finished trail")
		_check(game.save.best_stars[course] == 3, "Clean clear should earn three stars")
	var balance := game.save.tokens
	for course in range(6):
		game.start_course(course)
		var count := game.world.pads.size() - 1
		for step in range(count):
			game.switch_ring()
			_check(game.aimed == step * 2 + 1, "Other Ring should switch aim")
			_check(_hop(47), "Easy alternate route: trail %d ledge %d" % [course + 1, step + 1])
			if game.step != step + 1:
				break
	_check(game.save.tokens == balance, "Replaying earned rewards should not duplicate them")
	game.save.settings.easy = false
	for course in range(6):
		game.start_course(course)
		for step in range(game.world.pads.size() - 1):
			_check(_hop(31), "Manual steering route: trail %d ledge %d" % [course + 1, step + 1])
			if game.step != step + 1:
				break
	game.save.settings.easy = true
	_check(game.save.unlocked_course == 5, "All six trails should unlock")

func _test_rescue_and_input() -> void:
	game.start_course(2)
	var chosen := 1
	var hook: Node3D = game.world.rings[chosen].node
	var point := game.camera.unproject_position(hook.position)
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.index = 7
	touch.pressed = true
	game._unhandled_input(touch)
	touch.pressed = false
	game._input(touch)
	_check(game.attached == chosen and game.motion == Game.Motion.ROPE, "Touching the off-center ring should attach to it")
	_tick(30)
	var before := game.hero.position
	game.toggle_pause()
	_tick(15)
	_check(game.hero.position == before and game.ui.page == "pause", "Pause should freeze rope simulation")
	game.handle_back()
	_check(game.ui.page.is_empty() and not game.paused, "Back from pause should resume")
	game.release(Vector2(0, 1))
	_check(game.velocity.z > 0.0, "A downward drag should launch backward on this route")
	_tick(400)
	_check(game.step == 0 and game.motion == Game.Motion.LANDED, "A miss should recover on the same ledge")
	while game.falls_on_step < 2:
		game._begin_rescue(false)
		_tick(85)
	var balance := game.save.tokens
	game.help()
	_tick(85)
	_check(game.step == 1 and game.motion == Game.Motion.LANDED, "Help should lift the player one ledge after repeated misses")
	_check(game.save.tokens == balance, "A balloon skip should not duplicate an earned token")
	game.go_home()
	game.play_saved()
	_check(game.course == 2 and game.step == 1, "Continue should reopen the saved ledge")
	_check(game.save.helped, "Restarting an assisted run should preserve its rescue flag")
	game.toggle_setting("left_handed")
	game._update_hud()
	_check(game.ui.primary.get_index() == 0, "Left-handed layout should move the main button")
	game.toggle_setting("left_handed")
	game.start_course(0, 0, true)
	_check(_hop(35), "Practice should use a playable course")
	_check(game.save.active_course == 2 and game.save.checkpoint == 1, "Practice should leave the active trail intact")
	game.go_home()
	game.start_course(0, 0, true)
	game.primary_action()
	_tick(28)
	game.primary_action()
	for frame in range(55):
		if game.can_glide():
			break
		_tick(1)
	_check(game.can_glide(), "Clearing Twin Rock Rift should unlock airborne glider use")
	game.help()
	_check(game.glider_open and game.glider.visible and not game.can_glide(), "Glider should open once per gap")
	_tick(420)
	_check(not game.glider_open, "Glider should close at landing or rescue")
	game.go_home()

func _test_save() -> void:
	var store := Store.new()
	store.path = SAVE_PATH
	store.legacy_path = SAVE_PATH + ".legacy"
	store.read()
	_check(store.unlocked_course == 5 and store.active_course == 2 and store.checkpoint == 1, "Save should round-trip")
	var balance := store.tokens
	_check(store.equip_scarf(1) and store.equipped == 1 and store.tokens == balance - 8, "Scarf should cost only its advertised token price")
	_check(store.equip_scarf(1) and store.tokens == balance - 8, "Owned scarves should re-equip without charging")
	_check(store.write() == OK, "Saving a cosmetic should succeed")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string("broken file")
	file.close()
	var backup := Store.new()
	backup.path = SAVE_PATH
	backup.read()
	_check(backup.unlocked_course == 5 and backup.checkpoint == 1, "A corrupt main save should load its last valid backup")
	_clear_test_save()
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "stage", 3)
	legacy.set_value("progress", "coins", 19)
	legacy.save(SAVE_PATH + ".legacy")
	var migrated := Store.new()
	migrated.path = SAVE_PATH
	migrated.legacy_path = SAVE_PATH + ".legacy"
	migrated.read()
	_check(migrated.active_course == 2 and migrated.tokens == 19, "Legacy stage and coins should migrate")

func _capture() -> void:
	await _shot("camp")
	game.save.unlocked_course = 5
	game.start_course(0)
	await _shot("fernwood")
	game.start_course(2)
	await _shot("rift")
	var rect := root.get_visible_rect().grow(-32.0)
	for ring_index in [0, 1]:
		var ring: Node3D = game.world.rings[ring_index].node
		_check(rect.has_point(game.camera.unproject_position(ring.position)), "Rift starting ring must be visible in the portrait frame")
	game.primary_action()
	_tick(39)
	await _shot("rift-rope")
	game.start_course(3)
	await _shot("cave")
	game.start_course(5)
	await _shot("summit")
	game.ui.show_page("trails")
	await _shot("trails")

func _shot(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("CLIMB_CAPTURES").path_join(label + ".png")
	_check(root.get_texture().get_image().save_png(path) == OK, "Capture should save to " + path)

extends CanvasLayer

const Course := preload("res://climb_world.gd")
const Store := preload("res://climb_save.gd")
const INK := Color("263a33")
const MOSS := Color("416850")
const CREAM := Color("f9efdc")
const PAPER := Color("e9ddc4")
const WHEAT := Color("efc77a")
const SCARF_NAMES := ["Rowan", "River", "Heather", "Marigold"]

var game: Node
var page := "home"
var root: Control
var safe: MarginContainer
var frame: Control
var screen: Control
var hud: Control
var course_label: Label
var token_label: Label
var step_bar: ProgressBar
var hint: Label
var primary: Button
var switch: Button
var help_button: Button
var actions: HBoxContainer
var mirrored := false
var results_stars := 0
var results_tokens := 0

func setup(owner_node: Node) -> void:
	game = owner_node
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	safe = MarginContainer.new()
	root.add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame = Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(frame)
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	get_viewport().size_changed.connect(_update_safe_area)
	_update_safe_area()

func _theme() -> Theme:
	var style := Theme.new()
	style.default_font_size = 20
	style.set_color("font_color", "Label", CREAM)
	style.set_color("font_color", "Button", INK)
	style.set_color("font_hover_color", "Button", INK)
	style.set_color("font_pressed_color", "Button", INK)
	style.set_color("font_focus_color", "Button", INK)
	style.set_color("font_disabled_color", "Button", Color("5f675c"))
	style.set_color("font_outline_color", "Label", Color("15261f"))
	style.set_constant("separation", "VBoxContainer", 11)
	style.set_constant("separation", "HBoxContainer", 10)
	style.set_stylebox("normal", "Button", _box(PAPER, 15, 10, 6, Color("aa9f84")))
	style.set_stylebox("hover", "Button", _box(CREAM, 15, 10, 6, Color("aa9f84")))
	style.set_stylebox("pressed", "Button", _box(WHEAT, 15, 10, 6, Color("aa8752")))
	style.set_stylebox("disabled", "Button", _box(Color("b8b8a4"), 15, 10, 6))
	var focus := _box(Color.TRANSPARENT, 15, 0, 0, WHEAT)
	focus.set_border_width_all(3)
	style.set_stylebox("focus", "Button", focus)
	style.set_stylebox("background", "ProgressBar", _box(Color("597565"), 6, 0, 0))
	style.set_stylebox("fill", "ProgressBar", _box(WHEAT, 6, 0, 0))
	return style

func _box(color: Color, radius: int, horizontal: int, vertical: int, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(1 if edge.a > 0.0 else 0)
	box.set_corner_radius_all(radius)
	box.content_margin_left = horizontal
	box.content_margin_right = horizontal
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	return box

func _update_safe_area() -> void:
	var padding := Vector4(16, 16, 16, 16)
	if OS.has_feature("mobile"):
		var raw := Rect2(DisplayServer.get_display_safe_area())
		var window := DisplayServer.window_get_size()
		var viewport := get_viewport().get_visible_rect().size
		if raw.has_area() and window.x > 0 and window.y > 0:
			var scale := viewport / Vector2(window)
			padding += Vector4(maxf(0, raw.position.x) * scale.x, maxf(0, raw.position.y) * scale.y,
				maxf(0, window.x - raw.end.x) * scale.x, maxf(0, window.y - raw.end.y) * scale.y)
	safe.add_theme_constant_override("margin_left", int(padding.x))
	safe.add_theme_constant_override("margin_top", int(padding.y))
	safe.add_theme_constant_override("margin_right", int(padding.z))
	safe.add_theme_constant_override("margin_bottom", int(padding.w))

func _label(value: String, font_size: int, color := CREAM, centered := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(value: String, action: Callable, accent := false) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if accent:
		button.add_theme_stylebox_override("normal", _box(WHEAT, 15, 12, 6, Color("bd995a")))
		button.add_theme_stylebox_override("hover", _box(Color("ffe0a4"), 15, 12, 6, Color("bd995a")))
		button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(func():
		game.audio.effect("click")
		action.call()
	)
	return button

func _build_hud() -> void:
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var notebook := PanelContainer.new()
	notebook.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notebook.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notebook.add_theme_stylebox_override("panel", _box(Color("283f37f2"), 17, 16, 10))
	top.add_child(notebook)
	var top_text := VBoxContainer.new()
	top_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_text.add_theme_constant_override("separation", 5)
	notebook.add_child(top_text)
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_text.add_child(top_row)
	course_label = _label("", 20)
	course_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(course_label)
	token_label = _label("", 19, WHEAT)
	top_row.add_child(token_label)
	step_bar = ProgressBar.new()
	step_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	step_bar.show_percentage = false
	step_bar.custom_minimum_size.y = 10
	top_text.add_child(step_bar)
	var pause := _button("Ⅱ", func(): game.toggle_pause())
	pause.custom_minimum_size = Vector2(61, 60)
	pause.size_flags_horizontal = Control.SIZE_SHRINK_END
	pause.add_theme_font_size_override("font_size", 27)
	pause.tooltip_text = "Pause"
	top.add_child(pause)
	var bottom := VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var hint_center := CenterContainer.new()
	hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(hint_center)
	var hint_card := PanelContainer.new()
	hint_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_card.add_theme_stylebox_override("panel", _box(Color("283f37ef"), 12, 16, 6))
	hint_center.add_child(hint_card)
	hint = _label("", 19, CREAM, true)
	hint_card.add_child(hint)
	actions = HBoxContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(actions)
	help_button = _button("Help", func(): game.help())
	help_button.custom_minimum_size.x = 88
	help_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	actions.add_child(help_button)
	switch = _button("Other Ring", func(): game.switch_ring())
	switch.custom_minimum_size.x = 130
	switch.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	actions.add_child(switch)
	primary = _button("Hook", func(): game.primary_action(), true)
	primary.custom_minimum_size.y = 75
	actions.add_child(primary)

func update_hud(title: String, step: int, total: int, tokens: int, instruction: String, action: String,
		can_switch: bool, can_act: bool, left_handed: bool, can_glide: bool) -> void:
	course_label.text = "%s  %d/%d" % [title, step, total]
	token_label.text = "● %d" % tokens
	step_bar.max_value = total
	step_bar.value = step
	hint.text = instruction
	primary.text = action
	primary.disabled = not can_act
	help_button.text = "Glider" if can_glide else "Help"
	help_button.disabled = not can_act
	switch.disabled = not can_switch
	if mirrored != left_handed:
		mirrored = left_handed
		actions.move_child(primary, 0 if mirrored else 2)
		actions.move_child(help_button, 2 if mirrored else 0)

func show_results(stars: int, earned: int) -> void:
	results_stars = stars
	results_tokens = earned
	show_page("results")

func show_page(next_page: String) -> void:
	page = next_page
	hud.visible = page.is_empty()
	if is_instance_valid(screen):
		frame.remove_child(screen)
		screen.queue_free()
		screen = null
	if page.is_empty():
		return
	screen = Control.new()
	frame.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	screen.add_child(card)
	card.add_theme_stylebox_override("panel", _box(Color("283f37fa"), 23, 22, 20, Color("75917a")))
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var content := VBoxContainer.new()
	card.add_child(content)
	match page:
		"home": _home(content)
		"trails": _trails(content)
		"settings": _settings(content)
		"rewards": _rewards(content)
		"pause": _pause(content)
		"restart": _restart(content)
		"results": _results(content)

func _heading(content: VBoxContainer, value: String, detail := "") -> void:
	content.add_child(_label(value, 37, CREAM, true))
	if not detail.is_empty():
		var note := _label(detail, 19, PAPER, true)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(note)

func _home(content: VBoxContainer) -> void:
	_heading(content, "Last Chance", "A little climber. A big adventure.")
	var action := "Play" if game.save.checkpoint == 0 else "Continue"
	var play := _button(action, func(): game.play_saved(), true)
	content.add_child(play)
	var row := HBoxContainer.new()
	content.add_child(row)
	row.add_child(_button("Trails", func(): show_page("trails")))
	row.add_child(_button("Rewards", func(): show_page("rewards")))
	var bottom := HBoxContainer.new()
	content.add_child(bottom)
	bottom.add_child(_button("How to Play", func(): game.start_course(0, 0, true)))
	bottom.add_child(_button("Settings", func(): show_page("settings")))
	play.grab_focus()

func _trails(content: VBoxContainer) -> void:
	_heading(content, "Pick a Trail")
	for i in range(Course.COURSES.size()):
		var name: String = Course.COURSES[i][0]
		var stars: int = game.save.best_stars[i]
		var locked: bool = i > game.save.unlocked_course
		var button := _button(("%s   ·   Locked" % name) if locked else ("%s   %s" % [name, "★".repeat(stars)]), func():
			game.start_course(i, game.save.checkpoint if i == game.save.active_course else 0)
		)
		button.disabled = locked
		button.tooltip_text = Course.COURSES[i][1]
		content.add_child(button)
	content.add_child(_button("Back", func(): show_page("home")))

func _settings(content: VBoxContainer) -> void:
	_heading(content, "Settings")
	var options := [["Sound", "sound"], ["Music", "music"], ["Easy Steering", "easy"],
		["Low Graphics", "low"], ["Reduced Motion", "reduced_motion"], ["Left-Handed", "left_handed"]]
	for item in options:
		var key: String = item[1]
		var label: String = item[0]
		var toggle := _button("%s   %s" % [label, "On" if game.save.settings[key] else "Off"], func():
			game.toggle_setting(key)
			show_page("settings")
		)
		content.add_child(toggle)
	content.add_child(_button("Back", func(): show_page("pause" if game.paused else "home")))

func _rewards(content: VBoxContainer) -> void:
	_heading(content, "Scarf Shop", "Tokens  ● %d" % game.save.tokens)
	for i in range(SCARF_NAMES.size()):
		var owned: bool = i in game.save.scarves
		var equipped: bool = i == game.save.equipped
		var badge := "Wearing" if equipped else ("Wear" if owned else "%d tokens" % Store.SCARF_PRICES[i])
		var row := HBoxContainer.new()
		content.add_child(row)
		var sample := ColorRect.new()
		sample.color = Store.SCARF_COLORS[i]
		sample.custom_minimum_size = Vector2(34, 28)
		sample.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sample)
		var button := _button("%s   ·   %s" % [SCARF_NAMES[i], badge], func():
			game.equip_scarf(i)
			show_page("rewards")
		)
		button.disabled = equipped or (not owned and game.save.tokens < Store.SCARF_PRICES[i])
		row.add_child(button)
	var gear := _label("Glider ready" if game.save.best_stars[2] > 0 else "Finish Twin Rock Rift to earn a glider", 18, PAPER, true)
	content.add_child(gear)
	content.add_child(_button("Back", func(): show_page("home")))

func _pause(content: VBoxContainer) -> void:
	_heading(content, "Taking a Breather")
	content.add_child(_button("Resume", func(): game.toggle_pause(), true))
	content.add_child(_button("Settings", func(): show_page("settings")))
	var row := HBoxContainer.new()
	content.add_child(row)
	row.add_child(_button("Restart", func(): show_page("restart")))
	row.add_child(_button("Camp", func(): game.go_home()))

func _restart(content: VBoxContainer) -> void:
	_heading(content, "Start This Trail Again?", "You keep your stars and tokens.")
	content.add_child(_button("Start Again", func(): game.start_course(game.course, 0, game.tutorial_run), true))
	content.add_child(_button("Keep Playing", func(): show_page("pause")))

func _results(content: VBoxContainer) -> void:
	if game.tutorial_run:
		_heading(content, "Practice Complete!", "You're ready for the trails.")
		content.add_child(_button("Camp", func(): game.go_home(), true))
		return
	var final_trail: bool = game.course == Course.COURSES.size() - 1
	_heading(content, "You Reached the Summit!" if final_trail else "Trail Complete!", Course.COURSES[game.course][0])
	content.add_child(_label("★".repeat(results_stars) + "☆".repeat(3 - results_stars), 39, WHEAT, true))
	content.add_child(_label("+%d tokens" % results_tokens, 22, PAPER, true))
	if not final_trail:
		content.add_child(_button("Next Trail", func(): game.start_course(game.course + 1), true))
	var row := HBoxContainer.new()
	content.add_child(row)
	row.add_child(_button("Replay", func(): game.start_course(game.course)))
	row.add_child(_button("Camp", func(): game.go_home()))

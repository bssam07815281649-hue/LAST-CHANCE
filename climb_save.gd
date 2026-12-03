extends RefCounted

const COURSE_COUNT := 6
const SCARF_PRICES := [0, 8, 18, 34]
const SCARF_COLORS := [Color("b64d49"), Color("658a85"), Color("a079a5"), Color("c18743")]
const DEFAULT_SETTINGS := {
	"sound": true, "music": true, "easy": true,
	"low": true, "reduced_motion": false, "left_handed": false,
}

var path := "user://climb_adventure.cfg"
var legacy_path := "user://island_progress.cfg"
var unlocked_course := 0
var tokens := 0
var active_course := 0
var checkpoint := 0
var helped := false
var best_stars := PackedInt32Array([0, 0, 0, 0, 0, 0])
var collected := PackedStringArray()
var scarves := PackedInt32Array([0])
var equipped := 0
var settings := DEFAULT_SETTINGS.duplicate()

func read() -> void:
	var cfg := ConfigFile.new()
	for candidate in [path, path + ".bak"]:
		if cfg.load(candidate) == OK and cfg.get_value("save", "version", 0) == 1:
			_read_current(cfg)
			return
		cfg.clear()
	if cfg.load(legacy_path) == OK:
		unlocked_course = clampi(_number(cfg.get_value("progress", "stage", 1), 1) - 1, 0, COURSE_COUNT - 1)
		active_course = unlocked_course
		tokens = clampi(_number(cfg.get_value("progress", "coins", 0)), 0, 99999)

func _number(value: Variant, default_value := 0) -> int:
	return value if value is int else default_value

func _read_current(cfg: ConfigFile) -> void:
	unlocked_course = clampi(_number(cfg.get_value("progress", "unlocked", 0)), 0, COURSE_COUNT - 1)
	tokens = clampi(_number(cfg.get_value("progress", "tokens", 0)), 0, 99999)
	active_course = clampi(_number(cfg.get_value("run", "course", 0)), 0, unlocked_course)
	checkpoint = clampi(_number(cfg.get_value("run", "checkpoint", 0)), 0, 7)
	helped = cfg.get_value("run", "helped", false) == true
	var records: Variant = cfg.get_value("progress", "stars", [])
	if records is PackedInt32Array:
		for i in range(mini(records.size(), COURSE_COUNT)):
			best_stars[i] = clampi(records[i], 0, 3)
	var saved_tokens: Variant = cfg.get_value("progress", "collected", [])
	if saved_tokens is PackedStringArray:
		for course in range(COURSE_COUNT):
			for step in range(1, 9):
				var id := "%d/%d" % [course, step]
				if id in saved_tokens:
					collected.append(id)
	var saved_scarves: Variant = cfg.get_value("progress", "scarves", [])
	if saved_scarves is PackedInt32Array:
		for i in range(1, SCARF_PRICES.size()):
			if i in saved_scarves:
				scarves.append(i)
	equipped = _number(cfg.get_value("progress", "equipped", 0))
	if equipped not in scarves:
		equipped = 0
	for key in settings:
		var value: Variant = cfg.get_value("settings", key, settings[key])
		if value is bool:
			settings[key] = value

func write() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("save", "version", 1)
	cfg.set_value("progress", "unlocked", unlocked_course)
	cfg.set_value("progress", "tokens", tokens)
	cfg.set_value("progress", "stars", best_stars)
	cfg.set_value("progress", "collected", collected)
	cfg.set_value("progress", "scarves", scarves)
	cfg.set_value("progress", "equipped", equipped)
	cfg.set_value("run", "course", active_course)
	cfg.set_value("run", "checkpoint", checkpoint)
	cfg.set_value("run", "helped", helped)
	for key in settings:
		cfg.set_value("settings", key, settings[key])
	var temp := path + ".tmp"
	var result := cfg.save(temp)
	if result != OK:
		return result
	# The previous valid save remains usable if the replacement is interrupted.
	var previous := ConfigFile.new()
	if previous.load(path) == OK and previous.get_value("save", "version", 0) == 1:
		var backup_temp := path + ".bak.tmp"
		result = previous.save(backup_temp)
		if result != OK:
			return result
		result = DirAccess.rename_absolute(backup_temp, path + ".bak")
		if result != OK:
			return result
	return DirAccess.rename_absolute(temp, path)

func collect(course: int, step: int) -> bool:
	var id := "%d/%d" % [course, step]
	if id in collected:
		return false
	collected.append(id)
	tokens += 1
	return true

func complete(course: int, stars: int) -> int:
	var bonus := (stars - best_stars[course]) * 3
	if bonus > 0:
		best_stars[course] = stars
		tokens += bonus
	unlocked_course = maxi(unlocked_course, mini(course + 1, COURSE_COUNT - 1))
	active_course = mini(course + 1, COURSE_COUNT - 1)
	checkpoint = 0
	helped = false
	return maxi(0, bonus)

func equip_scarf(id: int) -> bool:
	if id < 0 or id >= SCARF_PRICES.size():
		return false
	if id not in scarves:
		var price: int = SCARF_PRICES[id]
		if tokens < price:
			return false
		tokens -= price
		scarves.append(id)
	equipped = id
	return true

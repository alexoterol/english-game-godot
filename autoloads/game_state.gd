extends Node
## Autoload singleton. The calendar (days left until the university exam),
## story flags, the conditions that decide which dialogue is available, and
## saving / loading.

signal day_changed(day: int)
signal deadline_reached(words_known: int, words_needed: int)

const SAVE_VERSION := 1
const DEADLINE_DAY := 30
## Raise it as the story adds vocabulary; test_content checks it is reachable.
const WORDS_NEEDED := 25

var save_path := "user://save.json"
var day: int = 1
var flags: Dictionary = {} # String -> true

func _ready() -> void:
	EnergyManager.slept.connect(func(_words: Array[WordNode]) -> void: _next_day())

func _next_day() -> void:
	day += 1
	day_changed.emit(day)
	save_game()
	if day > DEADLINE_DAY:
		deadline_reached.emit(LexiconManager.get_learned_count(), WORDS_NEEDED)

func has_flag(flag: String) -> bool:
	return flags.has(flag)

func set_flag(flag: String) -> void:
	flags[flag] = true

## Applies what a dialogue line or choice triggers.
func apply_effects(effects: Dictionary) -> void:
	if effects.has("set_flag"):
		set_flag(effects.set_flag)
	if effects.has("start_quest"):
		QuestManager.start(effects.start_quest)

## Every key present must hold. An empty condition is always true.
func check(condition: Dictionary) -> bool:
	for key: String in condition:
		var value: Variant = condition[key]
		var holds := false
		match key:
			"flag": holds = has_flag(value)
			"not_flag": holds = not has_flag(value)
			"day_min": holds = day >= value
			"knows": holds = (value as Array).all(LexiconManager.is_learned)
			"words_min": holds = LexiconManager.get_learned_count() >= value
			"quest_active": holds = QuestManager.active.has(value)
			"quest_wants_talk": holds = QuestManager.is_waiting_for("talk", value)
			"quest_done": holds = QuestManager.done.has(value)
			_: push_error("GameState: unknown condition '%s'" % key)
		if not holds:
			return false
	return true

## First dialogue in an NPC's list whose condition holds right now.
## Entries with "once" are skipped after they have been played.
func pick_dialogue(entries: Array) -> String:
	for entry: Dictionary in entries:
		if entry.get("once", false) and has_flag("seen_" + entry.dialogue):
			continue
		if check(entry.get("if", {})):
			return entry.dialogue
	return ""

func new_game() -> void:
	day = 1
	flags.clear()
	LexiconManager.reset_progress()
	QuestManager.reset_progress()
	EnergyManager.set_energy(EnergyManager.max_energy)

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func save_game() -> bool:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("GameState: cannot write %s" % save_path)
		return false
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION, "day": day, "flags": flags,
		"energy": EnergyManager.current_energy,
		"lexicon": LexiconManager.to_dict(), "quests": QuestManager.to_dict(),
	}))
	return true

func load_game() -> bool:
	if not has_save():
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or int(data.get("version", 0)) != SAVE_VERSION:
		push_error("GameState: unreadable save file")
		return false
	day = int(data.day)
	flags = data.flags
	LexiconManager.from_dict(data.lexicon)
	QuestManager.from_dict(data.quests)
	EnergyManager.set_energy(int(data.energy))
	return true

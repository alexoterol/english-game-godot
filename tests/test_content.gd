extends TestCase
## Validates everything written in data/. Run it after editing the story: it
## finds English words missing from the lexicon, broken jumps and dead ends.

const DIALOGUES := "res://data/dialogues/"

var _words_used := {} # word id -> true, for every word the player can meet

func _ready() -> void:
	for id: String in LexiconManager.words:
		for other: String in LexiconManager.get_word(id).connections:
			check(LexiconManager.get_word(other) != null, "lexicon: '%s' connects to unknown '%s'" % [id, other])
	for file in DirAccess.get_files_at(DIALOGUES):
		_check_lines(file, _read(DIALOGUES + file))
	var objects: Dictionary = _read("res://data/objects.json")
	for id: String in objects:
		_check_lines("object " + id, objects[id])
	var npcs: Dictionary = _read("res://data/npcs.json")
	for npc: String in npcs:
		for entry: Dictionary in npcs[npc]:
			_check_dialogue_exists(npc, entry.dialogue)
	for quest: Dictionary in QuestManager.quests.values():
		for step: Dictionary in quest.steps:
			match step.type:
				"talk": _check_dialogue_exists(quest.id, step.target)
				"learn": check(LexiconManager.get_word(step.target) != null, "quest %s: unknown word '%s'" % [quest.id, step.target])
				"examine": check(objects.has(step.target), "quest %s: unknown object '%s'" % [quest.id, step.target])
				_: check(false, "quest %s: unknown step type '%s'" % [quest.id, step.type])
		for word: String in quest.get("rewards", {}).get("familiarity", {}):
			check(LexiconManager.get_word(word) != null, "quest %s: rewards unknown word '%s'" % [quest.id, word])
	check(_words_used.size() >= GameState.WORDS_NEEDED,
		"the exam needs %d words but the story only uses %d" % [GameState.WORDS_NEEDED, _words_used.size()])
	var font: Font = load("res://ui/theme.tres").default_font
	for glyph in WordCipher.GLYPHS + WordCipher.GLYPHS.to_upper() + "áéíóúñü¿¡«»·•»%0123456789":
		check(font.has_char(glyph.unicode_at(0)), "the font can't draw '%s'" % glyph)
	finish()

func _read(path: String) -> Variant:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data != null, "%s is not valid JSON" % path)
	return data

func _check_dialogue_exists(where: String, id: String) -> void:
	check(FileAccess.file_exists(DIALOGUES + id + ".json"), "%s: no dialogue '%s'" % [where, id])

func _check_lines(where: String, lines: Array) -> void:
	var ids := lines.map(func(l: Dictionary) -> String: return l.get("id", ""))
	for line: Dictionary in lines:
		_check_entry(where, line, ids)
		for word: String in line.get("teach", []):
			check(LexiconManager.get_word(word) != null, "%s: teaches unknown word '%s'" % [where, word])
		var choices: Array = line.get("choices", [])
		for choice: Dictionary in choices:
			_check_entry(where, choice, ids)
		check(choices.is_empty() or choices.any(func(c: Dictionary) -> bool: return c.get("lang", "en") == "es"),
			"%s: '%s' needs one Spanish reply, or the player can get stuck" % [where, line.text])

func _check_entry(where: String, entry: Dictionary, ids: Array) -> void:
	for token in DialogueParser.parse(entry.text, entry.get("lang", "en")).tokens:
		check(token.kind != DialogueLine.Kind.MISSING, "%s: '%s' is not in the lexicon" % [where, token.text])
		if token.kind == DialogueLine.Kind.WORD:
			_words_used[token.word_id] = true
	var next: String = entry.get("next", "")
	check(next in ["", "end"] or ids.has(next), "%s: jumps to missing line '%s'" % [where, next])
	var quest: String = entry.get("effects", {}).get("start_quest", "")
	check(quest == "" or QuestManager.quests.has(quest), "%s: starts unknown quest '%s'" % [where, quest])

extends Node
## Autoload singleton. Owns the vocabulary graph (WordNode) and what the player
## knows about it (WordKnowledge): exposure, deduction, learning and nightly
## sleep consolidation. Knows nothing about energy accounting — EnergyManager
## decides whether a cost can be paid.

signal word_learned(word: WordNode, mode: WordNode.LearnMode)
signal word_deduced(word: WordNode)

const LEXICON_PATH := "res://data/lexicon/starter_lexicon.json"
## Learning a word makes its neighbours in the graph feel familiar.
const PRIMING := 15.0
## A completely familiar word costs this fraction less to learn.
const FAMILIARITY_DISCOUNT := 0.5

var words: Dictionary = {}     # id: String -> WordNode
var knowledge: Dictionary = {} # id: String -> WordKnowledge
var _form_index: Dictionary = {} # lowercase spelling -> Array[String] of ids

func _ready() -> void:
	load_lexicon(LEXICON_PATH)

func load_lexicon(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("LexiconManager: cannot open %s" % path)
		return
	var entries: Variant = JSON.parse_string(file.get_as_text())
	if not entries is Array:
		push_error("LexiconManager: %s is not a JSON array" % path)
		return
	for entry: Dictionary in entries:
		var word := WordNode.new()
		word.id = entry.id
		word.en = entry.en
		word.es = entry.es
		word.base_cost = int(entry.cost)
		word.connections.assign(entry.get("connections", []))
		word.is_function_word = entry.get("function", false)
		word.starts_learned = entry.get("learned", false)
		word.forms.append(normalize(word.en))
		for form: String in entry.get("forms", []):
			word.forms.append(normalize(form))
		words[word.id] = word
		for form in word.forms:
			var ids: Array = _form_index.get_or_add(form, [])
			ids.append(word.id)
	reset_progress()

func reset_progress() -> void:
	knowledge.clear()
	for id: String in words:
		var k := WordKnowledge.new(id)
		k.is_learned = words[id].starts_learned
		knowledge[id] = k

static func normalize(text: String) -> String:
	return text.to_lower().replace("’", "'")

func get_word(id: String) -> WordNode:
	return words.get(id)

func get_knowledge(id: String) -> WordKnowledge:
	return knowledge.get(id)

## Default meaning of a spelling: the first one listed in the lexicon. Other
## meanings must be tagged in the dialogue with [w=id].
func find_by_form(text: String) -> WordNode:
	var ids: Array = _form_index.get(normalize(text), [])
	return null if ids.is_empty() else words[ids[0]]

func is_learned(id: String) -> bool:
	var k := get_knowledge(id)
	return k != null and k.is_learned

## True when the player can read this spelling through *any* meaning, even if
## not the one intended here.
func can_read_form(text: String) -> bool:
	return _form_index.get(normalize(text), []).any(is_learned)

func get_learned_count() -> int:
	return words.keys().filter(is_learned).size()

func get_learning_cost(id: String, mode: WordNode.LearnMode) -> int:
	var word := get_word(id)
	if word == null:
		return 0
	var discount := FAMILIARITY_DISCOUNT * get_knowledge(id).familiarity / WordKnowledge.FAMILIARITY_TO_LEARN
	return int(ceil(word.get_learning_cost(mode) * (1.0 - discount)))

## Marks a word learned. Caller (DialogueBox, EnergyManager, ...) is
## responsible for spending the energy first — this never fails on cost.
func mark_learned(id: String, mode: WordNode.LearnMode) -> bool:
	var k := get_knowledge(id)
	if k == null or k.is_learned:
		return false
	k.is_learned = true
	k.is_deduced = false
	k.learned_mode = mode
	k.learned_day = GameState.day
	for neighbour in get_word(id).connections:
		if not is_learned(neighbour):
			get_knowledge(neighbour).add_familiarity(PRIMING)
	word_learned.emit(get_word(id), mode)
	return true

## The player met a word in a sentence they understood by `comprehension`
## (0..1). Enough different contexts teach it with no energy spent.
func record_exposure(id: String, context_id: String, raw_text: String, comprehension: float) -> void:
	var k := get_knowledge(id)
	if k == null:
		return
	var gain := k.add_exposure(context_id, raw_text, comprehension, GameState.day)
	if gain > 0.0 and k.familiarity >= WordKnowledge.FAMILIARITY_TO_LEARN:
		mark_learned(id, WordNode.LearnMode.EXPOSURE)

## A cognitive power was used on this word. It stays encrypted for the rest of
## the conversation and becomes readable in later ones.
func deduce(id: String) -> bool:
	var k := get_knowledge(id)
	if k == null or k.is_learned or k.is_deduced:
		return false
	k.is_deduced = true
	word_deduced.emit(get_word(id))
	return true

## The word's id plus wrong ones, shuffled, for the player to pick a meaning.
## Prefers traps worth thinking about: another meaning of the same spelling,
## then related words, and avoids ones the player can already rule out.
func get_meaning_options(id: String, count: int = 3) -> Array[String]:
	var word := get_word(id)
	var ranked: Array = words.keys().filter(func(other: String) -> bool:
		return words[other].is_function_word == word.is_function_word)
	ranked.shuffle()
	var score := func(other: String) -> int:
		if words[other].forms.has(word.forms[0]):
			return 4
		return (2 if not is_learned(other) else 0) + int(word.connections.has(other))
	ranked.sort_custom(func(a: String, b: String) -> bool: return score.call(a) > score.call(b))
	var options: Array[String] = [id]
	for other: String in ranked:
		if options.size() < count and options.all(func(o: String) -> bool: return words[o].es != words[other].es):
			options.append(other)
	options.shuffle()
	return options

## Turns pending deductions into learned words. Called when a dialogue ends.
func settle_deductions() -> void:
	for id: String in knowledge:
		if knowledge[id].is_deduced:
			mark_learned(id, WordNode.LearnMode.INFERENCE)

## Consolidación nocturna: de entre las palabras conectadas a las ya
## aprendidas *y que el jugador ya se encontró alguna vez*, aprende tantas como
## la energía sobrante permita, en orden aleatorio. Devuelve las palabras
## nuevas de esa noche.
func process_sleep_learning(available_energy: int) -> Array[WordNode]:
	var candidate_ids: Array[String] = []
	for id: String in words:
		if not is_learned(id):
			continue
		for conn_id: String in words[id].connections:
			if is_learned(conn_id) or candidate_ids.has(conn_id):
				continue
			if get_knowledge(conn_id).was_encountered():
				candidate_ids.append(conn_id)

	candidate_ids.shuffle()

	var learned_tonight: Array[WordNode] = []
	for cand_id in candidate_ids:
		var cost := get_learning_cost(cand_id, WordNode.LearnMode.SLEEP)
		if available_energy < cost:
			continue
		available_energy -= cost
		mark_learned(cand_id, WordNode.LearnMode.SLEEP)
		learned_tonight.append(get_word(cand_id))
	return learned_tonight

func to_dict() -> Dictionary:
	var data := {}
	for id: String in knowledge:
		data[id] = knowledge[id].to_dict()
	return data

## Words added to the lexicon after the save was made keep their defaults.
func from_dict(data: Dictionary) -> void:
	reset_progress()
	for id: String in data:
		if words.has(id):
			knowledge[id] = WordKnowledge.from_dict(id, data[id])

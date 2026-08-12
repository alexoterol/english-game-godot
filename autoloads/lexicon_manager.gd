extends Node
## Autoload singleton. Owns the vocabulary graph: word data, learned state,
## cost lookups, and nightly sleep consolidation. Knows nothing about energy
## accounting — EnergyManager decides whether a cost can be paid.

signal word_learned(word: WordNode, mode: WordNode.LearnMode)

var words: Dictionary = {} # id: String -> WordNode

func _ready() -> void:
	load_lexicon("res://data/lexicon/starter_lexicon.json")

func load_lexicon(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("LexiconManager: cannot open %s" % path)
		return
	var entries: Array = JSON.parse_string(file.get_as_text())
	for entry: Dictionary in entries:
		var word := WordNode.new()
		word.id = entry.id
		word.en = entry.en
		word.es = entry.es
		word.base_cost = entry.cost
		word.connections.assign(entry.get("connections", []))
		word.is_learned = entry.get("learned", false)
		words[word.id] = word

func get_word(id: String) -> WordNode:
	return words.get(id)

func is_learned(id: String) -> bool:
	var word := get_word(id)
	return word != null and word.is_learned

func get_learning_cost(id: String, mode: WordNode.LearnMode) -> int:
	var word := get_word(id)
	return word.get_learning_cost(mode) if word else 0

## Marks a word learned. Caller (DialogueBox, EnergyManager, ...) is
## responsible for spending the energy first — this never fails on cost.
func mark_learned(id: String, mode: WordNode.LearnMode) -> bool:
	var word := get_word(id)
	if word == null or word.is_learned:
		return false
	word.is_learned = true
	word_learned.emit(word, mode)
	return true

## Consolidación nocturna: de entre las palabras conectadas a las ya
## aprendidas, aprende tantas como la energía sobrante permita, en orden
## aleatorio. Devuelve las palabras nuevas de esa noche.
func process_sleep_learning(available_energy: int) -> Array[WordNode]:
	var candidate_ids: Array[String] = []
	for id in words:
		var word: WordNode = words[id]
		if not word.is_learned:
			continue
		for conn_id in word.connections:
			var conn := get_word(conn_id)
			if conn and not conn.is_learned and not candidate_ids.has(conn_id):
				candidate_ids.append(conn_id)

	candidate_ids.shuffle()

	var learned_tonight: Array[WordNode] = []
	for cand_id in candidate_ids:
		var candidate := get_word(cand_id)
		var cost := candidate.get_learning_cost(WordNode.LearnMode.SLEEP)
		if available_energy < cost:
			continue
		available_energy -= cost
		mark_learned(cand_id, WordNode.LearnMode.SLEEP)
		learned_tonight.append(candidate)
	return learned_tonight

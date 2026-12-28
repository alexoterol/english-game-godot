extends TestCase
## Knowledge model: costs, encryption, comprehension, exposure and sleep.

func _ready() -> void:
	GameState.save_path = "user://test_lexicon.json"
	for test: Callable in [_costs, _cipher, _comprehension, _senses, _exposure, _deduction, _meanings, _sleep]:
		GameState.new_game()
		test.call()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
	finish()

func _costs() -> void:
	var w := WordNode.new()
	w.base_cost = 10
	var direct := w.get_learning_cost(WordNode.LearnMode.DIRECT)
	var inference := w.get_learning_cost(WordNode.LearnMode.INFERENCE)
	check(direct < inference and inference < w.get_learning_cost(WordNode.LearnMode.SLEEP), "cost tiers must be ordered")
	var before := LexiconManager.get_learning_cost("tired", WordNode.LearnMode.INFERENCE)
	LexiconManager.get_knowledge("tired").add_familiarity(80.0)
	check(LexiconManager.get_learning_cost("tired", WordNode.LearnMode.INFERENCE) < before, "familiar words must be cheaper")

func _cipher() -> void:
	var secret := WordCipher.encrypt("table", "table")
	check(secret == WordCipher.encrypt("table", "table"), "a word must always look the same")
	check(secret.length() == 5 and secret != "table", "encryption keeps the length")
	for letter in "table":
		check(not secret.contains(letter), "no letter may leak at familiarity 0")
	var shown := 0
	for i in 11:
		var text := WordCipher.encrypt("morning", "morning", i / 10.0)
		var visible := 0
		for j in 7:
			visible += int(text[j] == "morning"[j])
		check(visible >= shown, "letters must never hide again")
		shown = visible
	check(shown > 0 and shown < 7, "a familiar word is only partly readable")

func _comprehension() -> void:
	var line := DialogueParser.parse("The cup is here. Good morning!")
	check(line.get_comprehension(0) == 0.0, "nothing is understood at first")
	for id: String in ["the", "cup", "is"]:
		LexiconManager.mark_learned(id, WordNode.LearnMode.DIRECT)
	check(is_equal_approx(line.get_comprehension(0), 2.0 / 3.0), "function words weigh half")
	check(line.can_deduce("here"), "above 60% the missing word is deducible")
	check(not line.can_deduce("morning"), "each sentence is measured on its own")
	var mixed := DialogueParser.parse("La nota de la mesa dice: [w=table]table[/w].", "es")
	check(mixed.can_deduce("table"), "Spanish counts as understood context")
	var nested := DialogueParser.parse("[en]cup [es]taza[/es] cup[/en] taza", "es")
	check(nested.get_word_ids() == (["cup"] as Array[String]), "language tags must nest")

func _senses() -> void:
	LexiconManager.mark_learned("welcome", WordNode.LearnMode.DIRECT)
	var line := DialogueParser.parse("You are [w=welcome_reply]welcome[/w]!")
	check(DialogueParser.to_plain(line).contains("welcome"), "a known spelling stays readable")
	check(DialogueParser.render(line).contains(DialogueParser.COLOR_OTHER_SENSE), "but is marked as another meaning")
	check(not line.is_fully_understood(), "and is not understood")

func _exposure() -> void:
	var k := LexiconManager.get_knowledge("glass")
	LexiconManager.record_exposure("glass", "a", "", 0.0)
	check(k.familiarity == 0.0 and k.was_encountered(), "noise teaches nothing, but it was met")
	LexiconManager.record_exposure("glass", "b", "", 1.0)
	var once := k.familiarity
	LexiconManager.record_exposure("glass", "b", "", 1.0)
	check(k.familiarity == once, "repeating a sentence the same day teaches nothing")
	GameState.day = 2
	LexiconManager.record_exposure("glass", "b", "", 1.0)
	check(k.familiarity > once and k.familiarity < once * 2.0, "another day it teaches a little")
	for context: String in ["c", "d", "e"]:
		LexiconManager.record_exposure("glass", context, "", 1.0)
	check(k.is_learned and k.learned_mode == WordNode.LearnMode.EXPOSURE, "enough contexts teach the word")

func _deduction() -> void:
	check(LexiconManager.deduce("table"), "table can be deduced")
	check(not LexiconManager.deduce("table"), "but only once")
	check(not LexiconManager.is_learned("table"), "it is not readable yet")
	LexiconManager.settle_deductions()
	check(LexiconManager.is_learned("table"), "it is after the dialogue")

func _meanings() -> void:
	LexiconManager.mark_learned("welcome", WordNode.LearnMode.DIRECT)
	check(LexiconManager.get_meaning_options("welcome_reply").has("welcome"), "the other meaning is always offered as a trap")
	for id: String in LexiconManager.words:
		var options := LexiconManager.get_meaning_options(id)
		var meanings := {}
		for option in options:
			meanings[LexiconManager.get_word(option).es] = true
		check(options.has(id) and meanings.size() == 3, "'%s' needs three different meanings" % id)

func _sleep() -> void:
	LexiconManager.mark_learned("cup", WordNode.LearnMode.DIRECT)
	check(EnergyManager.go_to_sleep().is_empty(), "words never met can't be assimilated")
	LexiconManager.record_exposure("water", "a", "", 0.5)
	EnergyManager.set_energy(0)
	check(EnergyManager.go_to_sleep().is_empty(), "no energy left, nothing learned")
	check(EnergyManager.go_to_sleep().size() == 1, "a met, connected word is assimilated")
	check(EnergyManager.current_energy == EnergyManager.max_energy, "energy refills")
	check(GameState.day == 4, "each sleep is one day")

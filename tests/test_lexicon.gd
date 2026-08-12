extends Node
## Headless self-check. Run with:
##   godot --headless --path . --scene res://tests/test_lexicon.tscn
## (a plain --script target loads before autoloads exist, so this runs as
## a throwaway scene instead — that's the only way to see LexiconManager
## and EnergyManager already initialized.)
## Exercises cost tiers, dialogue masking, and sleep consolidation through
## the real autoload singletons.

func _ready() -> void:
	_test_cost_tiers()
	_test_learn_unmasks_dialogue()
	_test_sleep_consolidation()
	print("test_lexicon: all checks passed")
	get_tree().quit()

func _test_cost_tiers() -> void:
	var w := WordNode.new()
	w.base_cost = 10
	var direct := w.get_learning_cost(WordNode.LearnMode.DIRECT)
	var inference := w.get_learning_cost(WordNode.LearnMode.INFERENCE)
	var sleep := w.get_learning_cost(WordNode.LearnMode.SLEEP)
	assert(direct < inference and inference < sleep, "cost tiers must be strictly ordered")
	assert(sleep == 10, "sleep tier should charge full base cost")

func _test_learn_unmasks_dialogue() -> void:
	assert(not LexiconManager.is_learned("cup"), "cup should start unlearned")
	var masked := DialogueParser.to_bbcode("Pass me the [w=cup]cup[/w].")
	assert(masked.find("???") != -1, "unlearned word must render as ???")

	var cost := LexiconManager.get_learning_cost("cup", WordNode.LearnMode.DIRECT)
	assert(EnergyManager.try_spend(cost), "should afford a direct-teach word")
	assert(LexiconManager.mark_learned("cup", WordNode.LearnMode.DIRECT))

	var revealed := DialogueParser.to_bbcode("Pass me the [w=cup]cup[/w].")
	assert(revealed.find("???") == -1, "learned word must not stay masked")
	assert(revealed.find("[hint=") != -1, "learned word should expose a hint tooltip")

func _test_sleep_consolidation() -> void:
	var before := words_learned_count()
	EnergyManager.current_energy = 1000
	var learned := EnergyManager.go_to_sleep()
	assert(learned.size() > 0, "abundant energy should consolidate at least one connected word")
	assert(words_learned_count() > before, "sleep learning must actually mark words learned")
	assert(EnergyManager.current_energy == EnergyManager.max_energy, "energy should refill after sleep")

func words_learned_count() -> int:
	var count := 0
	for id in LexiconManager.words:
		if LexiconManager.words[id].is_learned:
			count += 1
	return count

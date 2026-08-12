extends Node
## Headless self-check. Run with:
##   godot --headless --path . --scene res://tests/test_dialogue_box.tscn
## Plays the full Roomie Day 1 script end to end and checks that direct
## teaching actually unlocks words and spends energy as designed.

const DialogueBoxScene := preload("res://ui/dialogue_box/dialogue_box.tscn")

func _ready() -> void:
	var box: Control = DialogueBoxScene.instantiate()
	add_child(box)

	var start_energy := EnergyManager.current_energy
	var taught_ids: Array[String] = []
	box.word_taught.connect(func(word: WordNode) -> void: taught_ids.append(word.id))

	var script_lines: Array = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/dialogues/roomie_day1.json")
	)
	box.load_dialogue("res://data/dialogues/roomie_day1.json")
	# Every line auto-teaches synchronously inside advance(); one extra call
	# past the last line pushes the box into its "finished" state.
	for i in script_lines.size():
		box.advance()

	for expected in ["cup", "thirsty", "water", "door", "open"]:
		assert(taught_ids.has(expected), "roomie_day1 should teach '%s'" % expected)
		assert(LexiconManager.is_learned(expected), "'%s' should be marked learned" % expected)

	assert(EnergyManager.current_energy < start_energy, "teaching words should have spent energy")

	print("test_dialogue_box: all checks passed")
	get_tree().quit()

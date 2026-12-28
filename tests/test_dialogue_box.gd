extends TestCase
## Plays day 1 and the first mission through the real house scene, then saves
## and loads.

func _ready() -> void:
	GameState.save_path = "user://test_dialogue_box.json"
	GameState.new_game()
	var house: Node = load("res://scenes/house/house.tscn").instantiate()
	add_child(house)
	var box: Control = house.dialogue_box

	check(box.visible, "day 1 starts by itself")
	check(not box.body_label.text.contains("Welcome"), "the first line must be encrypted")
	for i in 6:
		box.advance()
	box._on_meta_clicked("on")
	var full := EnergyManager.current_energy
	box.advance()
	check(box._quiz_word == "on", "continue can't skip a deduction")
	box.answer("in")
	check(not LexiconManager.get_knowledge("on").is_deduced and EnergyManager.current_energy < full, "a wrong guess costs energy and teaches nothing")
	box._on_meta_clicked("on")
	check(box._quiz_word == "", "one try per conversation")
	box._on_meta_clicked("table")
	full = EnergyManager.current_energy
	box._close_quiz()
	check(EnergyManager.current_energy == full and box.advance_button.visible, "backing out is free")
	box._on_meta_clicked("table")
	box.answer("table")
	check(LexiconManager.get_knowledge("table").is_deduced, "'table' is deducible in 'The cup is on the table'")
	var energy := EnergyManager.current_energy
	box._on_meta_clicked("table")
	check(EnergyManager.current_energy == energy, "a second click is free")
	box.advance()
	box.advance()
	check(box.is_waiting_for_choice(), "continue can't skip a reply")
	check(not box.choices_box.get_child(0).disabled, "'Thank you' was just taught")
	box.choose(0)
	check(box.body_label.text.contains("welcome"), "'welcome' is readable in its other meaning")
	for i in 6:
		box.advance()
	check(not box.visible and house.player.can_move, "the dialogue ended")
	check(LexiconManager.is_learned("table"), "the deduction settled")

	check(QuestManager.active.has("set_the_table"), "the mission started")
	house._talk_to("roomie")
	check(box._dialogue_id == "roomie_table_waiting", "Roomie can't end the mission before the note is read")
	box.advance()
	box.advance()
	house._on_interacted(house.get_node("Interactables/Table"))
	box.advance()
	check(QuestManager.get_current_step("set_the_table").type == "talk", "'table' was already known, so that step is skipped")
	house._talk_to("roomie")
	box.choose(0)
	box.advance()
	check(QuestManager.done.has("set_the_table"), "the mission completed")

	EnergyManager.go_to_sleep()
	var words := LexiconManager.get_learned_count()
	var lexicon := JSON.stringify(LexiconManager.to_dict())
	GameState.new_game()
	check(LexiconManager.get_learned_count() == 1, "a new game forgets everything but 'no'")
	check(GameState.load_game(), "the save loads")
	check(GameState.day == 2 and LexiconManager.get_learned_count() == words, "progress survives saving")
	check(JSON.parse_string(JSON.stringify(LexiconManager.to_dict())) == JSON.parse_string(lexicon), "so does the evidence")
	check(QuestManager.done.has("set_the_table"), "and missions")
	house.notebook.open()
	check(house.notebook.word_list.item_count > 10, "the notebook lists words")
	house.notebook._show_word("table")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.save_path))
	finish()

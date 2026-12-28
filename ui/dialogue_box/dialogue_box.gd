extends Control
## Dialogue runner: plays a list of lines through DialogueParser, so English
## unlocks live in front of the player, and offers replies.
##
## Line format (JSON), everything but "text" optional:
##   id       name to jump to from "next"
##   speaker, text
##   lang     "en" (default, encrypted) or "es"
##   teach    word ids the speaker explains directly
##   next     id of the following line, or "end" (default: the next in the list)
##   effects  { "start_quest": id, "set_flag": name }
##   choices  [ { text, lang, next, effects } ] — an English reply can only be
##            chosen once the player knows every word in it

signal finished(dialogue_id: String)
signal word_taught(word: WordNode)
signal word_deduced(word: WordNode)
signal word_misread(word: WordNode)
signal energy_denied(word_id: String, cost: int)

@onready var speaker_label: Label = %SpeakerLabel
@onready var comprehension_label: Label = %ComprehensionLabel
@onready var body_label: RichTextLabel = %BodyLabel
@onready var choices_box: VBoxContainer = %Choices
@onready var advance_button: Button = %AdvanceButton

var _dialogue_id: String = ""
var _lines: Array = []
var _index: int = -1
var _parsed: DialogueLine
var _quiz_word: String = "" ## word being deduced right now, or ""
var _missed: Array[String] = [] ## guessed wrong in this conversation

func _ready() -> void:
	body_label.meta_clicked.connect(_on_meta_clicked)
	advance_button.pressed.connect(advance)
	hide()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		advance()

func load_dialogue(path: String) -> void:
	var lines: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not lines is Array:
		push_error("DialogueBox: cannot read %s" % path)
		return
	play(path.get_file().get_basename(), lines)

func play(dialogue_id: String, lines: Array) -> void:
	_dialogue_id = dialogue_id
	_lines = lines
	_missed.clear()
	_show_line(0)

func is_waiting_for_choice() -> bool:
	return _index >= 0 and _index < _lines.size() and _lines[_index].has("choices")

func advance() -> void:
	if _index >= 0 and _quiz_word == "" and not is_waiting_for_choice():
		_go_to(_lines[_index].get("next", ""))

func choose(choice_index: int) -> void:
	var choice: Dictionary = _lines[_index].choices[choice_index]
	if not _parse(choice).is_fully_understood():
		return
	GameState.apply_effects(choice.get("effects", {}))
	_go_to(choice.get("next", ""))

func _parse(entry: Dictionary) -> DialogueLine:
	return DialogueParser.parse(entry.text, entry.get("lang", "en"))

func _go_to(target: String) -> void:
	if target == "":
		_show_line(_index + 1)
		return
	for i in _lines.size():
		if _lines[i].get("id", "") == target:
			_show_line(i)
			return
	if target != "end":
		push_error("DialogueBox: '%s' has no line '%s'" % [_dialogue_id, target])
	_finish()

func _finish() -> void:
	_index = -1
	hide()
	LexiconManager.settle_deductions()
	GameState.set_flag("seen_" + _dialogue_id)
	QuestManager.notify("talk", _dialogue_id)
	finished.emit(_dialogue_id)

func _show_line(index: int) -> void:
	if index >= _lines.size():
		_finish()
		return
	_index = index
	_quiz_word = ""
	show()
	var line: Dictionary = _lines[index]
	speaker_label.text = line.get("speaker", "")
	for word_id: String in line.get("teach", []):
		_teach_word(word_id)
	_parsed = _parse(line)
	_render()
	# After rendering: what this line teaches shows from the next one on.
	_parsed.record_exposure("%s:%d" % [_dialogue_id, index])
	GameState.apply_effects(line.get("effects", {}))
	_build_choices(line.get("choices", []))

func _render() -> void:
	body_label.text = DialogueParser.render(_parsed)
	comprehension_label.visible = not _parsed.get_word_ids().is_empty()
	# Show the best-understood sentence: it decides whether a power can be used.
	var best := 0.0
	for token in _parsed.tokens:
		best = maxf(best, _parsed.get_comprehension(token.sentence))
	comprehension_label.text = "Comprensión: %d%%" % roundi(best * 100.0)

func _clear_choices() -> void:
	for old in choices_box.get_children():
		choices_box.remove_child(old)
		old.queue_free()

func _build_choices(choices: Array) -> void:
	_clear_choices()
	advance_button.visible = choices.is_empty()
	for i in choices.size():
		var parsed := _parse(choices[i])
		var button := Button.new()
		button.text = DialogueParser.to_plain(parsed)
		button.disabled = not parsed.is_fully_understood()
		if button.disabled:
			button.tooltip_text = "Todavía no sabes decir esto."
		button.pressed.connect(choose.bind(i))
		choices_box.add_child(button)

func _teach_word(word_id: String) -> void:
	if LexiconManager.is_learned(word_id):
		return
	var cost := LexiconManager.get_learning_cost(word_id, WordNode.LearnMode.DIRECT)
	if not EnergyManager.try_spend(cost):
		energy_denied.emit(word_id, cost)
		return
	if LexiconManager.mark_learned(word_id, WordNode.LearnMode.DIRECT):
		word_taught.emit(LexiconManager.get_word(word_id))

## Clicking an encrypted word (a [url=word_id] meta) starts a deduction, if the
## sentence is understood well enough. Each word gets one try per conversation.
func _on_meta_clicked(meta: Variant) -> void:
	var word_id := str(meta)
	if not _parsed.can_deduce(word_id):
		return
	if _missed.has(word_id):
		word_misread.emit(LexiconManager.get_word(word_id))
		return
	var cost := LexiconManager.get_learning_cost(word_id, WordNode.LearnMode.INFERENCE)
	if not EnergyManager.can_afford(cost):
		energy_denied.emit(word_id, cost)
		return
	_open_quiz(word_id, cost)

func _open_quiz(word_id: String, cost: int) -> void:
	_quiz_word = word_id
	_render() # letters recognised since the line appeared must match the question
	_clear_choices()
	advance_button.hide()
	var question := Label.new()
	var shown := ""
	for token in _parsed.tokens:
		if token.word_id == word_id:
			shown = DialogueParser.get_visible_text(token)
	question.text = "¿Qué significa «%s»? (cuesta %d de energía)" % [shown, cost]
	choices_box.add_child(question)
	var row := HBoxContainer.new()
	choices_box.add_child(row)
	for option in LexiconManager.get_meaning_options(word_id):
		_add_quiz_button(row, LexiconManager.get_word(option).es, answer.bind(option))
	_add_quiz_button(row, "Mejor no", _close_quiz)

func _add_quiz_button(row: HBoxContainer, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	row.add_child(button)

func _close_quiz() -> void:
	_quiz_word = ""
	_build_choices(_lines[_index].get("choices", []))

## Commits to a meaning. Right or wrong, thinking costs energy; a wrong guess
## never reveals the answer.
func answer(option_id: String) -> void:
	var word_id := _quiz_word
	if word_id == "":
		return
	EnergyManager.try_spend(LexiconManager.get_learning_cost(word_id, WordNode.LearnMode.INFERENCE))
	if option_id == word_id:
		LexiconManager.deduce(word_id)
		word_deduced.emit(LexiconManager.get_word(word_id))
	else:
		_missed.append(word_id)
		word_misread.emit(LexiconManager.get_word(word_id))
	_render()
	_close_quiz()

extends Control
## Minimal dialogue runner: feeds a JSON dialogue script through
## DialogueParser, LexiconManager and EnergyManager so English words unlock
## live, in front of the player. Not a branching dialogue system — a linear
## sequence is all the tutorial (and NPC barks) need.

signal finished
signal word_taught(word: WordNode)
signal word_inferred(word: WordNode)
signal energy_denied(word_id: String, cost: int)

@onready var speaker_label: Label = $Panel/SpeakerLabel
@onready var body_label: RichTextLabel = $Panel/BodyLabel
@onready var advance_button: Button = $Panel/AdvanceButton

var _lines: Array = []
var _index: int = -1
var _current_raw_text: String = ""

func _ready() -> void:
	body_label.meta_clicked.connect(_on_meta_clicked)
	advance_button.pressed.connect(advance)
	hide()

func load_dialogue(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DialogueBox: cannot open %s" % path)
		return
	_lines = JSON.parse_string(file.get_as_text())
	_index = -1
	advance()

func advance() -> void:
	_index += 1
	if _index >= _lines.size():
		hide()
		finished.emit()
		return
	show()
	var line: Dictionary = _lines[_index]
	speaker_label.text = line.get("speaker", "")
	_current_raw_text = line.get("text", "")
	for word_id in line.get("teach", []):
		_teach_word(word_id)
	_render_current_line()

func _render_current_line() -> void:
	body_label.text = DialogueParser.to_bbcode(_current_raw_text)

func _teach_word(word_id: String) -> void:
	var cost := LexiconManager.get_learning_cost(word_id, WordNode.LearnMode.DIRECT)
	if not EnergyManager.try_spend(cost):
		energy_denied.emit(word_id, cost)
		return
	if LexiconManager.mark_learned(word_id, WordNode.LearnMode.DIRECT):
		word_taught.emit(LexiconManager.get_word(word_id))

## Clicking a masked "???" (a [url=word_id] meta) attempts context inference.
func _on_meta_clicked(meta: Variant) -> void:
	var word_id := str(meta)
	var cost := LexiconManager.get_learning_cost(word_id, WordNode.LearnMode.INFERENCE)
	if not EnergyManager.try_spend(cost):
		energy_denied.emit(word_id, cost)
		return
	if LexiconManager.mark_learned(word_id, WordNode.LearnMode.INFERENCE):
		word_inferred.emit(LexiconManager.get_word(word_id))
		_render_current_line() # unmask the word immediately

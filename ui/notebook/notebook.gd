extends PanelContainer
## The player's vocabulary notebook. Lists every word met so far and, for the
## selected one, all the sentences it appeared in — side by side, so meaning
## can be worked out by comparing contexts.

const STAGE_NAMES := {
	WordKnowledge.Stage.UNKNOWN: "Desconocida",
	WordKnowledge.Stage.FAMILIAR: "Me suena",
	WordKnowledge.Stage.DEDUCED: "Deducida",
	WordKnowledge.Stage.KNOWN: "Aprendida",
}
const MODE_NAMES := {
	WordNode.LearnMode.DIRECT: "me la explicaron",
	WordNode.LearnMode.INFERENCE: "la deduje por contexto",
	WordNode.LearnMode.SLEEP: "la asimilé durmiendo",
	WordNode.LearnMode.EXPOSURE: "de tanto escucharla",
}

@onready var word_list: ItemList = %WordList
@onready var detail: RichTextLabel = %Detail

var _ids: Array[String] = []

func _ready() -> void:
	word_list.item_selected.connect(func(index: int) -> void: _show_word(_ids[index]))
	hide()

func open() -> void:
	word_list.clear()
	_ids.clear()
	for id: String in LexiconManager.words:
		var k := LexiconManager.get_knowledge(id)
		if k.is_learned or k.was_encountered():
			_ids.append(id)
			word_list.add_item(_display(id))
	detail.text = "Aún no has oído ninguna palabra." if _ids.is_empty() else "Elige una palabra para comparar dónde la has oído."
	show()

func _display(id: String) -> String:
	return DialogueParser.to_plain(DialogueParser.parse("[w=%s]%s[/w]" % [id, LexiconManager.get_word(id).en]))

func _show_word(id: String) -> void:
	var word := LexiconManager.get_word(id)
	var k := LexiconManager.get_knowledge(id)
	var rows: Array[String] = ["[font_size=32]%s[/font_size]" % _display(id)]
	if k.is_learned:
		rows.append("= %s" % word.es)
		if k.learned_mode >= 0:
			rows.append("Día %d: %s" % [k.learned_day, MODE_NAMES[k.learned_mode]])
	else:
		rows.append("%s · familiaridad %d%%" % [STAGE_NAMES[k.get_stage()], roundi(k.familiarity)])
		rows.append("Deducirla cuesta %d de energía" % LexiconManager.get_learning_cost(id, WordNode.LearnMode.INFERENCE))
	rows.append("")
	for context: Dictionary in k.contexts.values():
		rows.append("•  " + DialogueParser.to_bbcode(context.text))
	detail.text = "\n".join(rows)

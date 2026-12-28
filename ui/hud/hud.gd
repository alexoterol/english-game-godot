extends Control
## Day counter, energy, vocabulary progress, current missions and short
## messages. Only listens to the managers; never changes game state.

const MESSAGE_SECONDS := 4.0

@onready var status_label: Label = %StatusLabel
@onready var energy_bar: ProgressBar = %EnergyBar
@onready var quest_label: Label = %QuestLabel
@onready var message_label: Label = %MessageLabel
@onready var message_timer: Timer = %MessageTimer

func _ready() -> void:
	message_timer.timeout.connect(func() -> void: message_label.text = "")
	EnergyManager.energy_changed.connect(func(_c: int, _m: int) -> void: refresh())
	GameState.day_changed.connect(func(_day: int) -> void: refresh())
	LexiconManager.word_learned.connect(_on_word_learned)
	QuestManager.quest_started.connect(func(q: Dictionary) -> void: _on_quest("Nueva misión: ", q))
	QuestManager.quest_advanced.connect(func(_q: Dictionary) -> void: refresh())
	QuestManager.quest_completed.connect(func(q: Dictionary) -> void: _on_quest("Misión completada: ", q))
	refresh()

func refresh() -> void:
	status_label.text = "Día %d de %d   ·   Palabras: %d / %d" % [
		GameState.day, GameState.DEADLINE_DAY,
		LexiconManager.get_learned_count(), GameState.WORDS_NEEDED]
	energy_bar.max_value = EnergyManager.max_energy
	energy_bar.value = EnergyManager.current_energy
	var rows: Array[String] = []
	for id: String in QuestManager.active:
		rows.append("%s\n  » %s" % [QuestManager.quests[id].title, QuestManager.get_current_step(id).text])
	quest_label.text = "\n".join(rows)
	quest_label.visible = not rows.is_empty()

func show_message(text: String) -> void:
	message_label.text = text
	message_timer.start(MESSAGE_SECONDS)

func _on_word_learned(word: WordNode, mode: WordNode.LearnMode) -> void:
	refresh()
	if mode != WordNode.LearnMode.SLEEP: # the night summary lists those together
		show_message("Aprendiste: %s = %s" % [word.en, word.es])

func _on_quest(prefix: String, quest: Dictionary) -> void:
	refresh()
	show_message(prefix + quest.title)

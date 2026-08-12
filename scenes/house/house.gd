extends Node2D
## Playable smoke-test scene: the Roomie tutorial running through the real
## DialogueBox, with the energy pool and sleep consolidation visible so you
## can see the whole loop working, not just read about it.

@onready var energy_label: Label = $UI/EnergyLabel
@onready var sleep_button: Button = $UI/SleepButton
@onready var sleep_summary: Label = $UI/SleepSummary
@onready var dialogue_box: Control = $UI/DialogueBox

func _ready() -> void:
	EnergyManager.energy_changed.connect(_on_energy_changed)
	EnergyManager.slept.connect(_on_slept)
	sleep_button.pressed.connect(EnergyManager.go_to_sleep)
	_on_energy_changed(EnergyManager.current_energy, EnergyManager.max_energy)
	dialogue_box.load_dialogue("res://data/dialogues/roomie_day1.json")

func _on_energy_changed(current: int, max_value: int) -> void:
	energy_label.text = "Energy: %d / %d" % [current, max_value]

func _on_slept(words_learned: Array[WordNode]) -> void:
	if words_learned.is_empty():
		sleep_summary.text = "Dormiste, pero no consolidaste palabras nuevas esta vez."
		return
	var names := words_learned.map(func(w: WordNode) -> String: return "%s (%s)" % [w.en, w.es])
	sleep_summary.text = "Mientras dormías, tu cabeza aprendió: " + ", ".join(names)

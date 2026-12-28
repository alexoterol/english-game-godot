extends Node2D
## The shared house. Wires the player, the things in the room and the UI
## together; all rules live in the autoloads.

const NPCS_PATH := "res://data/npcs.json"
const OBJECTS_PATH := "res://data/objects.json"

@onready var player: CharacterBody2D = $World/Player
@onready var hud: Control = $UI/Hud
@onready var dialogue_box: Control = $UI/DialogueBox
@onready var notebook: PanelContainer = $UI/Notebook

var _npcs: Dictionary
var _objects: Dictionary

func _ready() -> void:
	_npcs = JSON.parse_string(FileAccess.get_file_as_string(NPCS_PATH))
	_objects = JSON.parse_string(FileAccess.get_file_as_string(OBJECTS_PATH))
	player.interacted.connect(_on_interacted)
	dialogue_box.finished.connect(func(_id: String) -> void: player.can_move = true)
	dialogue_box.word_deduced.connect(func(_w: WordNode) -> void:
		hud.show_message("¡Creo que ya la entiendo! La reconoceré en la próxima conversación."))
	dialogue_box.word_misread.connect(func(_w: WordNode) -> void:
		hud.show_message("Mmm, eso no encaja. Tengo que oírla en otra conversación."))
	dialogue_box.energy_denied.connect(func(_id: String, cost: int) -> void:
		hud.show_message("Estoy agotado: necesito %d de energía. Mejor dormir." % cost))
	EnergyManager.slept.connect(_on_slept)
	GameState.deadline_reached.connect(_on_deadline_reached)
	$World/Roomie/Sprite.face(Vector2.LEFT)
	player.sprite.face(Vector2.RIGHT)
	if not GameState.has_flag("seen_roomie_day1"):
		_talk_to("roomie")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("notebook") and not dialogue_box.visible:
		get_viewport().set_input_as_handled()
		if notebook.visible:
			notebook.hide()
		else:
			notebook.open()
		hud.visible = not notebook.visible
		player.can_move = not notebook.visible

func _on_interacted(target: Interactable) -> void:
	match target.type:
		Interactable.Type.BED:
			EnergyManager.go_to_sleep()
		Interactable.Type.NPC:
			var towards := target.position - player.position
			player.sprite.face(towards)
			get_node("World/%s/Sprite" % target.name).face(-towards)
			_talk_to(target.id)
		Interactable.Type.OBJECT:
			player.can_move = false
			dialogue_box.play("object_" + target.id, _objects[target.id])
			QuestManager.notify("examine", target.id)

func _talk_to(npc_id: String) -> void:
	var dialogue := GameState.pick_dialogue(_npcs[npc_id])
	if dialogue == "":
		return
	player.can_move = false
	dialogue_box.load_dialogue("res://data/dialogues/%s.json" % dialogue)

func _on_slept(words_learned: Array[WordNode]) -> void:
	if words_learned.is_empty():
		hud.show_message("Dormiste, pero no asimilaste palabras nuevas. Partida guardada.")
		return
	var names := words_learned.map(func(w: WordNode) -> String: return "%s (%s)" % [w.en, w.es])
	hud.show_message("Mientras dormías, tu cabeza asimiló: " + ", ".join(names) + ". Partida guardada.")

func _on_deadline_reached(words_known: int, words_needed: int) -> void:
	# Placeholder ending until the exam itself is written.
	var text := "Llegó el examen. Sabes %d palabras de %d: " % [words_known, words_needed]
	text += "¡entraste a la universidad!" if words_known >= words_needed else "todavía no es suficiente."
	player.can_move = false
	dialogue_box.play("deadline", [{"speaker": "Universidad", "lang": "es", "text": text}])

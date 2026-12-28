extends Control

const HOUSE := "res://scenes/house/house.tscn"

@onready var continue_button: Button = %ContinueButton
@onready var new_game_button: Button = %NewGameButton

func _ready() -> void:
	continue_button.visible = GameState.has_save()
	continue_button.pressed.connect(_on_continue)
	new_game_button.pressed.connect(_on_new_game)

func _on_continue() -> void:
	if GameState.load_game():
		get_tree().change_scene_to_file(HOUSE)
	else:
		continue_button.disabled = true
		continue_button.text = "No se pudo leer la partida"

## The old save survives until the first night of the new game.
func _on_new_game() -> void:
	GameState.new_game()
	get_tree().change_scene_to_file(HOUSE)

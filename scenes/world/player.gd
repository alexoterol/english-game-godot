extends CharacterBody2D
## Top-down walking. Finds the closest Interactable in reach and reports when
## the player uses it; the room decides what happens.

signal interacted(target: Interactable)

@export var speed: float = 72.0

@onready var sprite: CharacterSprite = $Sprite
@onready var prompt_label: Label = $PromptLabel

var can_move: bool = true

func _physics_process(delta: float) -> void:
	prompt_label.visible = can_move
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down") if can_move else Vector2.ZERO
	velocity = direction * speed
	move_and_slide()
	sprite.face(direction)
	sprite.animate(direction != Vector2.ZERO, delta)
	var target := get_target()
	prompt_label.text = "E: %s" % target.prompt if target else ""

func _unhandled_input(event: InputEvent) -> void:
	if can_move and event.is_action_pressed("interact"):
		var target := get_target()
		if target:
			get_viewport().set_input_as_handled()
			interacted.emit(target)

func get_target() -> Interactable:
	var closest: Interactable = null
	var closest_distance := INF
	for node: Interactable in get_tree().get_nodes_in_group("interactable"):
		var distance := node.global_position.distance_to(global_position)
		if distance <= node.reach and distance < closest_distance:
			closest = node
			closest_distance = distance
	return closest

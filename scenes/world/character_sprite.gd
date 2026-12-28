class_name CharacterSprite
extends Sprite2D
## Four-direction walk cycle for a 3x3 sheet: columns idle / step / step,
## rows down / up / left (right is the left row mirrored).

const STEPS := [1, 0, 2, 0]
const STEPS_PER_SECOND := 8.0

var _time := 0.0

func face(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	if absf(direction.x) > absf(direction.y):
		frame_coords.y = 2
		flip_h = direction.x > 0.0
	else:
		frame_coords.y = 0 if direction.y > 0.0 else 1
		flip_h = false

func animate(is_walking: bool, delta: float) -> void:
	_time = _time + delta if is_walking else 0.0
	frame_coords.x = STEPS[int(_time * STEPS_PER_SECOND) % STEPS.size()] if is_walking else 0

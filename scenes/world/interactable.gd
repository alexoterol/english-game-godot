class_name Interactable
extends Marker2D
## Something in a room the player can walk up to: an NPC, an object or the bed.

enum Type { OBJECT, NPC, BED }

@export var id: String = ""
@export var type: Type = Type.OBJECT
@export var prompt: String = "Mirar"
@export var reach: float = 20.0 ## in world pixels

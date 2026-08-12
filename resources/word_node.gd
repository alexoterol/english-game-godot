class_name WordNode
extends Resource
## A single vocabulary node in the lexicon graph.
## Built at runtime from JSON by LexiconManager — never saved as a .tres.

enum LearnMode { DIRECT, INFERENCE, SLEEP }

## Direct teaching (an NPC explains it) is cheap; inferring from context costs
## more; passive sleep consolidation always costs full price.
const COST_MULTIPLIER := {
	LearnMode.DIRECT: 0.4,
	LearnMode.INFERENCE: 0.7,
	LearnMode.SLEEP: 1.0,
}

@export var id: String = ""
@export var en: String = ""
@export var es: String = ""
@export var base_cost: int = 10
@export var connections: Array[String] = []
@export var is_learned: bool = false

func get_learning_cost(mode: LearnMode) -> int:
	return int(ceil(base_cost * COST_MULTIPLIER[mode]))

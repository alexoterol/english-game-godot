class_name WordNode
extends Resource
## One *meaning* in the lexicon graph (static data, never changes in play).
## Built at runtime from JSON by LexiconManager — never saved as a .tres.
##
## A spelling with several meanings is several nodes sharing a form:
## "welcome" (bienvenido) and "welcome_reply" (de nada). What the player
## knows about each one lives in WordKnowledge.

enum LearnMode { DIRECT, INFERENCE, SLEEP, EXPOSURE }

## Direct teaching (an NPC explains it) is cheap; inferring from context costs
## more; passive sleep consolidation always costs full price. Exposure is free
## because the player pays for it by meeting the word many times.
const COST_MULTIPLIER := {
	LearnMode.DIRECT: 0.4,
	LearnMode.INFERENCE: 0.7,
	LearnMode.SLEEP: 1.0,
	LearnMode.EXPOSURE: 0.0,
}

@export var id: String = ""
@export var en: String = ""
@export var es: String = ""
@export var base_cost: int = 10
@export var connections: Array[String] = []
## Every spelling that counts as this word ("open", "opens", "opened").
@export var forms: Array[String] = []
## Grammar glue (the, is, on). Counts half towards understanding a sentence.
@export var is_function_word: bool = false
## Known from the very first day (no, ok...).
@export var starts_learned: bool = false

func get_learning_cost(mode: LearnMode) -> int:
	return int(ceil(base_cost * COST_MULTIPLIER[mode]))

func get_weight() -> float:
	return 0.5 if is_function_word else 1.0

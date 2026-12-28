class_name WordKnowledge
extends RefCounted
## What the player knows about one WordNode, and the evidence behind it.
## This is the part that gets saved.

enum Stage {
	UNKNOWN,  ## never met: fully encrypted
	FAMILIAR, ## met or associated: some letters show through
	DEDUCED,  ## a cognitive power was spent; readable from the next dialogue on
	KNOWN,
}

const FAMILIARITY_TO_LEARN := 100.0
## Familiarity gained from a new sentence that is otherwise fully understood.
const EXPOSURE_GAIN := 30.0
## Meeting the same sentence again on a later day teaches less than a new one.
const REPEAT_FACTOR := 0.4

var word_id: String
var familiarity: float = 0.0
var is_deduced: bool = false
var is_learned: bool = false
var learned_mode: int = -1 ## WordNode.LearnMode, or -1
var learned_day: int = 0
## context_id -> { "text": raw sentence, "day": last day it counted }.
## Keeps the sentences so the notebook can show them side by side.
var contexts: Dictionary = {}

func _init(id: String = "") -> void:
	word_id = id

func get_stage() -> Stage:
	if is_learned:
		return Stage.KNOWN
	if is_deduced:
		return Stage.DEDUCED
	return Stage.FAMILIAR if familiarity > 0.0 else Stage.UNKNOWN

func was_encountered() -> bool:
	return not contexts.is_empty()

## Records one sighting. `comprehension` (0..1) is how much of the sentence the
## player understood: a word surrounded by noise teaches nothing. The same
## sentence counts once per day.
func add_exposure(context_id: String, raw_text: String, comprehension: float, day: int) -> float:
	var gain := EXPOSURE_GAIN * comprehension
	if contexts.has(context_id):
		if contexts[context_id].day >= day:
			return 0.0
		gain *= REPEAT_FACTOR
	contexts[context_id] = {"text": raw_text, "day": day}
	add_familiarity(gain)
	return gain

func add_familiarity(amount: float) -> void:
	familiarity = minf(familiarity + amount, FAMILIARITY_TO_LEARN)

func to_dict() -> Dictionary:
	return {
		"familiarity": familiarity, "deduced": is_deduced, "learned": is_learned,
		"mode": learned_mode, "day": learned_day, "contexts": contexts,
	}

static func from_dict(id: String, data: Dictionary) -> WordKnowledge:
	var k := WordKnowledge.new(id)
	k.familiarity = data.get("familiarity", 0.0)
	k.is_deduced = data.get("deduced", false)
	k.is_learned = data.get("learned", false)
	k.learned_mode = int(data.get("mode", -1))
	k.learned_day = int(data.get("day", 0))
	k.contexts = data.get("contexts", {})
	return k

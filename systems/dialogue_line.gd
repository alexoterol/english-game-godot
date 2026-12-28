class_name DialogueLine
extends RefCounted
## A parsed line of dialogue: its tokens, and how much of each sentence the
## player understands. Comprehension is measured per sentence because that is
## what makes a missing word deducible.

enum Kind {
	TEXT,   ## punctuation, spaces, numbers, names: always readable, not counted
	NATIVE, ## Spanish: always understood, so it is context for English words
	WORD,   ## an English word from the lexicon
	MISSING ## English that is not in the lexicon: an authoring mistake
}

class Token:
	var kind: Kind
	var text: String
	var word_id: String = ""
	var sentence: int = 0

## Understand at least this much of a sentence to deduce what is missing.
const DEDUCTION_THRESHOLD := 0.6

var raw_text: String
var tokens: Array[Token] = []

## Share of a sentence (0..1) the player understands. Pass `ignore_id` to
## measure only the context *around* that word.
func get_comprehension(sentence: int, ignore_id: String = "") -> float:
	var total := 0.0
	var known := 0.0
	for token in tokens:
		if token.sentence != sentence or token.kind == Kind.TEXT:
			continue
		if ignore_id != "" and token.word_id == ignore_id:
			continue
		var weight := 1.0
		if token.kind == Kind.WORD:
			weight = LexiconManager.get_word(token.word_id).get_weight()
		total += weight
		if token.kind == Kind.NATIVE or LexiconManager.is_learned(token.word_id):
			known += weight
	return known / total if total > 0.0 else 0.0

## Can a cognitive power be used on this word, given the sentence around it?
func can_deduce(word_id: String) -> bool:
	var k := LexiconManager.get_knowledge(word_id)
	if k == null or k.is_learned or k.is_deduced:
		return false
	for token in tokens:
		if token.word_id == word_id and get_comprehension(token.sentence) >= DEDUCTION_THRESHOLD:
			return true
	return false

## Can the player say this? Used for replies: you can't speak unknown words.
func is_fully_understood() -> bool:
	return tokens.all(func(t: Token) -> bool:
		return t.kind == Kind.TEXT or t.kind == Kind.NATIVE or LexiconManager.is_learned(t.word_id))

func get_word_ids() -> Array[String]:
	var ids: Array[String] = []
	for token in tokens:
		if token.kind == Kind.WORD and not ids.has(token.word_id):
			ids.append(token.word_id)
	return ids

## Feeds every unknown word here into the knowledge model.
func record_exposure(context_id: String) -> void:
	# Measure everything first: learning one word must not change the
	# comprehension used for the next one in the same line.
	var best := {}
	for token in tokens:
		if token.kind == Kind.WORD and not LexiconManager.is_learned(token.word_id):
			var around := get_comprehension(token.sentence, token.word_id)
			best[token.word_id] = maxf(around, best.get(token.word_id, 0.0))
	for id: String in best:
		LexiconManager.record_exposure(id, context_id, raw_text, best[id])

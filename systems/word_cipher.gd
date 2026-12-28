class_name WordCipher
extends RefCounted
## Encrypts a word the player can't read yet.
##
## The same word always produces the same glyphs, so players can recognise it
## across conversations. Each word has its own alphabet: solving "cup" must not
## give away the letters of every other word.

const GLYPHS := "жфцчшщэюяъгдлибзйыьвк"
## Even a very familiar word keeps some letters hidden until it is learned.
const MAX_REVEAL := 0.6

## `familiarity` goes from 0 to 1. Letters appear one by one and never hide again.
static func encrypt(word_id: String, text: String, familiarity: float = 0.0) -> String:
	var order := range(text.length())
	order.sort_custom(func(a: int, b: int) -> bool:
		return hash("%s:%d" % [word_id, a]) < hash("%s:%d" % [word_id, b]))
	var visible := order.slice(0, int(text.length() * MAX_REVEAL * clampf(familiarity, 0.0, 1.0)))

	var result := ""
	for i in text.length():
		var letter := text[i]
		if letter.to_lower() == letter.to_upper() or visible.has(i):
			result += letter # spaces, apostrophes, or a letter already recognised
			continue
		var glyph := GLYPHS[hash(word_id + letter.to_lower()) % GLYPHS.length()]
		result += glyph if letter == letter.to_lower() else glyph.to_upper()
	return result

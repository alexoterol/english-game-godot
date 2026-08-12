class_name DialogueParser
extends RefCounted
## Turns authored dialogue markup into BBCode for a RichTextLabel, hiding
## words the player hasn't learned yet.
##
## Authoring syntax inside dialogue JSON text: [w=word_id]Display text[/w]
## - learned word   -> shown normally; [hint] reveals the translation on hover
## - unlearned word -> shown as "???"; [url] makes it clickable to attempt
##                      context inference (see DialogueBox._on_meta_clicked)

const MASK := "???"
const TAG_REGEX := "\\[w=(\\w+)\\](.*?)\\[/w\\]"

static func to_bbcode(raw_text: String) -> String:
	var regex := RegEx.new()
	regex.compile(TAG_REGEX)
	var result := raw_text
	for m in regex.search_all(raw_text):
		result = result.replace(m.get_string(0), _render_word(m.get_string(1), m.get_string(2)))
	return result

static func _render_word(word_id: String, display: String) -> String:
	var word: WordNode = LexiconManager.get_word(word_id)
	if word == null:
		return display
	if word.is_learned:
		return "[hint=%s]%s[/hint]" % [word.es, display]
	return "[url=%s]%s[/url]" % [word_id, MASK]

## All word ids referenced by a raw line, in order. Lets a caller know what
## a line touches without re-running the full BBCode substitution.
static func extract_word_ids(raw_text: String) -> Array[String]:
	var regex := RegEx.new()
	regex.compile(TAG_REGEX)
	var ids: Array[String] = []
	for m in regex.search_all(raw_text):
		ids.append(m.get_string(1))
	return ids

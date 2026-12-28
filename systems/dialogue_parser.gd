class_name DialogueParser
extends RefCounted
## Turns authored dialogue into a DialogueLine, and a DialogueLine into BBCode
## with everything the player can't read encrypted.
##
## Every English word is looked up in the lexicon automatically. Authoring
## syntax, only needed in special cases:
##   [en]...[/en]        English inside a Spanish line
##   [es]...[/es]        Spanish inside an English line
##   [w=word_id]..[/w]   a specific meaning, or a phrase ("thank you")
##   [name]..[/name]     proper names: always readable

const SCANNER := "\\[w=(?<id>\\w+)\\](?<tagged>.*?)\\[/w\\]" \
	+ "|\\[name\\](?<name>.*?)\\[/name\\]" \
	+ "|\\[(?<close>/?)(?<lang>en|es)\\]" \
	+ "|(?<word>[A-Za-zÀ-ÖØ-öø-ÿ]+(?:['’][A-Za-zÀ-ÖØ-öø-ÿ]+)*)" \
	+ "|(?<other>.|\\n)"

const COLOR_LOCKED := "#8d93a8"     # not enough context yet
const COLOR_DEDUCIBLE := "#ffd166"  # click to use a cognitive power
const COLOR_DEDUCED := "#7bdcb5"    # will be readable next time
const COLOR_OTHER_SENSE := "#ff9f6e" # readable, but it means something else here

static var _scanner: RegEx

static func parse(raw_text: String, lang: String = "en") -> DialogueLine:
	if _scanner == null:
		_scanner = RegEx.create_from_string(SCANNER)
	var line := DialogueLine.new()
	line.raw_text = "[%s]%s[/%s]" % [lang, raw_text, lang]
	var current := lang
	var sentence := 0
	var sentence_ended := false
	for m in _scanner.search_all(raw_text):
		if m.get_string("lang") != "":
			current = m.get_string("lang")
			if m.get_string("close") != "": # closing one language returns to the other
				current = "es" if current == "en" else "en"
			continue
		var token := DialogueLine.Token.new()
		if m.get_string("id") != "":
			token.text = m.get_string("tagged")
			token.word_id = m.get_string("id")
			token.kind = DialogueLine.Kind.WORD if LexiconManager.get_word(token.word_id) else DialogueLine.Kind.MISSING
		elif m.get_string("word") != "":
			token.text = m.get_string("word")
			if current == "es":
				token.kind = DialogueLine.Kind.NATIVE
			else:
				var word := LexiconManager.find_by_form(token.text)
				token.kind = DialogueLine.Kind.WORD if word else DialogueLine.Kind.MISSING
				token.word_id = word.id if word else ""
		else:
			token.text = m.get_string("name") + m.get_string("other")
			token.kind = DialogueLine.Kind.TEXT
		# A sentence starts at the first word after . ! or ?
		if token.kind != DialogueLine.Kind.TEXT and sentence_ended:
			sentence += 1
			sentence_ended = false
		if token.text in [".", "!", "?", "…"]:
			sentence_ended = true
		token.sentence = sentence
		line.tokens.append(token)
	return line

static func render(line: DialogueLine) -> String:
	var result := ""
	for token in line.tokens:
		result += _render_token(line, token)
	return result

static func to_bbcode(raw_text: String, lang: String = "en") -> String:
	return render(parse(raw_text, lang))

## Same encryption without markup, for Buttons and Labels.
static func to_plain(line: DialogueLine) -> String:
	var result := ""
	for token in line.tokens:
		result += get_visible_text(token)
	return result

static func get_visible_text(token: DialogueLine.Token) -> String:
	match token.kind:
		DialogueLine.Kind.TEXT, DialogueLine.Kind.NATIVE:
			return token.text
		DialogueLine.Kind.MISSING:
			return WordCipher.encrypt(token.text.to_lower(), token.text)
	if LexiconManager.is_learned(token.word_id) or LexiconManager.can_read_form(token.text):
		return token.text
	var k := LexiconManager.get_knowledge(token.word_id)
	return WordCipher.encrypt(token.word_id, token.text, k.familiarity / WordKnowledge.FAMILIARITY_TO_LEARN)

static func _render_token(line: DialogueLine, token: DialogueLine.Token) -> String:
	var shown := get_visible_text(token).replace("[", "[lb]")
	if token.kind != DialogueLine.Kind.WORD:
		return shown
	if LexiconManager.is_learned(token.word_id):
		return "[hint=%s]%s[/hint]" % [LexiconManager.get_word(token.word_id).es, shown]
	if LexiconManager.get_knowledge(token.word_id).is_deduced:
		return "[color=%s]%s[/color]" % [COLOR_DEDUCED, shown]
	var color := COLOR_LOCKED
	if line.can_deduce(token.word_id):
		color = COLOR_DEDUCIBLE
	elif LexiconManager.can_read_form(token.text):
		color = COLOR_OTHER_SENSE
	return "[url=%s][color=%s]%s[/color][/url]" % [token.word_id, color, shown]

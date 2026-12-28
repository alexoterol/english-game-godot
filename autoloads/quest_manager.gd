extends Node
## Autoload singleton. Side missions, defined in data/quests/quests.json as an
## ordered list of steps. The rest of the game reports what happened through
## notify(); this decides whether that moves a mission forward.
##
## Step types: "examine" (object id), "talk" (dialogue id), "learn" (word id).

signal quest_started(quest: Dictionary)
signal quest_advanced(quest: Dictionary)
signal quest_completed(quest: Dictionary)

const QUESTS_PATH := "res://data/quests/quests.json"

var quests: Dictionary = {} # id -> Dictionary from JSON
var active: Dictionary = {} # id -> index of the current step
var done: Array = []        # ids

func _ready() -> void:
	for quest: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(QUESTS_PATH)):
		quests[quest.id] = quest
	LexiconManager.word_learned.connect(func(_word: WordNode, _mode: int) -> void: _advance_all("", ""))

func start(id: String) -> void:
	if not quests.has(id) or active.has(id) or done.has(id):
		return
	active[id] = 0
	quest_started.emit(quests[id])
	_advance_all("", "")

func notify(type: String, target: String) -> void:
	_advance_all(type, target)

func get_current_step(id: String) -> Dictionary:
	return quests[id].steps[active[id]] if active.has(id) else {}

## True when some active mission is on exactly this step. NPC dialogues that
## finish a step use it, so they can't be spent before the mission gets there.
func is_waiting_for(type: String, target: String) -> bool:
	return active.keys().any(func(id: String) -> bool:
		var step := get_current_step(id)
		return step.type == type and step.target == target)

func _advance_all(type: String, target: String) -> void:
	for id: String in active.keys():
		_advance(id, type, target)

func _advance(id: String, type: String, target: String) -> void:
	var moved := false
	while active.has(id):
		var step := get_current_step(id)
		if step.type == "learn":
			# A word learned earlier, or by any other route, still counts.
			if not LexiconManager.is_learned(step.target):
				break
		elif step.type == type and step.target == target:
			type = "" # one event completes one step
		else:
			break
		moved = true
		active[id] += 1
		if active[id] >= quests[id].steps.size():
			_complete(id)
			return
	if moved:
		quest_advanced.emit(quests[id])

func _complete(id: String) -> void:
	active.erase(id)
	done.append(id)
	var rewards: Dictionary = quests[id].get("rewards", {})
	EnergyManager.restore(int(rewards.get("energy", 0)))
	var familiarity: Dictionary = rewards.get("familiarity", {})
	for word_id: String in familiarity:
		LexiconManager.get_knowledge(word_id).add_familiarity(familiarity[word_id])
	quest_completed.emit(quests[id])

func reset_progress() -> void:
	active.clear()
	done.clear()

func to_dict() -> Dictionary:
	return {"active": active, "done": done}

func from_dict(data: Dictionary) -> void:
	reset_progress()
	for id: String in data.get("active", {}):
		if quests.has(id):
			active[id] = int(data.active[id])
	done = data.get("done", [])

extends Node
## Autoload singleton. Owns the daily mental-energy pool that pays for
## cognitive powers. Decides *when* to sleep; LexiconManager decides *how*
## sleep consolidation picks words.

signal energy_changed(current: int, max: int)
signal slept(words_learned: Array[WordNode])

@export var max_energy: int = 100
var current_energy: int = max_energy

func can_afford(cost: int) -> bool:
	return current_energy >= cost

## Spends energy if affordable; no-op and returns false otherwise.
func try_spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	set_energy(current_energy - cost)
	return true

func restore(amount: int) -> void:
	set_energy(current_energy + amount)

func set_energy(value: int) -> void:
	current_energy = clampi(value, 0, max_energy)
	energy_changed.emit(current_energy, max_energy)

## End of day: leftover energy consolidates connected vocabulary, then the
## pool refills for the next day.
func go_to_sleep() -> Array[WordNode]:
	var learned := LexiconManager.process_sleep_learning(current_energy)
	set_energy(max_energy)
	slept.emit(learned)
	return learned

class_name WaveSpawnTable
extends Resource

## Weighted enemy picks per wave (data-driven wave variety).


@export var entries: Array[WaveSpawnEntry] = []


func pick_enemy_id(wave_number: int) -> StringName:
	var eligible: Array[WaveSpawnEntry] = []
	var total_weight: float = 0.0

	for entry: WaveSpawnEntry in entries:
		if entry == null or entry.enemy_id == &"":
			continue
		if wave_number < entry.min_wave:
			continue
		eligible.append(entry)
		total_weight += maxf(entry.weight, 0.01)

	if eligible.is_empty():
		return &""

	var roll: float = randf() * total_weight
	var accumulated: float = 0.0
	for entry: WaveSpawnEntry in eligible:
		accumulated += maxf(entry.weight, 0.01)
		if roll <= accumulated:
			return entry.enemy_id

	return eligible[eligible.size() - 1].enemy_id

class_name Rng
extends RefCounted
## RNG déterministe seedé : seule source d'aléatoire autorisée dans core/.
##
## Deux instances créées avec la même seed produisent exactement la même suite.
## N'utilisez jamais randf(), randi(), Array.shuffle() ou Array.pick_random()
## dans le core : ils passent par le RNG global et cassent le déterminisme.

var _rng := RandomNumberGenerator.new()
var _seed: int


func _init(p_seed: int) -> void:
	_seed = p_seed
	_rng.seed = p_seed


## Seed d'origine de ce RNG.
func get_seed() -> int:
	return _seed


## État interne, pour sauvegarder puis reprendre une suite (replays, reprises de combat).
func get_state() -> int:
	return _rng.state


func set_state(p_state: int) -> void:
	_rng.state = p_state


## Entier uniforme dans [from, to], bornes incluses.
func int_range(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


## Flottant uniforme dans [0, 1].
func next_float() -> float:
	return _rng.randf()


## Flottant uniforme dans [from, to].
func float_range(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


## Vrai avec une probabilité `probability` (0 = jamais, 1 = toujours).
func chance(probability: float) -> bool:
	if probability <= 0.0:
		return false
	if probability >= 1.0:
		return true
	return _rng.randf() < probability


## Élément tiré uniformément dans `items`. Renvoie null si le tableau est vide.
func pick(items: Array) -> Variant:
	if items.is_empty():
		return null
	return items[_rng.randi_range(0, items.size() - 1)]


## Indice tiré selon des poids positifs (ex. taux de drop par rareté).
## Renvoie -1 si la somme des poids est nulle.
func pick_weighted_index(weights: Array) -> int:
	var total := 0.0
	for w in weights:
		total += float(w)
	if total <= 0.0:
		return -1
	var roll := _rng.randf() * total
	for i in weights.size():
		roll -= float(weights[i])
		if roll < 0.0:
			return i
	return weights.size() - 1


## Mélange `items` sur place (Fisher-Yates), de façon déterministe.
func shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp

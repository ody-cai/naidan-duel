class_name NaidanDifficulty
extends RefCounted

## Difficulty presets for a run.
##
## NORMAL reproduces the original balance one-for-one; EASY and HARD only move
## enemy-side knobs (hero health and pre-plated opening units), so the
## player's cards, hand-play rules and per-turn play count are identical in
## every preset. The opening hand is shared by every preset and is dealt 50%
## larger than the original five cards (5 * 1.5 = 7.5 -> rounded up to the
## 8-card hand limit).

const EASY := "easy"
const NORMAL := "normal"
const HARD := "hard"
const DEFAULT := NORMAL
const ORDER: Array[String] = [EASY, NORMAL, HARD]

const BASE_OPENING_HAND := 5
const OPENING_HAND_MULTIPLIER := 1.5

## Modifiers are additive to the runtime tuning values (so a tweak still
## applies on top of the chosen preset) except the health multiplier, which
## scales the encounter health together with `enemy.hero_health_multiplier`.
## Deliberately no per-turn play-count modifier: play limits never change
## with difficulty.
const PRESETS := {
	EASY: {"enemy_health_multiplier": 0.8, "starting_units_delta": -1},
	NORMAL: {"enemy_health_multiplier": 1.0, "starting_units_delta": 0},
	HARD: {"enemy_health_multiplier": 1.3, "starting_units_delta": 1},
}


static func normalize(id: String) -> String:
	return id if PRESETS.has(id) else DEFAULT


static func label_key(id: String) -> String:
	return "difficulty.%s" % normalize(id)


static func hint_key(id: String) -> String:
	return "difficulty.%s.hint" % normalize(id)


static func enemy_health_multiplier(id: String) -> float:
	return float(PRESETS[normalize(id)].enemy_health_multiplier)


static func starting_units_delta(id: String) -> int:
	return int(PRESETS[normalize(id)].starting_units_delta)


## Opening hand after the +50% increase: 5 -> 8 (7.5 rounded up).
static func adjusted_opening_hand(base: int = BASE_OPENING_HAND) -> int:
	return roundi(float(base) * OPENING_HAND_MULTIPLIER)

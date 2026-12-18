class_name NaidanRunState
extends RefCounted

## Run-scoped state (progress across battles). Plain data only.
## `card_game.gd` exposes each field as a forwarding property.

const DIFFICULTY := preload("res://scripts/difficulty.gd")

var run_active: bool = false
var difficulty: String = DIFFICULTY.DEFAULT
var run_deck: Array[Dictionary] = []
var next_card_uid: int = 1
var battle_number: int = 0
var completed_battles: int = 0
var current_encounter_id: String = ""
var selected_route: String = ""
var pantry: Dictionary = {"fungus": 0, "herb": 0, "meat": 0, "ember": 0}
var precise_kills: int = 0
var overkills: int = 0
var dishes_cooked: int = 0
var reward_options: Array[String] = []
var reward_done: bool = false
var claimed_legendary_ids: Array[String] = []
var claimed_reward_ids: Array[String] = []
var reward_rng_state: int = 1
var run_result: String = ""
var run_ranked_eligible: bool = true


func add_ingredient(ingredient: String) -> void:
	pantry[ingredient] = int(pantry.get(ingredient, 0)) + 1

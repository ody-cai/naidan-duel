class_name NaidanBattleState
extends RefCounted

## Battle-scoped state. Plain data only: no scene tree, no rendering, no
## file IO. `card_game.gd` exposes every field as a forwarding property so
## existing call sites read and write `player_health` etc. unchanged, while
## the effect resolver and tests can operate on this object directly.

var player_health: int = 28
var player_max_health: int = 28
var player_armor: int = 0
var player_max_mana: int = 0
var player_mana: int = 0
var player_deck: Array[Dictionary] = []
var player_hand: Array[Dictionary] = []
var player_discard: Array[Dictionary] = []
var player_board: Array[Dictionary] = []
var fatigue: int = 0
var hero_power_used: bool = false
var next_summon_attack_bonus: int = 0

var enemy_name: String = ""
var enemy_subtitle: String = ""
var enemy_passive: String = ""
var enemy_health: int = 0
var enemy_max_health: int = 0
var enemy_armor: int = 0
var enemy_max_mana: int = 0
var enemy_mana: int = 0
var enemy_deck: Array[Dictionary] = []
var enemy_hand: Array[Dictionary] = []
var enemy_discard: Array[Dictionary] = []
var enemy_board: Array[Dictionary] = []
var enemy_first_summon: bool = true
var boss_enraged: bool = false

var is_player_turn: bool = false
var turn_number: int = 0
var next_unit_uid: int = 1
var combat_log: Array[String] = []


## First unit with this uid on either board, or {} when absent.
func unit_by_uid(uid: int) -> Dictionary:
	for unit: Dictionary in player_board:
		if int(unit.get("uid", -1)) == uid:
			return unit
	for unit: Dictionary in enemy_board:
		if int(unit.get("uid", -1)) == uid:
			return unit
	return {}


func clear_combat_log() -> void:
	combat_log.clear()

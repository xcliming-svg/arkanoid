extends RefCounted
## Static reference data: demo/index.html L1838; UI-provider rules, not final gameplay.
const ROOT_ARTWORK: Texture2D = preload("res://assets/ui/approved/skill_icons/root.png")
const NODES: Array[Dictionary] = [
	{
		"id": "attack",
		"cat": "common",
		"req": [],
		"stage": 1,
		"major": false,
		"group": "attack",
		"max": 5,
		"extra": 2,
		"reqLevels": {},
		"name_key": "P6_SKILL_attack_NAME",
		"desc_key": "P6_SKILL_attack_DESC",
		"applies_key": "P6_SKILL_attack_APPLIES",
		"growth_key": "P6_SKILL_attack_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/attack.png")
	},
	{
		"id": "rate",
		"cat": "common",
		"req": [],
		"stage": 1,
		"major": false,
		"group": "attack",
		"max": 5,
		"extra": 2,
		"reqLevels": {},
		"name_key": "P6_SKILL_rate_NAME",
		"desc_key": "P6_SKILL_rate_DESC",
		"applies_key": "P6_SKILL_rate_APPLIES",
		"growth_key": "P6_SKILL_rate_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/rate.png")
	},
	{
		"id": "crit",
		"cat": "physical",
		"req": [
			"attack"
		],
		"stage": 2,
		"major": false,
		"group": "attack",
		"max": 5,
		"extra": 2,
		"reqLevels": {
			"attack": 1
		},
		"name_key": "P6_SKILL_crit_NAME",
		"desc_key": "P6_SKILL_crit_DESC",
		"applies_key": "P6_SKILL_crit_APPLIES",
		"growth_key": "P6_SKILL_crit_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/crit.png")
	},
	{
		"id": "size",
		"cat": "common",
		"req": [
			"attack"
		],
		"stage": 2,
		"major": false,
		"group": "attack",
		"max": 5,
		"extra": 3,
		"reqLevels": {
			"attack": 1
		},
		"name_key": "P6_SKILL_size_NAME",
		"desc_key": "P6_SKILL_size_DESC",
		"applies_key": "P6_SKILL_size_APPLIES",
		"growth_key": "P6_SKILL_size_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/size.png")
	},
	{
		"id": "speed",
		"cat": "common",
		"req": [
			"rate"
		],
		"stage": 2,
		"major": false,
		"group": "attack",
		"max": 5,
		"extra": 2,
		"reqLevels": {
			"rate": 1
		},
		"name_key": "P6_SKILL_speed_NAME",
		"desc_key": "P6_SKILL_speed_DESC",
		"applies_key": "P6_SKILL_speed_APPLIES",
		"growth_key": "P6_SKILL_speed_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/speed.png")
	},
	{
		"id": "count",
		"cat": "common",
		"req": [
			"rate"
		],
		"stage": 2,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 2,
		"reqLevels": {
			"rate": 1
		},
		"name_key": "P6_SKILL_count_NAME",
		"desc_key": "P6_SKILL_count_DESC",
		"applies_key": "P6_SKILL_count_APPLIES",
		"growth_key": "P6_SKILL_count_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/count.png")
	},
	{
		"id": "coin",
		"cat": "economy",
		"req": [],
		"stage": 1,
		"major": false,
		"group": "economy",
		"max": 5,
		"extra": 1,
		"reqLevels": {},
		"name_key": "P6_SKILL_coin_NAME",
		"desc_key": "P6_SKILL_coin_DESC",
		"applies_key": "P6_SKILL_coin_APPLIES",
		"growth_key": "P6_SKILL_coin_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/coin.png")
	},
	{
		"id": "critd",
		"cat": "physical",
		"req": [
			"crit"
		],
		"stage": 3,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 0,
		"reqLevels": {
			"crit": 1
		},
		"name_key": "P6_SKILL_critd_NAME",
		"desc_key": "P6_SKILL_critd_DESC",
		"applies_key": "P6_SKILL_critd_APPLIES",
		"growth_key": "P6_SKILL_critd_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/critd.png")
	},
	{
		"id": "knock",
		"cat": "physical",
		"req": [
			"size"
		],
		"stage": 3,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 2,
		"reqLevels": {
			"size": 1
		},
		"name_key": "P6_SKILL_knock_NAME",
		"desc_key": "P6_SKILL_knock_DESC",
		"applies_key": "P6_SKILL_knock_APPLIES",
		"growth_key": "P6_SKILL_knock_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/knock.png")
	},
	{
		"id": "frag",
		"cat": "common",
		"req": [
			"size"
		],
		"stage": 3,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 2,
		"reqLevels": {
			"size": 1
		},
		"name_key": "P6_SKILL_frag_NAME",
		"desc_key": "P6_SKILL_frag_DESC",
		"applies_key": "P6_SKILL_frag_APPLIES",
		"growth_key": "P6_SKILL_frag_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/frag.png")
	},
	{
		"id": "split",
		"cat": "common",
		"req": [
			"size"
		],
		"stage": 3,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 1,
		"reqLevels": {
			"size": 1
		},
		"name_key": "P6_SKILL_split_NAME",
		"desc_key": "P6_SKILL_split_DESC",
		"applies_key": "P6_SKILL_split_APPLIES",
		"growth_key": "P6_SKILL_split_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/split.png")
	},
	{
		"id": "pierce",
		"cat": "common",
		"req": [
			"speed"
		],
		"stage": 3,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 2,
		"reqLevels": {
			"speed": 1
		},
		"name_key": "P6_SKILL_pierce_NAME",
		"desc_key": "P6_SKILL_pierce_DESC",
		"applies_key": "P6_SKILL_pierce_APPLIES",
		"growth_key": "P6_SKILL_pierce_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/pierce.png")
	},
	{
		"id": "life",
		"cat": "common",
		"req": [
			"speed"
		],
		"stage": 3,
		"major": false,
		"group": "attack",
		"max": 5,
		"extra": 2,
		"reqLevels": {
			"speed": 1
		},
		"name_key": "P6_SKILL_life_NAME",
		"desc_key": "P6_SKILL_life_DESC",
		"applies_key": "P6_SKILL_life_APPLIES",
		"growth_key": "P6_SKILL_life_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/life.png")
	},
	{
		"id": "bomb",
		"cat": "physical",
		"req": [
			"size",
			"speed"
		],
		"stage": 3,
		"major": true,
		"group": "attack",
		"max": 5,
		"extra": 2,
		"reqLevels": {
			"size": 1,
			"speed": 1
		},
		"name_key": "P6_SKILL_bomb_NAME",
		"desc_key": "P6_SKILL_bomb_DESC",
		"applies_key": "P6_SKILL_bomb_APPLIES",
		"growth_key": "P6_SKILL_bomb_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/bomb.png")
	},
	{
		"id": "fire",
		"cat": "fire",
		"req": [
			"size",
			"speed"
		],
		"stage": 3,
		"major": true,
		"group": "attack",
		"max": 1,
		"extra": 0,
		"reqLevels": {
			"size": 1,
			"speed": 1
		},
		"name_key": "P6_SKILL_fire_NAME",
		"desc_key": "P6_SKILL_fire_DESC",
		"applies_key": "P6_SKILL_fire_APPLIES",
		"growth_key": "P6_SKILL_fire_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/fire.png")
	},
	{
		"id": "ice",
		"cat": "ice",
		"req": [
			"size",
			"speed"
		],
		"stage": 3,
		"major": true,
		"group": "attack",
		"max": 1,
		"extra": 0,
		"reqLevels": {
			"size": 1,
			"speed": 1
		},
		"name_key": "P6_SKILL_ice_NAME",
		"desc_key": "P6_SKILL_ice_DESC",
		"applies_key": "P6_SKILL_ice_APPLIES",
		"growth_key": "P6_SKILL_ice_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/ice.png")
	},
	{
		"id": "fragp",
		"cat": "common",
		"req": [
			"frag",
			"pierce"
		],
		"stage": 4,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 1,
		"reqLevels": {
			"frag": 2,
			"pierce": 1
		},
		"name_key": "P6_SKILL_fragp_NAME",
		"desc_key": "P6_SKILL_fragp_DESC",
		"applies_key": "P6_SKILL_fragp_APPLIES",
		"growth_key": "P6_SKILL_fragp_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/fragp.png")
	},
	{
		"id": "resplit",
		"cat": "common",
		"req": [
			"split"
		],
		"stage": 4,
		"major": false,
		"group": "attack",
		"max": 1,
		"extra": 0,
		"reqLevels": {
			"split": 2
		},
		"name_key": "P6_SKILL_resplit_NAME",
		"desc_key": "P6_SKILL_resplit_DESC",
		"applies_key": "P6_SKILL_resplit_APPLIES",
		"growth_key": "P6_SKILL_resplit_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/resplit.png")
	},
	{
		"id": "aux",
		"cat": "aux",
		"req": [
			"count",
			"life"
		],
		"stage": 4,
		"major": true,
		"group": "attack",
		"max": 1,
		"extra": 0,
		"reqLevels": {
			"count": 1,
			"life": 1
		},
		"name_key": "P6_SKILL_aux_NAME",
		"desc_key": "P6_SKILL_aux_DESC",
		"applies_key": "P6_SKILL_aux_APPLIES",
		"growth_key": "P6_SKILL_aux_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/aux_skill.png")
	},
	{
		"id": "burn",
		"cat": "fire",
		"req": [
			"fire"
		],
		"stage": 4,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 0,
		"reqLevels": {
			"fire": 1
		},
		"name_key": "P6_SKILL_burn_NAME",
		"desc_key": "P6_SKILL_burn_DESC",
		"applies_key": "P6_SKILL_burn_APPLIES",
		"growth_key": "P6_SKILL_burn_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/burn.png")
	},
	{
		"id": "firefrag",
		"cat": "fire",
		"req": [
			"fire",
			"frag"
		],
		"stage": 4,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 2,
		"reqLevels": {
			"fire": 1,
			"frag": 1
		},
		"name_key": "P6_SKILL_firefrag_NAME",
		"desc_key": "P6_SKILL_firefrag_DESC",
		"applies_key": "P6_SKILL_firefrag_APPLIES",
		"growth_key": "P6_SKILL_firefrag_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/firefrag.png")
	},
	{
		"id": "slow",
		"cat": "ice",
		"req": [
			"ice"
		],
		"stage": 4,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 0,
		"reqLevels": {
			"ice": 1
		},
		"name_key": "P6_SKILL_slow_NAME",
		"desc_key": "P6_SKILL_slow_DESC",
		"applies_key": "P6_SKILL_slow_APPLIES",
		"growth_key": "P6_SKILL_slow_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/slow.png")
	},
	{
		"id": "icicle",
		"cat": "ice",
		"req": [
			"frost",
			"frag"
		],
		"stage": 6,
		"major": true,
		"group": "attack",
		"max": 5,
		"extra": 3,
		"reqLevels": {
			"frost": 1,
			"frag": 1
		},
		"name_key": "P6_SKILL_icicle_NAME",
		"desc_key": "P6_SKILL_icicle_DESC",
		"applies_key": "P6_SKILL_icicle_APPLIES",
		"growth_key": "P6_SKILL_icicle_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/icicle.png")
	},
	{
		"id": "def",
		"cat": "defense",
		"req": [],
		"stage": 1,
		"major": false,
		"group": "defense",
		"max": 5,
		"extra": 2,
		"reqLevels": {},
		"name_key": "P6_SKILL_def_NAME",
		"desc_key": "P6_SKILL_def_DESC",
		"applies_key": "P6_SKILL_def_APPLIES",
		"growth_key": "P6_SKILL_def_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/def.png")
	},
	{
		"id": "field",
		"cat": "fire",
		"req": [
			"burn"
		],
		"stage": 5,
		"major": false,
		"group": "attack",
		"max": 5,
		"extra": 3,
		"reqLevels": {
			"burn": 2
		},
		"name_key": "P6_SKILL_field_NAME",
		"desc_key": "P6_SKILL_field_DESC",
		"applies_key": "P6_SKILL_field_APPLIES",
		"growth_key": "P6_SKILL_field_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/field.png")
	},
	{
		"id": "frost",
		"cat": "ice",
		"req": [
			"slow"
		],
		"stage": 5,
		"major": false,
		"group": "attack",
		"max": 3,
		"extra": 2,
		"reqLevels": {
			"slow": 1
		},
		"name_key": "P6_SKILL_frost_NAME",
		"desc_key": "P6_SKILL_frost_DESC",
		"applies_key": "P6_SKILL_frost_APPLIES",
		"growth_key": "P6_SKILL_frost_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/frost.png")
	},
	{
		"id": "repair",
		"cat": "defense",
		"req": [
			"def"
		],
		"stage": 2,
		"major": false,
		"group": "defense",
		"max": 5,
		"extra": 2,
		"reqLevels": {
			"def": 1
		},
		"name_key": "P6_SKILL_repair_NAME",
		"desc_key": "P6_SKILL_repair_DESC",
		"applies_key": "P6_SKILL_repair_APPLIES",
		"growth_key": "P6_SKILL_repair_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/repair.png")
	},
	{
		"id": "shield",
		"cat": "defense",
		"req": [
			"def"
		],
		"stage": 2,
		"major": false,
		"group": "defense",
		"max": 3,
		"extra": 0,
		"reqLevels": {
			"def": 1
		},
		"name_key": "P6_SKILL_shield_NAME",
		"desc_key": "P6_SKILL_shield_DESC",
		"applies_key": "P6_SKILL_shield_APPLIES",
		"growth_key": "P6_SKILL_shield_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/shield.png")
	},
	{
		"id": "wallUnlock",
		"cat": "wall",
		"req": [
			"def"
		],
		"stage": 2,
		"major": true,
		"group": "defense",
		"max": 1,
		"extra": 0,
		"reqLevels": {
			"def": 1
		},
		"name_key": "P6_SKILL_wallUnlock_NAME",
		"desc_key": "P6_SKILL_wallUnlock_DESC",
		"applies_key": "P6_SKILL_wallUnlock_APPLIES",
		"growth_key": "P6_SKILL_wallUnlock_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/wall_unlock.png")
	},
	{
		"id": "wall",
		"cat": "wall",
		"req": [
			"wallUnlock"
		],
		"stage": 2,
		"major": false,
		"group": "defense",
		"max": 5,
		"extra": 2,
		"reqLevels": {
			"wallUnlock": 1
		},
		"name_key": "P6_SKILL_wall_NAME",
		"desc_key": "P6_SKILL_wall_DESC",
		"applies_key": "P6_SKILL_wall_APPLIES",
		"growth_key": "P6_SKILL_wall_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/wall.png")
	},
	{
		"id": "wallpass",
		"cat": "wall",
		"req": [
			"wall"
		],
		"stage": 3,
		"major": false,
		"group": "defense",
		"max": 3,
		"extra": 0,
		"reqLevels": {
			"wall": 1
		},
		"name_key": "P6_SKILL_wallpass_NAME",
		"desc_key": "P6_SKILL_wallpass_DESC",
		"applies_key": "P6_SKILL_wallpass_APPLIES",
		"growth_key": "P6_SKILL_wallpass_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/wallpass.png")
	},
	{
		"id": "coinpass",
		"cat": "economy",
		"req": [
			"wallpass",
			"coin"
		],
		"stage": 4,
		"major": false,
		"group": "economy",
		"max": 3,
		"extra": 0,
		"reqLevels": {
			"wallpass": 1,
			"coin": 1
		},
		"name_key": "P6_SKILL_coinpass_NAME",
		"desc_key": "P6_SKILL_coinpass_DESC",
		"applies_key": "P6_SKILL_coinpass_APPLIES",
		"growth_key": "P6_SKILL_coinpass_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/coinpass.png")
	},
	{
		"id": "chainbomb",
		"cat": "physical",
		"req": [
			"bomb"
		],
		"stage": 4,
		"major": true,
		"group": "attack",
		"max": 5,
		"extra": 3,
		"reqLevels": {
			"bomb": 2
		},
		"name_key": "P6_SKILL_chainbomb_NAME",
		"desc_key": "P6_SKILL_chainbomb_DESC",
		"applies_key": "P6_SKILL_chainbomb_APPLIES",
		"growth_key": "P6_SKILL_chainbomb_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/chainbomb.png")
	},
	{
		"id": "auxexpand",
		"cat": "aux",
		"req": [
			"aux"
		],
		"stage": 5,
		"major": true,
		"group": "attack",
		"max": 1,
		"extra": 0,
		"reqLevels": {
			"aux": 1
		},
		"name_key": "P6_SKILL_auxexpand_NAME",
		"desc_key": "P6_SKILL_auxexpand_DESC",
		"applies_key": "P6_SKILL_auxexpand_APPLIES",
		"growth_key": "P6_SKILL_auxexpand_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/auxexpand.png")
	},
	{
		"id": "emergency",
		"cat": "defense",
		"req": [
			"repair"
		],
		"stage": 3,
		"major": false,
		"group": "defense",
		"max": 3,
		"extra": 0,
		"reqLevels": {
			"repair": 1
		},
		"name_key": "P6_SKILL_emergency_NAME",
		"desc_key": "P6_SKILL_emergency_DESC",
		"applies_key": "P6_SKILL_emergency_APPLIES",
		"growth_key": "P6_SKILL_emergency_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/emergency.png")
	},
	{
		"id": "heart",
		"cat": "economy",
		"req": [],
		"stage": 1,
		"major": false,
		"group": "economy",
		"max": 5,
		"extra": 2,
		"reqLevels": {},
		"name_key": "P6_SKILL_heart_NAME",
		"desc_key": "P6_SKILL_heart_DESC",
		"applies_key": "P6_SKILL_heart_APPLIES",
		"growth_key": "P6_SKILL_heart_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/heart.png")
	},
	{
		"id": "wideShield",
		"cat": "defense",
		"req": [
			"shield"
		],
		"stage": 3,
		"major": false,
		"group": "defense",
		"max": 5,
		"extra": 2,
		"reqLevels": {
			"shield": 2
		},
		"name_key": "P6_SKILL_wideShield_NAME",
		"desc_key": "P6_SKILL_wideShield_DESC",
		"applies_key": "P6_SKILL_wideShield_APPLIES",
		"growth_key": "P6_SKILL_wideShield_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/wide_shield.png")
	},
	{
		"id": "coinfountain",
		"cat": "economy",
		"req": [
			"coinpass"
		],
		"stage": 5,
		"major": false,
		"group": "economy",
		"max": 5,
		"extra": 0,
		"reqLevels": {
			"coinpass": 1
		},
		"name_key": "P6_SKILL_coinfountain_NAME",
		"desc_key": "P6_SKILL_coinfountain_DESC",
		"applies_key": "P6_SKILL_coinfountain_APPLIES",
		"growth_key": "P6_SKILL_coinfountain_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/coinfountain.png")
	},
	{
		"id": "wallknock",
		"cat": "wall",
		"req": [
			"wall",
			"knock"
		],
		"stage": 4,
		"major": false,
		"group": "defense",
		"max": 3,
		"extra": 2,
		"reqLevels": {
			"wall": 1,
			"knock": 1
		},
		"name_key": "P6_SKILL_wallknock_NAME",
		"desc_key": "P6_SKILL_wallknock_DESC",
		"applies_key": "P6_SKILL_wallknock_APPLIES",
		"growth_key": "P6_SKILL_wallknock_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/wallknock.png")
	},
	{
		"id": "wallheal",
		"cat": "wall",
		"req": [
			"wall",
			"heart"
		],
		"stage": 3,
		"major": false,
		"group": "defense",
		"max": 3,
		"extra": 0,
		"reqLevels": {
			"wall": 1,
			"heart": 1
		},
		"name_key": "P6_SKILL_wallheal_NAME",
		"desc_key": "P6_SKILL_wallheal_DESC",
		"applies_key": "P6_SKILL_wallheal_APPLIES",
		"growth_key": "P6_SKILL_wallheal_GROWTH",
		"artwork": preload("res://assets/ui/approved/skill_icons/wallheal.png")
	}
]

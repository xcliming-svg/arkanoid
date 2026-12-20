"""Generate the strict Draft 2020-12 schema from the V3 content contract.

No third-party package is needed to generate it. Use a Draft202012Validator
(or the Godot schema subset evaluator) to validate a concrete document.
"""
from __future__ import annotations

import json
from pathlib import Path

D = {}

def ref(name):
    return {"$ref": "#/$defs/" + name}

def obj(required, optional=None):
    optional = optional or {}
    return {"type": "object", "properties": {**required, **optional},
            "required": list(required), "additionalProperties": False}

def arr(item, minimum=0, maximum=None, unique=False):
    return {"type": "array", "items": item, "minItems": minimum,
            **({"maxItems": maximum} if maximum is not None else {}),
            **({"uniqueItems": True} if unique else {})}

def integer(lo=0, hi=1_000_000_000):
    return {"type": "integer", "minimum": lo, "maximum": hi}

def number(lo=0, hi=1_000_000_000):
    return {"type": "number", "minimum": lo, "maximum": hi}

def enum(*values):
    return {"enum": list(values)}

def nullable(s):
    return {"anyOf": [s, {"type": "null"}]}

def constant(v):
    return {"const": v}

def registry(item):
    return {"type": "object", "propertyNames": ref("id"), "additionalProperties": item}

ID = ref("id")
IDS = arr(ID, unique=True)
STR = {"type": "string", "minLength": 1}
BOOL = {"type": "boolean"}
NUM = number()
POS = number(0.000001)
INT = integer()
COUNT = integer(1, 100_000)
PCT = number(0, 100)
PAIR = arr(number(-100_000, 100_000), 2, 2)
CELL_PAIR = arr(integer(-100_000, 100_000), 2, 2)
TIME = NUM
DUR = nullable(TIME)
ANGLES = arr(number(-89.99, 89.99), 0, 64)
CHANNEL = enum("attack", "movement", "support", "phase")
ROLE = enum("regular", "elite", "miniboss", "boss_body", "dedicated_guard", "reinforcement")
CANCEL = arr(enum("death", "stop", "transition", "settlement"), unique=True)
ATTR = enum("move_speed_mult", "attack_damage_mult", "incoming_damage_mult",
            "attack_period_mult", "front_protection_mult")
D["id"] = {"type": "string", "pattern": "^(?:[a-z][a-z0-9_]*|[0-9]+)$", "minLength": 1, "maxLength": 128}
D["meta"] = obj({"schema_version": constant(3), "content_revision": STR,
                 "profile": enum("production", "fixture"), "tick_hz": constant(60)}, {"description": STR})
D["campaign"] = obj({"stage_order": arr(COUNT, 1, unique=True),
                     "expected_enemy_ids": arr(ID, 1, unique=True),
                     "boss_per_stage": constant(1)})
D["rules"] = obj({
    "grid_px": constant(32), "field_safe_zone_px": constant(64),
    "primary_lane_min_px": integer(64), "cross_lane_min_px": integer(32),
    "clock": obj({"normal": constant("countdown"), "boss": constant("elapsed"),
                  "boss_time_limit_s": constant(None), "normal_end": constant("enter_boss"),
                  "boss_end": constant("body_defeated"), "castle_death_priority": constant(True)}),
    "transition": obj({k: constant(True) for k in (
        "clear_normal_units", "clear_normal_pending", "clear_projectiles",
        "preserve_player_state", "preserve_earned_drops", "clear_boss_adds_on_victory")} |
        {"settlement_max_ticks": constant(90)}),
    "limits": obj({"max_pending_per_admission_group": COUNT, "max_actions_per_unit_tick": COUNT,
                   "max_event_chain_depth": integer(1, 128), "max_events_per_tick": COUNT,
                   "max_projectile_generation": integer(0, 8), "max_spawn_generation": integer(0, 8)}),
    "seed_policy": obj({"mode": constant("campaign_seed"), "persist_on_retry": constant(True)})
})
D["arena"] = obj({"width_px": COUNT, "wall_top_px": COUNT, "stop_y_px": COUNT, "blockade_y_px": COUNT,
                  "lanes": registry(obj({"x_cell": INT, "width_cells": COUNT}))},
                 {"melee_windup_limit": obj({"lane_px": COUNT, "max_windups": COUNT})})
D["selector"] = obj({"scope": enum("self", "own_squad", "same_encounter", "team", "dedicated_guards", "boss_body")},
    {"tags_all": IDS, "tags_any": IDS, "exclude_tags": IDS, "variant_ids": IDS,
     "radius_px": POS, "max_targets": COUNT,
     "sort": enum("nearest", "lowest_hp_ratio", "highest_hp_ratio", "frontmost", "stable_id"),
     "exclude_self": BOOL, "include_boss_body": BOOL, "include_full_hp": BOOL})

def tagged(tag, cases):
    return {"oneOf": [obj({tag: constant(key), **fields}, extra) for key, fields, extra in cases]}

def case(name, req=None, opt=None):
    return (name, req or {}, opt or {})

D["condition"] = tagged("op", [
    case("always"), case("all", {"conditions": arr(ref("condition"), 1)}),
    case("any", {"conditions": arr(ref("condition"), 1)}), case("not", {"condition": ref("condition")}),
    case("hp_pct_lte", {"value": PCT}), case("hp_pct_gt", {"value": PCT}),
    case("at_attack_range"), case("at_front_limit"), case("phase_is", {"phase_id": ID}),
    case("guard_link_active", {"link_id": ID}),
    case("alive_count_gte", {"selector": ref("selector"), "value": INT}),
    case("alive_count_lte", {"selector": ref("selector"), "value": INT}),
    case("has_effect", {"effect_id": ID}), case("lacks_effect", {"effect_id": ID}),
    case("occurrence_mod", {"modulus": COUNT, "remainder": INT}),
    case("attack_count_mod", {"modulus": COUNT, "remainder": INT, "phase_only": BOOL}),
    case("guard_alive_count_lte", {"link_id": ID, "value": INT})
])
D["projectile"] = obj({"speed_px_s": POS, "radius_px": POS, "trajectory": obj({"kind": constant("straight")}),
    "lifetime_s": POS, "interceptable_by_ball": BOOL, "pierce_count": constant(0),
    "split": nullable(obj({"at_fraction": number(0.000001, 0.999999), "child_projectile_id": ID,
                           "child_angles_deg": arr(number(-89.99, 89.99), 2, 64), "child_damage_mult": POS}))})
STACK = obj({"group": ID, "policy": enum("independent", "no_stack", "refresh", "replace_stronger", "stack_capped"),
             "max_stacks": COUNT})
def amount(*basis):
    return obj({"basis": enum(*basis), "value": NUM})
EF = {"duration_s": DUR, "stacking": STACK, "allow_boss_body": BOOL}
EFOPT = {"apply_to": enum("impacted_enemy", "castle_player_bridge")}
D["effect"] = tagged("kind", [
    case("heal", EF | {"amount": amount("target_max_hp_pct", "flat")}, EFOPT),
    case("barrier", EF | {"amount": amount("target_max_hp_pct", "flat"), "barrier_kind": enum("temporary", "all")}, EFOPT),
    case("stat_modifier", EF | {"amount": amount("multiplier", "flat"), "attribute": ATTR}, EFOPT),
    case("status", EF | {"amount": amount("flat"), "status_id": enum("slow", "stop", "base_launch_delay")}, EFOPT),
    case("damage", EF | {"amount": amount("flat", "target_max_hp_pct"), "damage_type": ID}, EFOPT)
])
ATTACK = {"damage": obj({"amount": NUM, "type": ID}), "target": obj({"kind": constant("castle")}),
          "range_px": POS, "windup_s": POS, "period_s": POS,
          "on_hit_effect_ids": IDS, "cancel_on": CANCEL, "priority": INT, "channel": constant("attack")}
ATTACK_OPT = {"condition": ref("condition"), "sequence_ability_id": ID}
D["attack"] = tagged("kind", [
    case("melee", ATTACK | {"projectile_id": constant(None), "angles_deg": arr(NUM, 0, 0)}, ATTACK_OPT),
    case("projectile", ATTACK | {"projectile_id": ID, "angles_deg": arr(number(-89.99, 89.99), 1, 64)},
         ATTACK_OPT | {"origin_offsets_px": arr(PAIR, 1, 64)})
])
D["movement_step"] = tagged("op", [
    case("advance", {"speed_mult": POS, "until": ref("condition")}, {"duration_s": POS}),
    case("hold", {"duration_s": nullable(POS)}),
    case("waypoint", {"offset_cells": CELL_PAIR, "speed_mult": POS, "hold_s": TIME}, {"travel_s": POS, "axis": enum("both","x","y"), "drift_y_mult": number(0,2)}),
    case("ping_pong", {"axis": enum("x", "y"), "amplitude_px": POS, "period_s": POS,
                       "speed_mult": POS, "cycles": COUNT}, {"waveform":enum("sine","out_and_back")}),
    case("follow_allies", {"selector": ref("selector"), "desired_offset_px": PAIR, "max_speed_mult": POS}),
    case("charge", {"distance_px": POS, "warning_s": POS, "duration_s": POS, "recover_s": TIME},
         {"return_s": TIME, "repeat_count": COUNT})
])
D["movement"] = obj({"base_mult": POS, "loop": BOOL, "steps": arr(ref("movement_step"), 1, 128)}, {"loop_anchor":enum("initial","current"),"start_delay_s":TIME})
D["trigger"] = tagged("event", [
    *[case(name) for name in ("manual", "on_enter", "on_hit", "on_death", "on_attack_due",
                              "on_attack_end", "on_move_end", "on_squad_break")],
    case("interval", {"interval_s": POS, "start_delay_s": TIME}),
    case("hp_cross_down", {"threshold_pct": PCT}),
    case("every_n_hits", {"count": COUNT, "reset_on_phase_change": BOOL, "ignore_while_effect_ids": IDS}),
    case("every_n_attacks", {"count": COUNT}),
    *[case(name, {"link_id": ID}) for name in ("on_guard_link_broken","on_guard_member_death","on_guard_return")],
    case("on_barrier_break", {"barrier_kind": enum("temporary", "all", "front")})
])
D["volley"] = obj({"id": ID, "source_selector": ref("selector"), "attack_id": ID,
    "delay_after_previous_s": TIME, "range_policy": enum("own", "boss_body"),
    "freeze_origin": BOOL, "cancel_on_missing_source": BOOL},
    {"condition": ref("condition"), "angle_override_deg": ANGLES,
     "origin_offsets_px": arr(PAIR, 1, 64), "on_hit_effect_ids": IDS})
D["action"] = tagged("op", [
    *[case(name, {"effect_id": ID, "target": ref("selector")}) for name in ("apply_effect", "remove_effect")],
    case("set_modifier", {"key": ID, "attribute": ATTR, "value": NUM, "duration_s": DUR}),
    case("clear_modifier", {"key": ID}), case("attack", {"attack_id": ID}),
    case("volley_sequence", {"volleys": arr(ref("volley"), 1, 32), "cycle_anchor": ID}),
    case("dash", {"direction": PAIR, "distance_px": POS, "warning_s": TIME, "duration_s": POS},
         {"return_s": TIME, "repeat_count": COUNT}),
    case("move_override", {"movement_id": ID, "duration_s": POS}),
    case("hold", {"duration_s": POS}),
    case("spawn_encounter", {"encounter_id": ID}),
    case("spawn_boss_relative", {"enemy_id": ID,"variant_id": ID,"offsets_px": arr(PAIR, 1, 32),"ttl_s": DUR}),
    case("spawn_children", {"enemy_id": ID,"variant_id": ID,"count": COUNT,"placement": constant("parent_slots")}),
    case("wait", {"duration_s": POS}),
    case("emit_signal", {"signal_id": enum("on_squad_break", "on_move_end", "on_attack_end",
          "on_guard_link_broken", "on_guard_member_death", "on_guard_return", "on_barrier_break")})
])
D["ability"] = obj({"trigger": ref("trigger"), "condition": ref("condition"),
    "channel": CHANNEL, "priority": INT, "cooldown_s": TIME, "max_uses": nullable(COUNT),
    "cancel_on": CANCEL, "actions": arr(ref("action"), 1, 128)})
D["reward"] = obj({"coin_mode": enum("stage_scaled", "fixed", "none"),
                  "heart_policy": enum("existing_normal", "existing_boss", "none"),
                  "eligible_causes": arr(enum("damage", "boss_victory"), unique=True),
                  "grant_once": constant(True)})
D["presentation"] = obj({"sprite_source": {"anyOf":[constant("existing_enemy_catalog"), {"type":"string","pattern":"^catalog_(?:[1-9]|[1-4][0-9])$"}]}, "telegraph_id": ID,
                         "sound_id": nullable(ID), "show_local_hp": enum("on_hit", "boss_hud", "never")})
STATS = {"hp": POS, "size_px": COUNT, "move_speed_px_s": NUM,
         "barrier": obj({"kind": enum("none", "front", "all"), "hp": NUM}),
         "resist_pct": registry(PCT)}
D["stats"] = obj(STATS)
D["stats_patch"] = obj({}, STATS)
PATCH = {"replace_attack_ids": IDS, "replace_ability_ids": IDS, "movement_id": ID,
         "reward_patch": obj({"coin_base": INT})}
D["variant"] = obj({"role": ROLE, "stats_patch": ref("stats_patch"),
                    "inherit_attacks": BOOL,"inherit_abilities": BOOL,"reward_profile_id": ID,
                    "presentation_id": ID}, PATCH)
D["enemy"] = obj({"name": STR,"first_stage": COUNT,"tags": IDS,
    "allowed_variants": arr(ID, 1, unique=True),"stats": ref("stats"),"attack_ids": IDS,
    "movement_id": ID,"ability_ids": IDS,"reward":obj({"profile_id": ID,"coin_base": INT}),"presentation_id": ID},
    {"variant_unlocks":registry(obj({"min_stage":COUNT,"allowed_phase":arr(enum("normal","boss"),1,unique=True)}))})
D["formation"] = tagged("mode", [
    case("explicit_slots", {"slots":arr(obj({"x_cell":number(-1000,1000),"y_cell":NUM,"role":ID}),1), "mirror":BOOL}),
    case("row_grid", {"columns":{"anyOf":[COUNT,constant("lane_fit")]},"row_roles":arr(ID,1,128)}, {"mirror":constant(False)})
])
D["squad"] = obj({"formation_id":ID,"movement_id":ID,"speed_mult":POS,
    "members_by_role":registry(arr(obj({"enemy_id":ID,"variant_id":ID,"count":{"anyOf":[COUNT,constant("fill")]}},
                                        {"movement_id":ID,"speed_mult":number(.1,3),"phase_offset_s":TIME}),1)),
    "break_rule":obj({"survivor_ratio_lte":number(0,1),"frontline_lost":BOOL,"mode":constant("individual")},
                     {"link_id":ID,"on_break_ability_ids":IDS})},
    {"reform_rule":obj({"front_remaining_ratio_lte":number(0,1),"delay_s":TIME,"roles":IDS,"speed_mult":number(.1,3),"movement_id":ID})})
D["encounter"] = obj({"squad_instances":arr(obj({"id":ID,"squad_id":ID,"lane_id":ID,
    "anchor":enum("top_center","top_left","top_right"),"offset_cells":CELL_PAIR,"admission_group":ID},
    {"phase_offset_s":TIME,"mirror_of":ID,"path_override_id":ID,"tactical_tag":STR}),1),
    "tactical_tags":arr(STR,unique=True)})
D["event"] = obj({"id":ID,"clock":enum("normal_elapsed","boss_elapsed"),"at_s":TIME,
    "repeat_every_s":nullable(POS),"until_s":nullable(TIME),"max_runs":nullable(COUNT),
    "encounter_id":ID,"priority":INT,"ttl_s":TIME,"overflow":enum("wait_then_expire","required_report"),
    "tags":IDS,"learn_ids":IDS},{"condition":ref("condition"),
    "alternatives":arr(obj({"condition":ref("condition"),"encounter_id":ID}),1),
    "weighted_choices":arr(obj({"encounter_id":ID,"weight":POS}),1)})
D["boss"] = obj({"body":obj({"enemy_id":ID,"variant_id":constant("boss"),"anchor":constant("top_center")}),
    "initial_guards":arr(obj({"id":ID,"enemy_id":ID,"variant_id":constant("boss_guard"),"offset_px":PAIR,"link_id":ID},
        {"movement_id":ID,"follow_body":BOOL,"side_sign":enum(-1,1)})),
    "guard_links":arr(obj({"id":ID,"member_ids":arr(ID,1,unique=True),
        "active_when":enum("all_alive","any_alive"),"respawn":constant(False)})),
    "phases":arr(obj({"id":ID,"hp_pct_lte":PCT,"on_enter_ability_ids":IDS},
        {"replace_attack_ids":IDS,"replace_ability_ids":IDS,"movement_id":ID,"on_exit_ability_ids":IDS}),1),
    "initial_encounter_ids":IDS,"reinforcement_events":arr(ref("event")),
    "reinforcement_limits":obj({"max_alive_units":INT,"max_alive_cells":INT,"max_pending_groups":COUNT,
                               "include_dedicated_guards":BOOL}),"victory":constant("body_defeated")})
D["difficulty"] = obj({"mode":constant("fixed"),"hp_mult":POS,"damage_mult":POS,"speed_mult":POS,"reward_mult":POS})
D["stage"] = obj({"id":COUNT,"arena_profile_id":ID,"normal_duration_s":COUNT,"boss_profile_id":ID,
    "difficulty_profile_id":ID,"reference":obj({"attack":POS,"castle_hp":POS}),
    "movement_base_px_s":POS,"bullet_limit":COUNT,"normal_coin_scale":NUM,
    "density_budget":obj({"initial_cells":INT,"window_target_pct":PCT,"peak_target_pct":PCT,"soft_cap_pct":PCT}, {"required_lookahead_s":number(0,600)}),
    "stat_overrides":arr(obj({"enemy_id":ID,"variant_id":ID,"stats_patch":ref("stats_patch")},PATCH)),
    "normal_events":arr(ref("event"),1)})
D["qa"] = obj({"allow_production":BOOL},{"notes":arr(STR),"expected_events":IDS})

ROOT = {"meta":ref("meta"),"campaign":ref("campaign"),"rules":ref("rules"),
        "damage_types":registry(obj({})), "stages":arr(ref("stage"),1), "qa":ref("qa")}
for key, definition in {
    "arena_profiles":"arena","projectiles":"projectile","effects":"effect","attacks":"attack",
    "movements":"movement","abilities":"ability","reward_profiles":"reward","presentation_profiles":"presentation",
    "variants":"variant","enemies":"enemy","formations":"formation","squads":"squad","encounters":"encounter",
    "boss_profiles":"boss","difficulty_profiles":"difficulty"}.items():
    ROOT[key] = registry(ref(definition))

SCHEMA = {"$schema":"https://json-schema.org/draft/2020-12/schema",
          "title":"Arkanoid Campaign V3", **obj(ROOT), "$defs":D}

if __name__ == "__main__":
    output = Path(__file__).resolve().parents[1] / "docs/arkanoid_campaign_v3.schema.json"
    output.write_text(json.dumps(SCHEMA, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")


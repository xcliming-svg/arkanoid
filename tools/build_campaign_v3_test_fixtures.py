"""Create independent, non-production T1 and 1225-cell stress fixtures."""
from __future__ import annotations
import argparse
import copy
from pathlib import Path
from convert_campaign_v2 import read_json,dump

def t1(source):
    r=copy.deepcopy(source)
    r["meta"]["content_revision"]="t1_new_enemy_fixture"
    r["presentation_profiles"]["fixture_sprite"]={**r["presentation_profiles"]["monster_default"],"sprite_source":"catalog_2"}
    r["variants"]["fixture_regular"]={**r["variants"]["normal"],"presentation_id":"fixture_sprite"}
    r["enemies"]["fixture_raider"]={**copy.deepcopy(r["enemies"]["2"]),"name":"Fixture combination",
        "ability_ids":["heal_nearby"],"allowed_variants":["fixture_regular"]}
    r["campaign"]["expected_enemy_ids"].append("fixture_raider")
    q=copy.deepcopy(r["squads"]["normal_raid"])
    q["members_by_role"]["light"]=[{"enemy_id":"fixture_raider","variant_id":"fixture_regular","count":1},
        {"enemy_id":"25","variant_id":"normal","count":1},{"enemy_id":"2","variant_id":"normal","count":6}]
    r["squads"]["fixture_raid"]=q
    for inst in r["encounters"]["normal_wings"]["squad_instances"]:
        inst["squad_id"]="fixture_raid"
    # No later encounter can interfere with the T1 functional test.
    r["stages"][0]["normal_events"]=r["stages"][0]["normal_events"][:1]
    return r

def stress(candidate):
    r=copy.deepcopy(candidate)
    r["meta"]["content_revision"]="winter_1225_cell_stress_fixture"
    stage=r["stages"][-1]
    stage["density_budget"]["initial_cells"]=1225
    # Keep the exact historical stress layout independent of candidate corridor tuning.
    # This fixture is not production content; its load/coordinates remain unchanged.
    arena=copy.deepcopy(r["arena_profiles"][stage["arena_profile_id"]])
    arena["lanes"]={"left":{"x_cell":1,"width_cells":19},"center":{"x_cell":22,"width_cells":20},"right":{"x_cell":44,"width_cells":19}}
    r["arena_profiles"]["arena_stress_1225"]=arena
    stage["arena_profile_id"]="arena_stress_1225"
    totals=[401,423,401]
    instances=[]
    for lane,width,count in zip(("left","center","right"),(19,20,19),totals):
        slots=[];roles={}
        for i in range(count):
            row,col=divmod(i,width)
            y=row+int(row>=10)  # one 32px cross lane, two 64px vertical lanes
            # Front ranged units and limited live support keep nontrivial attack/effect load.
            id="41" if row>=19 and col%4==0 else ("47" if row>=18 and col%7==0 else ("42" if row in (16,19) and col==width//2 else ("45" if row%4==3 and col%3==0 else "29")))
            role="u"+id
            slots.append({"x_cell":col,"y_cell":y,"role":role})
            if role not in roles:roles[role]=[{"enemy_id":id,"variant_id":"normal","count":0}]
            roles[role][0]["count"]+=1
        f="stress_f_"+lane;q="stress_q_"+lane
        r["formations"][f]={"mode":"explicit_slots","mirror":False,"slots":slots}
        r["squads"][q]={"formation_id":f,"movement_id":"p0","speed_mult":1.0,"members_by_role":roles,"break_rule":{"survivor_ratio_lte":.5,"frontline_lost":False,"mode":"individual"}}
        instances.append({"id":lane,"squad_id":q,"lane_id":lane,"anchor":"top_center","offset_cells":[0,0],"admission_group":"stress_opening"})
    r["encounters"]["stress_opening"]={"squad_instances":instances,"tactical_tags":["F05","F06"]}
    e=copy.deepcopy(stage["normal_events"][0]);e["encounter_id"]="stress_opening";e["learn_ids"]=[]
    stage["normal_events"]=[e]
    return r

def suite(source, directory):
    """Persist independent, JSON-only test variants; no engine source edits."""
    directory.mkdir(parents=True,exist_ok=True)
    def base(id):
        r=copy.deepcopy(source)
        r["meta"]["content_revision"]=id+"_fixture"
        r["stages"][0]["normal_events"]=r["stages"][0]["normal_events"][:1]
        return r
    def put(id,r):
        dump(directory/(id+".json"),r)
    def boss(r):
        return r["boss_profiles"]["s08_boss"]
    # T2: same eight IDs per wing, but explicit shape and independently altered speeds/paths.
    r=base("t2")
    r["formations"]["fixture_stagger"]={"mode":"explicit_slots","mirror":False,"slots":[
        {"x_cell":x,"y_cell":y+(x%2),"role":"light"} for y in (0,2) for x in range(4)]}
    r["movements"]["fixture_delayed"]={"base_mult":1,"loop":False,
        "steps":[{"op":"hold","duration_s":2},{"op":"advance","speed_mult":1,"until":{"op":"at_front_limit"}}]}
    q=r["squads"]["normal_raid"]
    r["squads"]["fixture_slow"]={**copy.deepcopy(q),"formation_id":"fixture_stagger","speed_mult":.6,"movement_id":"fixture_delayed"}
    r["squads"]["fixture_fast"]={**copy.deepcopy(q),"speed_mult":1.4}
    inst=r["encounters"]["normal_wings"]["squad_instances"]
    inst[0]["squad_id"]="fixture_slow";inst[1]["squad_id"]="fixture_fast"
    put("t2",r)
    # T3: compare support radius, target cap, priority and source death.
    for id,radius in [("t3_close",95),("t3_short",20)]:
        r=t1(source)
        r["meta"]["content_revision"]=id+"_fixture"
        r["abilities"]["heal_nearby"]["priority"]=90
        r["abilities"]["heal_nearby"]["actions"][0]["target"].update({"radius_px":radius,"max_targets":1})
        put(id,r)
    # T4: existing enemy with new miniboss variant, one central unit and independent wing escorts.
    r=base("t4")
    r["abilities"]["fixture_mb_dash"]={**copy.deepcopy(r["abilities"]["boss24_rage"]),
        "trigger":{"event":"interval","interval_s":3,"start_delay_s":.5},"max_uses":None,
        "channel":"movement","actions":[{"op":"dash","direction":[0,1],"distance_px":32,"warning_s":.1,"duration_s":.5}]}
    r["variants"]["fixture_mb"]={**r["variants"]["normal"],"role":"miniboss","stats_patch":{"hp":500,"size_px":64},
        "replace_ability_ids":["fixture_mb_dash"]}
    r["enemies"]["25"]["allowed_variants"].append("fixture_mb")
    r["formations"]["fixture_mb_f"]={"mode":"explicit_slots","mirror":False,"slots":[{"x_cell":0,"y_cell":0,"role":"leader"}]}
    r["squads"]["fixture_mb_q"]={"formation_id":"fixture_mb_f","movement_id":"march","speed_mult":.75,
        "members_by_role":{"leader":[{"enemy_id":"25","variant_id":"fixture_mb","count":1}]},
        "break_rule":{"survivor_ratio_lte":.5,"frontline_lost":False,"mode":"individual"}}
    r["encounters"]["normal_wings"]["squad_instances"].append({"id":"mb","squad_id":"fixture_mb_q","lane_id":"center",
        "anchor":"top_center","offset_cells":[0,0],"admission_group":"leader"})
    put("t4",r)
    # T5: threshold added while the base volley remains reserved; new phase uses an existing generic action.
    r=base("t5")
    p=boss(r)
    r["abilities"]["fixture_phase"]={**copy.deepcopy(r["abilities"]["boss24_rage"]),"actions":[
        {"op":"set_modifier","key":"fixture_phase","attribute":"attack_period_mult","value":.7,"duration_s":None}]}
    r["attacks"]["fixture_mid_shot"]={**copy.deepcopy(r["attacks"]["boss24_shot"]),"angles_deg":[0]}
    p["phases"].insert(1,{"id":"fixture_mid","hp_pct_lte":75,"on_enter_ability_ids":["fixture_phase"],
        "replace_attack_ids":["fixture_mid_shot"],"movement_id":"hold_range"})
    put("t5",r)
    # T6: earlier periodic boss reinforcements, alternate rage support, small cap and expiration.
    r=base("t6")
    p=boss(r)
    p["reinforcement_events"][0].update({"at_s":2,"repeat_every_s":2,"ttl_s":.5})
    p["reinforcement_limits"].update({"max_alive_units":20,"max_alive_cells":70})
    put("t6",r)
    # T7: same two guards, any_alive instead of all_alive, temporary self modifier tied to link.
    r=base("t7")
    p=boss(r)
    p["guard_links"][0]["active_when"]="any_alive"
    r["effects"]["fixture_guard_buff"]={"kind":"stat_modifier","amount":{"basis":"multiplier","value":.8},
        "attribute":"incoming_damage_mult","duration_s":.2,"stacking":{"group":"fixture_guard","policy":"refresh","max_stacks":1},
        "allow_boss_body":True}
    r["abilities"]["fixture_link"]={"trigger":{"event":"interval","interval_s":.1,"start_delay_s":0},
        "condition":{"op":"guard_link_active","link_id":"guard_pair"},"channel":"support","priority":90,"cooldown_s":0,
        "max_uses":None,"cancel_on":["death","stop"],"actions":[{"op":"apply_effect","effect_id":"fixture_guard_buff",
            "target":{"scope":"self","max_targets":1}}]}
    for phase in p["phases"]:phase["replace_ability_ids"]=["fixture_link"]
    put("t7",r)
    # T8: repeated weighted draws with short TTL while initial units occupy the same cells.
    r=base("t8")
    e=copy.deepcopy(r["stages"][0]["normal_events"][0])
    e.update({"id":"fixture_weighted","at_s":.5,"repeat_every_s":.25,"max_runs":8,"ttl_s":.3,
              "weighted_choices":[{"encounter_id":"normal_wings","weight":1},{"encounter_id":"intro_heal","weight":1}]})
    r["stages"][0]["normal_events"].append(e)
    put("t8",r)
    # T9: new variant patch and replaced ability, same source enemy remains alongside it.
    r=base("t9")
    r["variants"]["fixture_patch"]={**copy.deepcopy(r["variants"]["normal"]),"stats_patch":{"hp":77,"move_speed_px_s":29},
        "replace_ability_ids":["heal_nearby"]}
    r["enemies"]["2"]["allowed_variants"].append("fixture_patch")
    q=r["squads"]["normal_raid"]
    q["members_by_role"]["light"]=[{"enemy_id":"2","variant_id":"fixture_patch","count":2},
        {"enemy_id":"25","variant_id":"normal","count":1},{"enemy_id":"2","variant_id":"normal","count":5}]
    put("t9",r)
    # T10: independently invalid JSON only, expected load rejection with pointer.
    bad=base("t10_op");bad["abilities"]["boss24_rage"]["actions"][0]["op"]="teleport_unsupported";put("t10_op",bad)
    bad=base("t10_ref");bad["squads"]["normal_raid"]["movement_id"]="missing_path";put("t10_ref",bad)
    bad=base("t10_range");bad["squads"]["normal_raid"]["speed_mult"]=-1;put("t10_range",bad)
    bad=base("t10_role");bad["boss_profiles"]["s08_boss"]["body"]["enemy_id"]="2";put("t10_role",bad)
    bad=base("t10_unlock");bad["enemies"]["2"]["first_stage"]=9;put("t10_unlock",bad)
    bad=base("t10_cycle")
    bad["abilities"]["fixture_cycle"]={"trigger":{"event":"on_death"},"condition":{"op":"always"},"channel":"support",
        "priority":1,"cooldown_s":0,"max_uses":1,"cancel_on":[],"actions":[{"op":"spawn_children","enemy_id":"2","variant_id":"normal",
        "count":1,"placement":"parent_slots"}]}
    bad["enemies"]["2"]["ability_ids"]=["fixture_cycle"];put("t10_cycle",bad)

if __name__=="__main__":
    p=argparse.ArgumentParser()
    for name in ("example","candidate","t1","stress"):p.add_argument("--"+name,required=True,type=Path)
    p.add_argument("--suite-dir",type=Path)
    a=p.parse_args()
    paths=[a.example.resolve(),a.candidate.resolve(),a.t1.resolve(),a.stress.resolve()]
    if len(set(paths))!=4:raise SystemExit("Input/output paths must be distinct")
    dump(a.t1,t1(read_json(a.example)))
    dump(a.stress,stress(read_json(a.candidate)))
    if a.suite_dir:suite(read_json(a.example),a.suite_dir)
    print("ARKANOID_V3_TEST_FIXTURES_WRITTEN")

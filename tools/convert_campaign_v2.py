"""Convert the preserved V2 source to an isolated V3 regression fixture.

This is an offline migration tool, not a production-campaign generator. The
migration report marks behavior/geometry assumptions that still need runtime
equivalence tests. The original source is never rewritten.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path

def read_json(path):
    def unique(pairs):
        out = {}
        for k,v in pairs:
            if k in out: raise ValueError(f"duplicate key {k}")
            out[k] = v
        return out
    return json.loads(Path(path).read_text(encoding="utf-8"), object_pairs_hook=unique,
                      parse_constant=lambda v: (_ for _ in ()).throw(ValueError(v)))

def dump(path, obj):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

def always(): return {"op":"always"}
def phase(id): return {"op":"phase_is","phase_id":id}
def cond_and(*conditions): return {"op":"all","conditions":list(conditions)}
def count_mod(n, remainder=0, phase_only=False):
    return {"op":"attack_count_mod","modulus":n,"remainder":remainder,"phase_only":phase_only}
def trigger(event, **kw): return {"event":event, **kw}
def self_target(): return {"scope":"self"}
def team(radius, targets):
    return {"scope":"team","radius_px":radius,"max_targets":targets,"sort":"lowest_hp_ratio",
            "exclude_self":True,"include_boss_body":False}
def guard_target(): return {"scope":"dedicated_guards","max_targets":2,"exclude_self":True,"sort":"stable_id"}
def modifier(key,attr,value,duration=None):
    return {"op":"set_modifier","key":key,"attribute":attr,"value":value,"duration_s":duration}
def dash(distance, warning, duration, back=0, repeats=1):
    return {"op":"dash","direction":[0,1],"distance_px":distance,"warning_s":warning,"duration_s":duration,
            "return_s":back,"repeat_count":repeats}

class Migration:
    def __init__(self, v2):
        self.v2 = v2
        self.diff = {"source_version":2,"target_version":3,"fixture_only":True,
                     "stat_records":[],"behavior_pending_runtime":[],"legacy_geometry_notes":[]}
        self.root = {
            "meta":{"schema_version":3,"content_revision":"v2_legacy_migration","profile":"fixture","tick_hz":60,
                    "description":"V2 regression fixture; not a production V3 campaign."},
            "campaign":{"stage_order":list(range(1,17)),"expected_enemy_ids":list(v2["catalog"]),"boss_per_stage":1},
            "rules":{"grid_px":32,"field_safe_zone_px":64,"primary_lane_min_px":64,"cross_lane_min_px":32,
                "clock":{"normal":"countdown","boss":"elapsed","boss_time_limit_s":None,"normal_end":"enter_boss",
                         "boss_end":"body_defeated","castle_death_priority":True},
                "transition":{k:True for k in ["clear_normal_units","clear_normal_pending","clear_projectiles",
                              "preserve_player_state","preserve_earned_drops","clear_boss_adds_on_victory"]} |
                              {"settlement_max_ticks":90},
                "limits":{"max_pending_per_admission_group":1,"max_actions_per_unit_tick":8,
                          "max_event_chain_depth":8,"max_events_per_tick":4096,
                          "max_projectile_generation":1,"max_spawn_generation":1},
                "seed_policy":{"mode":"campaign_seed","persist_on_retry":True}},
            "damage_types":{s:{} for s in ["physical","fire","ice"]},
            "arena_profiles":{},"projectiles":{},"effects":{},"attacks":{},"movements":{},"abilities":{},
            "reward_profiles":{
                "normal_reward":{"coin_mode":"stage_scaled","heart_policy":"existing_normal","eligible_causes":["damage"],"grant_once":True},
                "boss_reward":{"coin_mode":"fixed","heart_policy":"existing_boss","eligible_causes":["boss_victory"],"grant_once":True},
                "no_reward":{"coin_mode":"none","heart_policy":"none","eligible_causes":[],"grant_once":True}},
            "presentation_profiles":{
                "monster_default":{"sprite_source":"existing_enemy_catalog","telegraph_id":"default_role","sound_id":None,"show_local_hp":"on_hit"},
                "boss_default":{"sprite_source":"existing_enemy_catalog","telegraph_id":"boss","sound_id":None,"show_local_hp":"boss_hud"}},
            "variants":{},"enemies":{},"formations":{},"squads":{},"encounters":{},"boss_profiles":{},
            "difficulty_profiles":{"standard":{"mode":"fixed","hp_mult":1,"damage_mult":1,"speed_mult":1,"reward_mult":1}},
            "stages":[],"qa":{"allow_production":False,"notes":["V2 migration only; runtime equivalence not established."]}}
        self.index = {}
        for name,role,reward,inherit in [
            ("normal","regular","normal_reward",True),("elite","elite","normal_reward",False),
            ("boss","boss_body","boss_reward",False),("boss_guard","dedicated_guard","no_reward",True),
            ("boss_add","reinforcement","no_reward",True),("split_parent","regular","normal_reward",True),
            ("split_child","regular","normal_reward",True)]:
            self.root["variants"][name]={"role":role,"stats_patch":{},"inherit_attacks":inherit,
                "inherit_abilities":inherit,"reward_profile_id":reward,
                "presentation_id":"boss_default" if name=="boss" else "monster_default"}
        self.root["movements"]["march"]={"base_mult":1,"loop":False,
            "steps":[{"op":"advance","speed_mult":1,"until":{"op":"at_front_limit"}}]}
        self.root["movements"]["hold_range"]={"base_mult":1,"loop":False,
            "steps":[{"op":"advance","speed_mult":1,"until":{"op":"at_attack_range"}},{"op":"hold","duration_s":None}]}

    def register(self, kind, data, hint):
        canonical=json.dumps(data,sort_keys=True,ensure_ascii=False,separators=(",",":"))
        key=(kind,canonical)
        if key in self.index:return self.index[key]
        id=f"{hint}_{hashlib.sha256(canonical.encode()).hexdigest()[:12]}"
        if id in self.root[kind] and self.root[kind][id]!=data:raise ValueError(f"registry hash collision {id}")
        self.index[key]=id
        self.root[kind][id]=data
        return id

    def projectile(self, speed, radius, split=None):
        return self.register("projectiles",{"speed_px_s":speed,"radius_px":radius,"trajectory":{"kind":"straight"},
            "lifetime_s":30,"interceptable_by_ball":True,"pierce_count":0,"split":split},"shot")

    def attack(self,r, kind=None, **changes):
        kind=kind or ("projectile" if r.get("mode")=="원거리" else "melee")
        data={"kind":kind,"damage":{"amount":r["damage"],"type":"physical"},"target":{"kind":"castle"},
            "range_px":r["attack_range_px"],"windup_s":r["windup_s"],"period_s":r["period_s"],
            "projectile_id":self.projectile(r["projectile_speed_px_s"],r.get("projectile_radius_px",5))
                 if kind=="projectile" else None,"angles_deg":r.get("angles_deg",[0]) if kind=="projectile" else [],
            "on_hit_effect_ids":[],"cancel_on":["death","stop"],"priority":20,"channel":"attack"}
        data.update(changes)
        return self.register("attacks", data, "attack")

    def effect(self,kind,basis,value,duration,group,allow_boss=False,**extra):
        return self.register("effects",{"kind":kind,"amount":{"basis":basis,"value":value},"duration_s":duration,
            "stacking":{"group":group,"policy":"independent" if kind in ("heal","damage") else "refresh","max_stacks":1},
            "allow_boss_body":allow_boss,**extra},"effect")

    def ability(self,t,actions,condition=None,channel="support",limit=None,priority=25,cancel=None):
        return self.register("abilities",{"trigger":t,"condition":condition or always(),"channel":channel,
                "priority":priority,"cooldown_s":0,"max_uses":limit,
                "cancel_on":["death","stop"] if cancel is None else cancel,"actions":actions},"ability")

    def apply(self,effect,target=None):
        return {"op":"apply_effect","effect_id":effect,"target":target or self_target()}

    def stats(self,id,r,variant):
        c=self.v2["catalog"][id]
        barrier=c["barrier"] if variant in ("normal","boss_guard","boss_add") else "none"
        hp=r.get("barrier_hp",0)
        if hp==0:barrier="none"
        return {"hp":r["hp"],"size_px":r.get("size_px",32),"move_speed_px_s":r["speed_px_s"],
                "barrier":{"kind":barrier,"hp":hp},"resist_pct":{c["resist"]:c["resist_pct"]}
                if variant in ("normal","boss_guard","boss_add") and c["resist"]!="none" else {}}

    def regular_behavior(self,r,variant):
        attacks=[] if r.get("mode")=="지원" else [self.attack(r)]
        move="hold_range" if r.get("mode")=="원거리" else "march"
        abilities=[]
        effect=r.get("effect","")
        def add(t,actions,**kw):abilities.append(self.ability(t,actions,**kw))
        if effect=="돌격":
            add(trigger("interval",interval_s=r["interval_s"],start_delay_s=0),
                [dash(r["dash_px"],r["warning_s"],r["dash_s"])],channel="movement")
        elif effect=="좌우 이동":
            move=self.register("movements",{"base_mult":1,"loop":True,"steps":[{"op":"ping_pong","axis":"x",
                "amplitude_px":r["amplitude_px"],"period_s":r["cycle_s"],"speed_mult":1,"cycles":1}]},"evade")
        elif effect=="광폭":
            add(trigger("hp_cross_down",threshold_pct=r["below_hp_pct"]),
                [modifier("rage","move_speed_mult",r["speed_mult"])],limit=1,channel="phase")
        elif effect in ["치유","자기 회복"]:
            e=self.effect("heal","target_max_hp_pct",r["effect_pct"],0,"heal")
            target=self_target() if effect=="자기 회복" else team(r["heal_range_px"],r["max_targets"])
            add(trigger("interval",interval_s=r["interval_s"],start_delay_s=r["interval_s"]),[self.apply(e,target)])
        elif effect=="3초 보호막":
            e=self.effect("barrier","target_max_hp_pct",r["effect_pct"],r["interval_s"],"barrier",barrier_kind="temporary")
            add(trigger("interval",interval_s=r["interval_s"],start_delay_s=r["interval_s"]),
                [self.apply(e,team(r["radius_px"],r["max_targets"]))])
        elif effect in ["공격력 증가","피해 감소","속도 증가","양옆 공격 강화","양옆 가속"]:
            attr={"공격력 증가":"attack_damage_mult","피해 감소":"incoming_damage_mult","속도 증가":"move_speed_mult",
                "양옆 공격 강화":"attack_damage_mult","양옆 가속":"move_speed_mult"}[effect]
            value=1+(-1 if effect=="피해 감소" else 1)*r.get("effect_pct",r.get("buff_pct",0))/100
            e=self.effect("stat_modifier","multiplier",value,None,attr,attribute=attr)
            add(trigger("interval",interval_s=1/60,start_delay_s=0),
                [self.apply(e,team(r["radius_px"],r.get("max_targets",100000)))])
        elif effect=="두 번째 타격":
            extra=copy.deepcopy(r);extra["damage"]*=r["damage_mult"]
            add(trigger("on_attack_end"),[{"op":"wait","duration_s":r["delay_s"]},{"op":"attack","attack_id":self.attack(extra)}],
                channel="attack",limit=1)
        elif effect=="돌격 1회":
            add(trigger("on_enter"),[dash(r["dash_px"],r["warning_s"],0.8)],channel="movement",limit=1)
        elif effect=="정면 방패":
            add(trigger("on_enter"),[modifier("front","front_protection_mult",1-r["front_hit_reduction_pct"]/100)],limit=1)
        elif effect=="충돌 후 정지":
            add(trigger("on_enter"),[modifier("impact","attack_damage_mult",r["damage_mult"])],limit=1)
            add(trigger("on_attack_end"),[{"op":"hold","duration_s":r["pause_s"]}],channel="movement")
        elif effect in ["반격탄","두 갈래 탄"]:
            shot=copy.deepcopy(r);shot["attack_range_px"]=100000
            add(trigger("hp_cross_down",threshold_pct=r["on_hp_pct"]),[{"op":"attack","attack_id":self.attack(shot,"projectile")}],
                channel="attack",limit=1)
        elif effect=="돌격 뒤 1발":
            shot=copy.deepcopy(r);shot["attack_range_px"]=100000
            add(trigger("on_enter"),[dash(r["dash_px"],r["windup_s"],0.8)],channel="movement",limit=1)
            add(trigger("on_move_end"),[{"op":"attack","attack_id":self.attack(shot,"projectile")}],channel="attack",limit=1)
        elif effect=="보호막 1회":
            e=self.effect("barrier","target_max_hp_pct",r["shield_pct"],None,"innate",barrier_kind="all")
            add(trigger("hp_cross_down",threshold_pct=r["on_hp_pct"]),[self.apply(e)],limit=1)
        elif effect=="피격 3회 뒤 약점 노출":
            e=self.effect("stat_modifier","multiplier",r["incoming_mult"],r["window_s"],"weakness",attribute="incoming_damage_mult")
            add(trigger("every_n_hits",count=3,reset_on_phase_change=False,ignore_while_effect_ids=[e]),[self.apply(e)])
        elif effect:
            raise ValueError("unmapped effect "+effect)
        if effect:
            self.diff["behavior_pending_runtime"].append({"variant":variant,"effect":effect,"ability_ids":abilities,"movement_id":move})
        return attacks,abilities,move

    def override(self,stage,id,variant,r):
        stats=self.stats(id,r,variant)
        attacks,abilities,move=self.regular_behavior(r,variant)
        row={"enemy_id":id,"variant_id":variant,"stats_patch":stats,"replace_attack_ids":attacks,
             "replace_ability_ids":abilities,"movement_id":move,"reward_patch":{"coin_base":r["coin"]}}
        self.diff["stat_records"].append({"stage":stage,"enemy_id":id,"variant_id":variant,
            "source":{"hp":r["hp"],"barrier_hp":r.get("barrier_hp",0),"size_px":r.get("size_px",32),
                      "move_speed_px_s":r["speed_px_s"],"coin_base":r["coin"],"damage":r["damage"],
                      "period_s":r["period_s"],"windup_s":r["windup_s"],"range_px":r["attack_range_px"],
                      "projectile_speed_px_s":r.get("projectile_speed_px_s",0)},
            "converted":row})
        return row

    def boss(self,s):
        n=s["stage"];b=s["boss"];id=str(b["id"]);p=b["params"]
        primary=self.attack(b,"projectile",priority=100)
        row={"enemy_id":id,"variant_id":"boss","stats_patch":self.stats(id,b,"boss"),
             "replace_attack_ids":[primary],"replace_ability_ids":[],"movement_id":"hold_range","reward_patch":{"coin_base":b["coin"]}}
        self.diff["stat_records"].append({"stage":n,"enemy_id":id,"variant_id":"boss","source":b,"converted":row})
        bp={"body":{"enemy_id":id,"variant_id":"boss","anchor":"top_center"},"initial_guards":[],"guard_links":[],
            "phases":[{"id":"base","hp_pct_lte":100,"on_enter_ability_ids":[]},{"id":"late","hp_pct_lte":50,"on_enter_ability_ids":[]}],
            "initial_encounter_ids":[],"reinforcement_events":[],
            "reinforcement_limits":{"max_alive_units":0,"max_alive_cells":0,"max_pending_groups":1,"include_dedicated_guards":False},
            "victory":"body_defeated"}
        base,late=bp["phases"]
        def add(t,actions,condition=None,channel="phase",limit=None):
            aid=self.ability(t,actions,condition,channel,limit,100)
            row["replace_ability_ids"].append(aid)
            return aid
        def enter(ph,actions):
            # Distinct phase entries must retain separate once counters even if
            # their action lists are identical (e.g. the two S05 thresholds).
            aid=f"boss_{n:02d}_phase_enter_{ph['id']}"
            self.root["abilities"][aid]={"trigger":trigger("manual"),"condition":always(),"channel":"phase",
                "priority":100,"cooldown_s":0,"max_uses":1,"cancel_on":["death","stop"],"actions":actions}
            ph["on_enter_ability_ids"].append(aid)
        def volley(vid,aid,selector=None,delay=0,fixed=False,**kw):
            return {"id":vid,"source_selector":selector or self_target(),"attack_id":aid,
                "delay_after_previous_s":delay,"range_policy":"boss_body","freeze_origin":fixed,
                "cancel_on_missing_source":True,**kw}
        def sequence(volleys,anchor="body"):
            a=self.ability(trigger("manual"),[{"op":"volley_sequence","volleys":volleys,"cycle_anchor":anchor}],
                channel="attack",priority=100)
            return self.attack(b,"projectile",priority=100,sequence_ability_id=a)
        def select(ph,*ids):ph["replace_attack_ids"]=list(ids)
        def attack_variant(**kw):return self.attack(b,"projectile",**({"priority":120}|kw))
        if "guard_id" in p:
            gid=str(p["guard_id"]);dx=p["guard_dx_px"]
            for side,name in [(-1,"left_guard"),(1,"right_guard")]:
                g={"id":name,"enemy_id":gid,"variant_id":"boss_guard","offset_px":[side*dx,0],
                    "link_id":"guard_pair","follow_body":True,"side_sign":side}
                if n==11:
                    g["movement_id"]=self.register("movements",{"base_mult":1,"loop":True,"steps":[{"op":"ping_pong",
                        "axis":"x","amplitude_px":p["move_px"],"period_s":p["cycle_s"],"speed_mult":1,"cycles":1,"waveform":"out_and_back"}]},"guard_return")
                bp["initial_guards"].append(g)
            bp["guard_links"]=[{"id":"guard_pair","member_ids":["left_guard","right_guard"],"active_when":"all_alive","respawn":False}]
        if n==1:
            select(late,sequence([volley("body",primary,fixed=True),volley("extra",primary,delay=p["extra_delay_s"],fixed=True)]))
        elif n==2:
            for ph,times in [(base,1),(late,2)]:
                aid=self.ability(trigger("manual"),[dash(p["dash_px"],b["windup_s"],p["dash_s"],p["return_s"],times),
                    {"op":"wait","duration_s":b["windup_s"]+p["dash_s"]*times},{"op":"attack","attack_id":primary}],
                    channel="attack",priority=100)
                select(ph,self.attack(b,"projectile",priority=100,sequence_ability_id=aid))
        elif n==3:
            enter(base,[modifier("front","front_protection_mult",1-p["front_reduction_pct"]/100)])
            add(trigger("on_attack_end"),[modifier("front_open","front_protection_mult",1,p["open_s"])],phase("late"))
        elif n==4:
            for ph,every in [(base,p["every"][0]),(late,p["every"][1])]:
                select(ph,primary,attack_variant(angles_deg=b["angles_deg"]+p["extra_deg"],condition=count_mod(every)))
            add(trigger("every_n_attacks",count=p["every"][1]),[modifier("weakness","incoming_damage_mult",p["incoming_mult"],p["exposed_s"])],phase("late"))
        elif n==5:
            middle={"id":"threshold","hp_pct_lte":p["thresholds_pct"][0],"on_enter_ability_ids":[]}
            bp["phases"].insert(1,middle)
            late["hp_pct_lte"]=p["thresholds_pct"][1]
            action={"op":"spawn_boss_relative","enemy_id":str(p["add_id"]),"variant_id":"boss_add",
                    "offsets_px":[[-p["pair_dx_px"],0],[p["pair_dx_px"],0]],"ttl_s":None}
            enter(middle,[action]);enter(late,[action])
        elif n==6:
            child=self.projectile(b["projectile_speed_px_s"],b["projectile_radius_px"])
            split=self.projectile(b["projectile_speed_px_s"],b["projectile_radius_px"],
                {"at_fraction":p["split_at_fraction"],"child_projectile_id":child,
                 "child_angles_deg":p["child_angles_deg"],"child_damage_mult":p["child_damage_mult"]})
            for ph,every in [(base,p["every"][0]),(late,p["every"][1])]:
                select(ph,primary,attack_variant(projectile_id=split,condition=count_mod(every)))
        elif n==7:
            row["stats_patch"]["barrier"]={"kind":"all","hp":b["hp"]*p["shield_pct"]/100}
            e=self.effect("barrier","target_max_hp_pct",p["shield_pct"],None,"innate",True,barrier_kind="all")
            enter(late,[self.apply(e)])
            add(trigger("on_barrier_break",barrier_kind="all"),[modifier("weakness","incoming_damage_mult",p["incoming_mult"],p["open_s"])],phase("late"))
        elif n==8:
            enter(late,[modifier("rage_period","attack_period_mult",p["period_mult"]),
                        dash(p["dash_px"],1,p["dash_s"])])
        elif n==9:
            offsets=[[-p["origin_dx_px"],0],[p["origin_dx_px"],0]]
            incoming=attack_variant(origin_offsets_px=offsets,angles_deg=[-p["angle_deg"],p["angle_deg"]])
            outgoing=attack_variant(origin_offsets_px=offsets,angles_deg=[p["angle_deg"],-p["angle_deg"]],
                                     condition=count_mod(2,0,True),priority=130)
            select(base,incoming);select(late,incoming,outgoing)
        elif n==10:
            g=s["normal"][str(p["guard_id"])]
            link={"op":"guard_link_active","link_id":"guard_pair"}
            add(trigger("interval",interval_s=1/60,start_delay_s=0),[modifier("guard_damage","attack_damage_mult",1+g["effect_pct"]/100)],link)
            add(trigger("on_guard_link_broken",link_id="guard_pair"),[{"op":"clear_modifier","key":"guard_damage"}])
            e=self.effect("status","flat",1,p["stun_s"],"guard_lost",True,status_id="stop")
            add(trigger("on_guard_member_death",link_id="guard_pair"),[self.apply(e)],cond_and(phase("late"),{"op":"guard_alive_count_lte","link_id":"guard_pair","value":0}))
        elif n==11:
            e=self.effect("barrier","target_max_hp_pct",p["shield_pct"],None,"return_barrier",True,barrier_kind="all")
            add(trigger("on_guard_return",link_id="guard_pair"),[self.apply(e)],
                cond_and(phase("late"),{"op":"guard_link_active","link_id":"guard_pair"}),limit=p["limit"])
        elif n==12:
            e=self.effect("barrier","target_max_hp_pct",p["barrier_pct"],p["interval_s"],"guard_barrier",True,barrier_kind="temporary")
            add(trigger("interval",interval_s=p["interval_s"],start_delay_s=p["interval_s"]),[self.apply(e)],{"op":"guard_link_active","link_id":"guard_pair"})
            add(trigger("on_barrier_break",barrier_kind="temporary"),[modifier("weakness","incoming_damage_mult",p["incoming_mult"],p["open_s"])],phase("late"))
        elif n==13:
            for ph in [base,late]:
                special=attack_variant(angles_deg=b["angles_deg"]+(p["extra_deg"] if ph is late else []))
                aid=self.ability(trigger("manual"),[dash(p["dash_px"],b["windup_s"],p["dash_s"],p["return_s"]),
                    {"op":"wait","duration_s":b["windup_s"]+p["dash_s"]},{"op":"attack","attack_id":special}],
                    channel="attack",priority=100)
                select(ph,primary,attack_variant(condition=count_mod(p["every"]),sequence_ability_id=aid))
        elif n==14:
            g=s["normal"][str(p["guard_id"])]
            linked=sequence([volley("body",primary),volley("guards",self.attack(g),guard_target())])
            select(base,linked);select(late,linked)
            enter(base,[modifier("front","front_protection_mult",1-p["front_reduction_pct"]/100)])
            add(trigger("on_attack_end"),[modifier("front_open","front_protection_mult",1,p["open_s"])],phase("late"))
        elif n==15:
            e=self.effect("status","flat",p["delay_s"],0,"base_launch_delay",False,
                status_id="base_launch_delay",apply_to="castle_player_bridge")
            center=attack_variant(angles_deg=[0],on_hit_effect_ids=[e])
            sides=attack_variant(angles_deg=[a for a in b["angles_deg"] if a!=0])
            a=self.ability(trigger("manual"),[{"op":"volley_sequence","cycle_anchor":"body",
                "volleys":[volley("body",center),volley("sides",sides)]}],channel="attack",priority=100)
            for ph,every in [(base,p["every"][0]),(late,p["every"][1])]:
                select(ph,primary,attack_variant(condition=count_mod(every),sequence_ability_id=a))
        elif n==16:
            guard_attack=self.attack(s["normal"][str(p["guard_id"])])
            select(base,sequence([volley("guards",guard_attack,guard_target()),volley("body",primary,delay=p["volley_gap_s"])]))
            select(late,sequence([volley("body",primary),volley("guards",guard_attack,guard_target(),delay=p["volley_gap_s"])]))
            last={"id":"last","hp_pct_lte":p["extra_at_pct"],"on_enter_ability_ids":[],"replace_attack_ids":late["replace_attack_ids"]}
            bp["phases"].append(last)
            enter(last,[{"op":"wait","duration_s":p["extra_delay_s"]},{"op":"attack","attack_id":primary}])
        else:raise ValueError("unknown old boss")
        self.diff["behavior_pending_runtime"].append({"stage":n,"boss_id":id,"params":p,"profile":f"s{n:02d}_boss",
            "note":"Declarative migration; timing, windup/cap, physical and phase semantics must be compared in runtime."})
        self.root["boss_profiles"][f"s{n:02d}_boss"]=bp
        return row

    def legacy_encounter(self,s,w,layout,index,alt=False):
        key=f"s{s['stage']:02d}_w{index:03d}"+("_alt" if alt else "")
        slots=[];counts={};role_data={}
        for x,y,role in self.v2["shapes"][str(s["season"])][layout]:
            if role not in w["slots"]:continue
            variant=("elite" if layout[0]=="E" else "split_parent") if layout[0] in "ES" and role=="c" else "normal"
            id=str(w["slots"][role])
            for xx in ([0] if x==0 else [-x,x]):
                slots.append({"x_cell":xx/32,"y_cell":y/32,"role":role})
                counts[role]=counts.get(role,0)+1
            role_data[role]=(id,variant)
        self.root["formations"][key]={"mode":"explicit_slots","mirror":False,"slots":slots}
        self.root["squads"][key]={"formation_id":key,"movement_id":"march","speed_mult":w["speed_px_s"],
            "members_by_role":{role:[{"enemy_id":id,"variant_id":variant,"count":counts[role]}]
                               for role,(id,variant) in role_data.items()},
            "break_rule":{"survivor_ratio_lte":0.5,"frontline_lost":False,"mode":"individual"}}
        self.root["encounters"][key]={"squad_instances":[{"id":"legacy","squad_id":key,"lane_id":"full",
            "anchor":"top_center","offset_cells":[0,0],"admission_group":"legacy"}],"tactical_tags":["legacy_"+layout.lower()]}
        return key

    def convert(self):
        stages=self.v2["stages"]
        for season,s in enumerate(stages[::4],1):
            self.root["arena_profiles"][f"legacy_{season}"]={"width_px":s["field_width_px"],"wall_top_px":s["wall_y"],
                "stop_y_px":s["wall_y"]-64,"blockade_y_px":[192,256,320,448][season-1],
                "lanes":{"full":{"x_cell":0,"width_cells":s["field_width_px"]//32}}}
        split_ids={str(w["slots"]["c"]) for s in stages for w in s["waves"] if w["layout"][0]=="S"}
        bosses={str(s["boss"]["id"]) for s in stages}
        elites={id for s in stages for id in s["elite"]}
        guards={str(s["boss"]["params"]["guard_id"]) for s in stages if "guard_id" in s["boss"]["params"]}
        adds={str(s["boss"]["params"]["add_id"]) for s in stages if "add_id" in s["boss"]["params"]}
        for id,c in self.v2["catalog"].items():
            r=next(s["normal"][id] for s in stages if id in s["normal"])
            allowed=[] if id in ("37","49") else ["normal"]
            allowed+=["elite"] if id in elites else []
            allowed+=["boss"] if id in bosses else []
            allowed+=["boss_guard"] if id in guards else []
            allowed+=["boss_add"] if id in adds else []
            allowed+=["split_parent","split_child"] if id in split_ids else []
            a,ab,m=self.regular_behavior(r,"normal")
            tags=[]
            if c["barrier"]!="none":tags+=["frontline","shield"]
            if r.get("mode")=="지원":tags.append("support")
            elif r.get("mode")=="원거리":tags.append("ranged")
            else:tags.append("melee")
            self.root["enemies"][id]={"name":c["name"],"first_stage":c["first_stage"],"tags":tags,
                "allowed_variants":allowed,"stats":self.stats(id,r,"normal"),"attack_ids":a,"ability_ids":ab,
                "movement_id":m,"reward":{"profile_id":"normal_reward","coin_base":r["coin"]},"presentation_id":"monster_default"}
        for s in stages:
            n=s["stage"]
            patches=[]
            for id,r in s["normal"].items():
                if id in ("37","49"):
                    self.diff["legacy_geometry_notes"].append({"stage":n,"enemy_id":id,"note":"Unused V2 normal template, normal variant forbidden; source preserved."})
                    continue
                patches.append(self.override(n,id,"normal",r))
                for v,ids in [("boss_guard",guards),("boss_add",adds)]:
                    if id in ids:
                        row=self.override(n,id,v,r)
                        row["reward_patch"]={"coin_base":0}
                        patches.append(row)
                if n>=5 and id in split_ids:
                    rules=self.v2["rules"]["split"]
                    parent=copy.deepcopy(r);parent.update(hp=s["ref_attack"]*rules["hp_in_ref_hits"],size_px=64,barrier_hp=0,coin=rules["coin"])
                    child=copy.deepcopy(r);child.update(hp=s["ref_attack"]*rules["child_hits"],size_px=32,barrier_hp=0,
                        coin=rules["child_coin"],speed_px_s=r["speed_px_s"]*1.15,damage=r["damage"]*rules["child_damage_ratio"])
                    pr=self.override(n,id,"split_parent",parent)
                    pr["replace_ability_ids"].append(self.ability(trigger("on_death"),
                        [{"op":"spawn_children","enemy_id":id,"variant_id":"split_child","count":2,"placement":"parent_slots"}],limit=1,cancel=[]))
                    patches.extend([pr,self.override(n,id,"split_child",child)])
            for id,r in s["elite"].items():patches.append(self.override(n,id,"elite",r))
            patches.append(self.boss(s))
            events=[]
            for index,w in enumerate(s["waves"],1):
                key=self.legacy_encounter(s,w,w["layout"],index)
                row={"id":f"wave_{index:03d}","clock":"normal_elapsed","at_s":w["at_s"],"repeat_every_s":None,
                    "until_s":None,"max_runs":1,"encounter_id":key,"priority":20,"ttl_s":s["boss_at_s"],
                    "overflow":"wait_then_expire","tags":[],"learn_ids":[]}
                if w["chance_pct"]:
                    alt=self.legacy_encounter(s,w,w["layout"][0]+("1" if w["layout"][1]=="0" else "0"),index,True)
                    row["weighted_choices"]=[{"encounter_id":key,"weight":100-w["chance_pct"]},{"encounter_id":alt,"weight":w["chance_pct"]}]
                events.append(row)
            self.root["stages"].append({"id":n,"arena_profile_id":f"legacy_{s['season']}","normal_duration_s":s["boss_at_s"],
                "boss_profile_id":f"s{n:02d}_boss","difficulty_profile_id":"standard","reference":{"attack":s["ref_attack"],"castle_hp":s["ref_castle_hp"]},
                "movement_base_px_s":1,"bullet_limit":s["bullet_limit"],"normal_coin_scale":s["normal_coin_scale"],
                "density_budget":{"initial_cells":0,"window_target_pct":0,"peak_target_pct":100,"soft_cap_pct":100},
                "stat_overrides":patches,"normal_events":events})
        self.diff["legacy_geometry_notes"] += [
            {"note":"Legacy fixture uses one full-width lane and fractional cell centers to retain V2 shape coordinates; V3 production must use independent lanes and corridors."},
            {"note":"V2 SHA-256 layout roll, unlimited FIFO admission and exact V2 attack/phase timing require dedicated regression runtime verification; V3 weighted-choice and TTL contracts are not presumed identical."},
            {"note":"Movement and timing translations of elite dashes/attack sequences are candidates requiring V2 observables; not validated merely by schema acceptance."}]
        return self.root,self.diff

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--source",type=Path,required=True)
    parser.add_argument("--fixture",type=Path,required=True)
    parser.add_argument("--report",type=Path,required=True)
    args=parser.parse_args()
    if args.source.resolve() in (args.fixture.resolve(),args.report.resolve()) or args.fixture.resolve()==args.report.resolve():
        raise SystemExit("Refusing to overwrite source or overlap outputs")
    src=read_json(args.source)
    if src["version"]!=2:raise SystemExit("Expected V2 source")
    fixture, report=Migration(src).convert()
    report["source_sha256"]=hashlib.sha256(args.source.read_bytes()).hexdigest()
    dump(args.fixture,fixture);dump(args.report,report)
    print("ARKANOID_V3_MIGRATION_WRITTEN",len(fixture["enemies"]),len(fixture["stages"]),
          sum(len(s["normal_events"]) for s in fixture["stages"]))

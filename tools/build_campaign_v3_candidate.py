"""Compile a reproducible, NON-production V3 design candidate.

Source: preserved V2 stats/traits + V3 redesign sections 2, 4–9. This
compiler never edits the active campaign source. Numerical candidates
require physical/economy/whole-campaign measurements before activation.
"""
from __future__ import annotations
import argparse
import copy
import math
from pathlib import Path
from convert_campaign_v2 import Migration, read_json, dump, trigger, dash, modifier, self_target

# V3 §2.2 approved test targets, not observed measurements.
INITIAL=[104,116,125,133,218,224,231,238,343,353,363,373,668,687,705,724]
WINDOW=[36,40,43,46,55,56,57,58,58,59,60,61,60,61,62,63]
PEAK=[45,49,52,55]+[66]*12
SPEED=[2.6,9.4,9.8,10.4,10.8,11.4,12,12.6,13,13.6,14.2,14.8,15.2,15.8,16.4,17]
WIDTHS=[(8,10,8),(11,12,11),(14,14,14),(19,20,19)]
# Legal size skill reaches 63px. Stages >=2 reserve 3 cells (96px),
# not just the nominal 2-cell corridor. Keep centered symmetry.
def widths_for(s):
    w,c,r=WIDTHS[s["season"]-1]
    return (w,c,r) if s["stage"]==1 else (w-1,c,r-1)
# (seconds, enemy ID, tactical formation) – §8.2 exact introductions.
INTRO=[
[(0,1,1),(34,2,2),(71,3,1)],
[(0,4,1),(31,5,2),(61,7,1),(97,10,3)],
[(0,8,1),(62,14,5),(171,11,6)],
[(0,6,1),(16,9,2),(32,12,5)],
[(0,13,3),(51,15,8),(109,17,4)],
[(0,18,1),(70,16,6),(155,23,3)],
[(0,19,6),(68,21,5),(135,26,7)],
[(0,20,5),(32,25,1),(170,27,7)],
[(0,28,5),(42,29,8),(118,30,5)],
[(0,31,5),(113,32,5),(203,33,7)],
[(0,35,8),(103,36,4),(200,34,7)],
[(0,38,6),(101,39,7),(182,40,7)],
[(0,41,6),(141,43,3),(238,42,7)],
[(0,45,5),(95,44,6),(214,46,7)],
[(0,48,2),(140,22,6),(286,47,6)],
[]]
APPLICATION=[
[(90,2)],[(120,10)],[(201,10)],[(65,10),(235,10)],
[(140,10)],[(190,10),(320,10)],[(185,10),(360,10)],[(200,10),(380,10)],
[(145,10),(370,10)],[(235,10),(455,10)],[(235,10),(495,10)],[(220,10),(570,10)],
[(270,10),(470,10)],[(245,10),(510,10)],[(320,10),(555,10)],
[(120,10),(270,10),(465,10),(615,10),(780,10)]]
MB=[
[(108,3,"b")],[(155,3,"b"),(195,10,"a")],[(119,10,"a"),(250,8,"b")],
[(130,14,"b"),(270,12,"b")],[(170,12,"b"),(290,17,"a")],
[(115,12,"b"),(255,17,"a"),(390,23,"a")],
[(100,14,"b"),(260,19,"d"),(435,26,"c")],
[(120,23,"a"),(285,27,"c"),(490,21,"b")],
[(170,24,"a"),(325,17,"a"),(485,29,"a")],
[(160,24,"a"),(310,31,"b"),(560,33,"c")],
[(140,29,"a"),(345,34,"c"),(620,21,"b")],
[(155,31,"b"),(345,39,"c"),(500,38,"d"),(745,40,"c")],
[(170,37,"b"),(340,42,"c"),(580,43,"a")],
[(170,37,"b"),(350,44,"d"),(535,46,"c"),(700,45,"b")],
[(170,43,"a"),(390,47,"d"),(585,45,"b"),(760,40,"c")],
[(200,29,"a"),(370,37,"b"),(550,42,"c"),(740,44,"d")]]
ROTATIONS=[[1,2,1],[1,2,3],[1,5,6],[5,3,6,2],[3,8,4,5],[6,3,2,4],[6,5,1,7],[5,7,3,6],[8,5,4,6],[5,7,6,8],[8,4,7,6],[6,7,5,8],[6,3,7,8],[5,6,7,4],[8,6,5,7],[5,8,6,7,3]]
# ID:count; '*e' denotes existing elite, not a new normal type.
BOSS_RECIPES=[
(40,15,{1:16,2:8},{1:8,2:4},{1:8,3:4}),
(48,15,{4:8,5:12,2:8},{2:6,5:6,10:2},{"3e":1,5:9,10:4}),
(56,16,{14:8,1:16,11:8},{14:4,1:8,11:4},{"10e":1,1:9,11:6}),
(64,16,{6:12,5:16,9:8},{5:10,6:6,9:2},{"14e":1,5:11,9:6}),
(88,16,{13:10,15:20,2:20},{13:6,15:10,2:8},{"12e":1,15:15,2:8}),
(96,15,{18:12,2:28,16:14},{2:16,16:8,13:4},{"12e":1,2:17,16:10}),
(104,16,{21:12,5:36,19:12},{5:18,21:6,19:6},{26:4,5:20,21:6}),
(112,15,{20:16,25:12,2:34,27:2},{2:20,20:8,25:4},{27:2,20:10,2:20}),
(128,15,{29:44,28:16,30:18},{29:24,28:6,30:6},{"24e":1,29:25,30:10}),
(144,16,{31:14,2:42,32:26,33:2},{2:24,32:12,31:4},{33:2,2:24,32:14}),
(156,15,{35:32,36:24,2:32,34:2},{35:18,36:12,2:14},{34:2,35:18,2:24}),
(168,16,{28:20,5:48,38:24,39:2,40:2},{5:28,28:12,38:8},{39:2,40:2,5:28,28:16}),
(208,15,{43:20,29:68,41:36,42:4},{29:36,43:12,41:12},{42:2,29:36,43:14,41:8}),
(224,16,{45:32,29:76,44:28,46:4},{29:36,45:18,44:10},{46:2,29:38,45:16,44:8}),
(240,15,{48:28,29:80,47:40,40:4},{29:40,48:16,47:12},{40:2,29:40,48:16,47:10}),
(260,16,{45:36,29:88,41:36,42:4,40:4},{29:44,45:16,43:8,41:8},{42:2,40:2,29:44,45:16,43:6,41:6})]
WEAK=[1,2,5,15,29]
LIGHT=[1,2,5,7,13,15,17,23,29,35,36,43,48]
TANK=[3,4,6,8,9,12,14,18,20,21,25,28,30,31,32,45,48]
SHIELD=[14,20,21,30,32,36,45]
RANGED=[11,16,19,22,38,41,44,47]
SUPPORT=[27,33,34,39,40,42,46]
CHARGE=[10,13,23,24,43]
EVASIVE=[2,15,17,29,35,36,48]
SPLIT=[13,15,17,23,24,25,28,29,35,36,43,45,48]

class Builder:
 def __init__(self, source):
    self.source=source
    self.m=Migration(source)
    self.root,self.diff=self.m.convert()
    self.root["meta"]={"schema_version":3,"content_revision":"v3_design_candidate_5","profile":"fixture","tick_hz":60,
        "description":"V3 design candidate. Not activated; actual full-map and platform acceptance pending; performance target not a development gate."}
    self.root["qa"]={"allow_production":False,"notes":["Generated from preserved V2 and V3 design. Not the S08 example. Not yet a production asset."]}
    for key in ["formations","squads","encounters","arena_profiles"]:
        self.root[key]={}
    self.manifest=[]
    self.learned=set()
    self._serial=0
    self._setup_paths()

 def reg(self,kind,data,hint):
    # Migration index contains its discarded legacy layouts only for manually
    # assigned IDs; each new V3 registry record is content-addressed.
    return self.m.register(kind,data,hint)

 def _setup_paths(self):
    r=self.root["movements"]
    advance={"op":"advance","speed_mult":1,"until":{"op":"at_front_limit"}}
    r["p0"]={"base_mult":1,"loop":False,"steps":[advance]}
    r["p1"]={"base_mult":1,"loop":False,"steps":[{"op":"advance","speed_mult":1,"duration_s":3,"until":{"op":"at_front_limit"}},{"op":"hold","duration_s":2},{"op":"advance","speed_mult":.8/1.15,"until":{"op":"at_front_limit"}}]}
    r["p1_delayed"]={**copy.deepcopy(r["p1"]),"start_delay_s":3}
    r["p2"]={"base_mult":1,"loop":True,"steps":[{"op":"waypoint","offset_cells":[1,0],"speed_mult":1,"hold_s":2,"axis":"x","travel_s":2,"drift_y_mult":.65},{"op":"waypoint","offset_cells":[0,0],"speed_mult":1,"hold_s":2,"axis":"x","travel_s":2,"drift_y_mult":.65}]}
    r["p3"]={"base_mult":1,"loop":True,"steps":[{"op":"charge","distance_px":64,"warning_s":.8,"duration_s":1.1,"recover_s":.9},{"op":"hold","duration_s":.8}]}
    r["p3_delayed"]={**copy.deepcopy(r["p3"]),"start_delay_s":.8}
    r["p3_follow"]={**copy.deepcopy(r["p0"]),"start_delay_s":.8}
    r["p4"]={"base_mult":1,"loop":False,"steps":[{"op":"advance","speed_mult":1,"until":{"op":"at_attack_range"}},{"op":"hold","duration_s":None}]}
    r["p5"]={"base_mult":1,"loop":False,"steps":[{"op":"follow_allies","selector":{"scope":"own_squad","tags_all":["frontline"],"max_targets":6,"sort":"nearest","exclude_self":True},"desired_offset_px":[0,-64],"max_speed_mult":1.1}]}
    r["p6"]={"base_mult":1,"loop":True,"loop_anchor":"current","steps":[{"op":"waypoint","offset_cells":[1,0],"speed_mult":1,"hold_s":0,"travel_s":1.5},{"op":"waypoint","offset_cells":[1,2],"speed_mult":1,"hold_s":0,"travel_s":2.5},{"op":"waypoint","offset_cells":[0,2],"speed_mult":1,"hold_s":0,"travel_s":1.5},{"op":"advance","speed_mult":1,"duration_s":1,"until":{"op":"at_front_limit"}}]}
    r["p6_delayed"]={**copy.deepcopy(r["p6"]),"start_delay_s":3}
    r["p7"]={"base_mult":1,"loop":False,"steps":[{"op":"hold","duration_s":.6},advance]}
    r["p8"]={"base_mult":1,"loop":False,"steps":[{"op":"advance","speed_mult":1,"until":{"op":"at_attack_range"}},{"op":"hold","duration_s":None}]}
    for key, enemy in self.root["enemies"].items():
        if int(key) in TANK and "frontline" not in enemy["tags"]:
            enemy["tags"].append("frontline")
        if int(key) in LIGHT:enemy["tags"].append("light")
        if int(key) in CHARGE:enemy["tags"].append("charger")
        if int(key) in EVASIVE:enemy["tags"].append("mobile")

 def add_variant(self,id,role,reward,inherit=True):
    self.root["variants"][id]={"role":role,"stats_patch":{},"inherit_attacks":inherit,"inherit_abilities":inherit,
        "reward_profile_id":reward,"presentation_id":"monster_default"}

 def allow(self,id,variant):
    allowed=self.root["enemies"][str(id)]["allowed_variants"]
    if variant not in allowed:allowed.append(variant)

 def event(self,s,time,encounter,tag,priority=20,ttl=None,learn=None):
    return {"id":f"{tag}_{time:04d}","clock":"normal_elapsed","at_s":time,"repeat_every_s":None,"until_s":None,"max_runs":1,
        "encounter_id":encounter,"priority":priority,"ttl_s":ttl if ttl is not None else [12,14,16,18][s["season"]-1],
        "overflow":"required_report" if tag in ("learn","mb","split","opening") else "wait_then_expire",
        "tags":[tag],"learn_ids":[str(learn)] if learn else []}

 def choose(self, pool, known, fallback=True):
    for id in reversed(pool):
        if id in known and id not in (37,49):return id
    return (min(known) if known else 1) if fallback else None

 def squad(self,lane,slots,roles,speed,path,group,offset_y=0,phase=0,anchor="top_center",name="squad",role_speeds=None,reform=False):
    # Slots: (local center cell x, local top cell y, role), no executable content.
    geom={"mode":"explicit_slots","mirror":False,"slots":[{"x_cell":x,"y_cell":y,"role":role} for x,y,role in slots]}
    f=self.reg("formations",geom,"f")
    recipe={}
    for role, items in roles.items():
        recipe[role]=[{"enemy_id":str(id),"variant_id":variant,"count":count,**({"movement_id":move} if move else {}),**({"speed_mult":round(role_speeds[role]/speed,6)} if role_speeds and role in role_speeds else {})} for id,variant,count,move in items]
    spec={"formation_id":f,"movement_id":path,"speed_mult":speed,"members_by_role":recipe,
        "break_rule":{"survivor_ratio_lte":.5,"frontline_lost":"front" in roles,"mode":"individual"}}
    if reform and "front" in roles and "light" in roles:
        spec["reform_rule"]={"front_remaining_ratio_lte":.5,"delay_s":.6,"roles":["light"],"speed_mult":1.05,"movement_id":"p0"}
    q=self.reg("squads",spec,"q")
    return {"id":name,"squad_id":q,"lane_id":lane,"anchor":anchor,"offset_cells":[0,offset_y],
        "admission_group":group,"phase_offset_s":phase}

 def enc(self,instances,tactics):
    return self.reg("encounters",{"squad_instances":instances,"tactical_tags":tactics},"enc")

 def initial(self,s,known,new):
    n=s["stage"];widths=list(widths_for(s));target=INITIAL[n-1]
    f=INTRO[n-1][0][2] if INTRO[n-1] else 5
    # Opening uses its actual designed tactical role. Reserve one motion cell
    # at each wing for F08, and retain the two vertical/cross corridors.
    wing_mobile=f==8 or n==16
    if wing_mobile:widths[0]-=1;widths[2]-=1
    w,c,_=widths
    totals=[0,0,0]
    while sum(totals)<target:
        if target-sum(totals)>=2:
            if totals[0]/w<=totals[1]/c:
                totals[0]+=1;totals[2]+=1
            else:totals[1]+=2
        else:totals[1]+=1
    instances=[]
    older=known-{new} if new else known
    if not older:older=known
    weak=self.choose(WEAK,older)
    heavy=self.choose(TANK,older)
    shield=self.choose(SHIELD,older,False) or heavy
    fast=self.choose(EVASIVE,older,False) or weak
    ranged=self.choose(RANGED,older,False)
    support=self.choose(SUPPORT,older,False)
    charge=self.choose(CHARGE,older,False)
    for k,(lane,width,count) in enumerate(zip(["left","center","right"],widths,totals)):
        if not count:continue
        slots=[];assign={}
        rows=math.ceil(count/width)
        # A new ranged/support type starts behind the screen; a new melee
        # type appears at the forward face, not more than four per opening.
        teach_indices=set(range(min(4,count))) if new in SUPPORT+RANGED else set(range(max(0,count-4),count))
        for i in range(count):
            row,col=divmod(i,width)
            x=col if lane!="right" else width-1-col
            band=2 if n==1 else [3,4,4,5][s["season"]-1]
            gap=2 if n==1 else 4
            y=row+(row//band)*gap
            role="light";enemy=weak;move=None
            if new and (n==1 or (k==1 and i in teach_indices)):
                role="learn";enemy=new
                move="p5" if new in SUPPORT else ("p4" if new in RANGED else None)
            elif f in (5,6,7) and row>=max(1,rows-math.ceil(rows*.3)):
                role="front";enemy=shield
            elif f==3 and row==rows-1 and charge and col%3==0:
                role="charge";enemy=charge;move="p3"
            elif f not in (8,) and row%4==3:
                role="front";enemy=heavy
            elif f==6 and ranged and row<max(1,rows//5):
                role="ranged";enemy=ranged;move="p4"
            elif f==7 and support and row==1 and col==width//2:
                role="support";enemy=support;move="p5"
            elif wing_mobile and k!=1:
                role="mobile";enemy=fast
            slots.append((x,y,role))
            if role not in assign:assign[role]=[enemy,move,0]
            assign[role][2]+=1
        roles={role:[(v[0],"normal",v[2],v[1])] for role,v in assign.items()}
        speed=.95 if k==1 else 1.05
        path="p0";anchor="top_center";phase=0
        if f==2:speed=.8 if k==1 else 1.15;path="p1_delayed" if k==2 else ("p1" if k==0 else "p0")
        if f in (5,6,7) and k==1:speed=.8
        if wing_mobile and k!=1:
            path="p6_delayed" if k==2 else "p6";speed=1.4;anchor="top_right" if k==0 else "top_left"
        role_speed={}
        if f==3:role_speed={"charge":1.2,"front":.85,"light":.85}
        if f==5:role_speed={"front":.75,"light":.95}
        if f==6:role_speed={"front":.8,"light":.95,"ranged":.85}
        if f==7:role_speed={"front":.8,"light":.95,"support":.75}
        if new in SUPPORT:role_speed["learn"]=.75
        if new in RANGED:role_speed["learn"]=.85
        instances.append(self.squad(lane,slots,roles,speed,path,"initial",phase=phase,anchor=anchor,name=lane,role_speeds=role_speed,reform=f==5))
    return self.enc(instances,["F05","F08","opening"] if n==16 else [f"F{f:02d}","opening"])

 def normal_packet(self,s,known,f,mode="all",teach=None,review=None):
    n=s["stage"];widths=widths_for(s)
    lanes={"all":[0,1,2],"center":[1],"wings":[0,2]}[mode]
    if teach is not None:lanes=[1]
    instances=[]
    # First introduction contains the new role only in its teaching slots.
    # Learned filler must not accidentally pick that same new definition.
    filler=(known-{teach}) if teach is not None else known
    if not filler:filler=known
    weak=self.choose(WEAK,filler)
    heavy=self.choose(TANK,filler)
    shield=self.choose(SHIELD,filler,False) or heavy
    attack=self.choose(RANGED,filler,False)
    support=self.choose(SUPPORT,filler,False)
    fast=self.choose(EVASIVE,filler,False) or weak
    charge=self.choose(CHARGE,filler,False)
    if not attack and f==6 and teach not in RANGED:f=1
    if not support and f==7 and teach not in SUPPORT+[26]:f=1
    if not charge and f==3 and teach not in CHARGE:f=2
    composite=f==10
    center_tactic=5 if self.choose(SHIELD,filler,False) else 1
    wing_tactic=8 if self.choose(EVASIVE,filler,False) else 2
    chosen=set()
    for k in lanes:
        if composite:f=center_tactic if k==1 else wing_tactic
        chosen.add(f)
        lane=["left","center","right"][k];width=widths[k]
        rows=2 if teach is not None else (4 if mode=="center" or (composite and k==1) else (2 if composite else 3))
        movement="p0";speed=.95 if k==1 else 1.05;phase=0
        if f==2:movement="p1_delayed" if k==2 else ("p1" if k==0 else "p0");speed=.8 if k==1 else 1.15
        elif f==3:movement="p3_follow";speed=.85
        elif f==4:movement="p2" if k!=1 else "p0";speed=1.25 if k!=1 else .8;width=max(2,width-2)
        elif f==5:speed=.8
        elif f==6:speed=.85
        elif f==7:speed=.8
        elif f==8:movement="p6_delayed" if k==2 else ("p6" if k==0 else "p0");speed=1.4 if k!=1 else .9;width=max(2,width-2)
        elif f==10:speed=.82 if k==1 else 1.18;movement="p0" if k==1 else ("p1" if k==0 else "p1_delayed")
        # Keep the nominal packet cell count when narrowing a flank for
        # the maximum-size ball. Add only the necessary partial row.
        nominal_width=WIDTHS[s["season"]-1][k]
        if f in (4,8):nominal_width=max(2,nominal_width-2)
        target_cells=nominal_width*rows
        if teach is None:rows=math.ceil(target_cells/width)
        # Dedicated 2-row teaching module, 16 cells with exactly two new
        # targets and 14 already-learned members; independent of map width.
        if teach is not None:width=min(widths[k],8)
        slots=[];assign={}
        for y in range(rows):
            for x in range(width):
                pos=y*width+x
                if teach is None and pos>=target_cells:continue
                role="light";enemy=weak;member_move=None
                target_id=teach if teach is not None else review
                visible_row=0 if target_id in SUPPORT or target_id in RANGED else rows-1
                if target_id is not None and y==visible_row and x in (width//2-1,width//2):
                    role="learn";enemy=target_id
                    member_move="p5" if target_id in SUPPORT else ("p4" if target_id in RANGED else ("p3" if target_id in CHARGE and f==3 else None))
                elif f in (1,2,3,4,5,6,7,10) and y==rows-1:
                    if f==3 and charge and x%3==0:role="charge";enemy=charge;member_move="p3"
                    else:role="front";enemy=shield if f in (5,6,7,10) else heavy
                elif f in (6,10) and attack and y==0 and x%2==0:
                    role="ranged";enemy=attack;member_move="p4"
                elif f in (7,10) and support and y==0 and x in (width//2,):
                    role="support";enemy=support;member_move="p5"
                elif f in (2,4,8,10) and k!=1:
                    role="mobile";enemy=fast
                slots.append((x,y,role))
                if role not in assign:assign[role]=[enemy,member_move,0]
                assign[role][2]+=1
        roles={key:[(v[0],"normal",v[2],v[1])] for key,v in assign.items()}
        role_speed={}
        if f==3:role_speed={"charge":1.2,"front":.85,"light":.85}
        if f==5:role_speed={"front":.75,"light":.95}
        if f==6:role_speed={"front":.8,"light":.95,"ranged":.85}
        if f==7:role_speed={"front":.8,"light":.95,"support":.75}
        if teach in SUPPORT:role_speed["learn"]=.75
        if teach in RANGED:role_speed["learn"]=.85
        if teach in CHARGE and f==3:role_speed["learn"]=1.2
        instance=self.squad(lane,slots,roles,speed,movement,lane if mode!="wings" else "wings",phase=phase,name=lane,role_speeds=role_speed,reform=f==5)
        instance["tactical_tag"]=f"F{f:02d}"
        instances.append(instance)
    tags=(["F10"]+[f"F{t:02d}" for t in sorted(chosen)]) if composite else [f"F{f:02d}"]
    return self.enc(instances,tags+["teach" if teach else "repeat"])

 def variant_patch(self,s,id,variant,row,patches,extra=None):
    self.allow(id,variant)
    key=(str(id),variant)
    if key not in patches:
        row=copy.deepcopy(row)
        original_variant=variant
        model="elite" if id in (37,49) else "normal"
        if extra:row.update(extra)
        stats=self.m.stats(str(id),row,model)
        attacks,abilities,move=self.m.regular_behavior(row,model)
        result={"enemy_id":str(id),"variant_id":variant,"stats_patch":stats,"replace_attack_ids":attacks,
            "replace_ability_ids":abilities,"movement_id":move,"reward_patch":{"coin_base":row["coin"]}}
        patches[key]=result
    return patches[key]

 def special_enc(self,s,id,variant,known,patches,kind):
    width=widths_for(s)[1]
    p=patches[(str(id),variant)]
    size=int(p["stats_patch"]["size_px"])//32
    instances=[]
    # Center one large unit, left/right escorts remain independent.
    weak=self.choose(WEAK,known)
    shield=self.choose(SHIELD,known,False) or self.choose(TANK,known)
    if kind in ("a","b","c","d"):
        slots=[(0,0,"leader")]
        roles={"leader":[(id,variant,1,None)]}
        leader_path={"a":"p0","b":"p0","c":"p5","d":"p4"}[kind]
        # Only the leader group waits on the MB cap. Center guard belongs
        # to that atomic group; lateral escorts are separate, once-only.
        for x in (-1,0,1):
            slots.append((x,size+1,"front"))
        roles["front"]=[(shield,"normal",3,"p0")]
        roles["leader"]=[(id,variant,1,leader_path)]
        instances.append(self.squad("center",slots,roles,.8,"p0","leader",name="leader",role_speeds={"leader":.8,"front":.75}))
    else:
        instances.append(self.squad("center",[(0,0,"leader")],{"leader":[(id,variant,1,None)]},.8,
            p["movement_id"],"leader",name="leader"))
    for k,lane in enumerate(["left","right"]):
        w=widths_for(s)[k*2]
        count=2*WIDTHS[s["season"]-1][k*2]
        slots=[];roles={}
        for i in range(count):
            x,y=i%w,i//w
            role="front" if kind in ("b","d") and i>=count-w else "light"
            enemy=shield if role=="front" else weak
            slots.append((x,y,role))
            if role not in roles:roles[role]=[(enemy,"normal",0,None)]
            a=roles[role][0];roles[role][0]=(a[0],a[1],a[2]+1,a[3])
        path="p1_delayed" if kind=="a" and k else ("p1" if kind=="a" else "p0")
        instances.append(self.squad(lane,slots,roles,1.15 if kind=="a" else .9,path,"escort",name=lane,role_speeds={"front":.75}))
    return self.enc(instances,["F09",kind])

 def boss_encounter(self,s,recipe,patches,tag):
    # Symmetric even counts occupy two side lanes. Odd units get separate
    # explicit center slots, respecting a large elite's full footprint.
    sides=[];center=[]
    for key,num in recipe.items():
        elite=isinstance(key,str) and key.endswith("e")
        id=int(str(key).rstrip("e"))
        var="boss_elite" if elite else "boss_add"
        row=s["elite"][str(id)] if elite else s["normal"][str(id)]
        v=self.variant_patch(s,id,var,row,patches)
        v["reward_patch"]["coin_base"]=0
        if elite:
            v["stats_patch"]["size_px"]=64
        sides.extend([(id,var)]*(num//2))
        if num%2:center.append((id,var,v["stats_patch"]["size_px"]))
    instances=[]
    for lane in ["left","right"]:
        w=widths_for(s)[0]
        slots=[];roles={}
        for i,(id,var) in enumerate(sides):
            role=f"u{id}_{var}"
            y,x=divmod(i,w)
            if lane=="right":x=w-1-x
            slots.append((x,y,role))
            roles.setdefault(role,[(id,var,0,None)])
            v=roles[role][0];roles[role][0]=(v[0],v[1],v[2]+1,v[3])
        instances.append(self.squad(lane,slots,roles,.85,"p0","boss_pair",name=lane))
    if center:
        slots=[];roles={};y=0
        for i,(id,var,size) in enumerate(center):
            role=f"central_{i}"
            slots.append((0,y,role))
            roles[role]=[(id,var,1,None)]
            y+=size//32+1
        instances.append(self.squad("center",slots,roles,.85,"p0","boss_center",name="center"))
    return self.enc(instances,["boss",tag])

 def budget(self,s,stage):
    # Compare all-killed, primary-layout V2 vs explicit V3 normal reservations.
    # Parent and both split children are included once, MB and E are separated
    # for reporting. This is a static budget, not actual collection or win rate.
    old_raw=0
    split=self.source["rules"]["split"]
    for wave in s["waves"]:
        for x,y,role in self.source["shapes"][str(s["season"])][wave["layout"]]:
            if role not in wave["slots"]:continue
            enemy=str(wave["slots"][role])
            count=1 if x==0 else 2
            if wave["layout"][0]=="S" and role=="c":
                coin=split["coin"]+split["child_count"]*split["child_coin"]
            elif wave["layout"][0]=="E" and role=="c":coin=s["elite"][enemy]["coin"]
            else:coin=s["normal"][enemy]["coin"]
            old_raw+=count*coin
    patches={(p["enemy_id"],p["variant_id"]):p for p in stage["stat_overrides"]}
    parts={"normal":0,"elite":0,"miniboss":0,"split_parent":0,"split_child":0}
    for event in stage["normal_events"]:
        encounter=self.root["encounters"][event["encounter_id"]]
        for instance in encounter["squad_instances"]:
            squad=self.root["squads"][instance["squad_id"]]
            for recipe in squad["members_by_role"].values():
                for member in recipe:
                    id,variant,count=member["enemy_id"],member["variant_id"],member["count"]
                    assert isinstance(count,int)
                    base=self.root["enemies"][id]["reward"]["coin_base"]
                    patch=patches.get((id,variant),{}).get("reward_patch",{})
                    coin=patch.get("coin_base",base)
                    role=self.root["variants"][variant]["role"]
                    key=variant if variant in ("split_parent","split_child") else ("miniboss" if role=="miniboss" else ("elite" if role=="elite" else "normal"))
                    parts[key]+=count*coin
                    if variant=="split_parent":
                        child_coin=patches[(id,"split_child")]["reward_patch"]["coin_base"]
                        parts["split_child"]+=count*split["child_count"]*child_coin
    new_raw=sum(parts.values())
    if old_raw<=0 or new_raw<=0:raise ValueError("Nonpositive normal economy budget")
    old_scale=s["normal_coin_scale"]
    new_scale=round(old_scale*old_raw/new_raw,4)
    stage["normal_coin_scale"]=new_scale
    return {"old_raw_primary_all_killed":old_raw,"new_raw_all_killed":new_raw,"new_raw_breakdown":parts,
        "old_scale":old_scale,"new_scale":new_scale,"old_scaled_budget":old_raw*old_scale,"new_scaled_budget":new_raw*new_scale,
        "basis":"primary V2 layouts and all explicit V3 normal reservations; no actual payment claim"}

 def compile(self):
    for v in ["a","b","c","d"]:self.add_variant("mb_"+v,"miniboss","normal_reward")
    self.add_variant("boss_elite","reinforcement","no_reward")
    for s in self.source["stages"]:
        season=s["season"];n=s["stage"];w,c,_=widths_for(s);gap=2 if n==1 else 3
        arena_id="arena_1_large" if season==1 and n>1 else f"arena_{season}"
        self.root["arena_profiles"][arena_id]={"width_px":s["field_width_px"],"wall_top_px":s["wall_y"],
            "stop_y_px":s["wall_y"]-64,"blockade_y_px":[192,256,320,448][season-1],
            "melee_windup_limit":{"lane_px":96,"max_windups":1},
            "lanes":{"left":{"x_cell":1,"width_cells":w},"center":{"x_cell":w+1+gap,"width_cells":c},"right":{"x_cell":w+c+1+2*gap,"width_cells":w}}}
    for s,stage in zip(self.source["stages"],self.root["stages"]):
        n=s["stage"];season=s["season"];duration=s["boss_at_s"]
        stage["arena_profile_id"]="arena_1_large" if season==1 and n>1 else f"arena_{season}"
        stage["movement_base_px_s"]=SPEED[n-1]
        stage["density_budget"]={"initial_cells":INITIAL[n-1],"window_target_pct":WINDOW[n-1],"peak_target_pct":PEAK[n-1],"soft_cap_pct":PEAK[n-1]+5}
        # S01 actual nonterminal normal observer failed mandatory learning/MB
        # because earlier optional requests consumed the entire soft cap.
        # Fixed, data-visible lookahead; no adaptive HP, speed or spawn.
        if n==1:stage["density_budget"]["required_lookahead_s"]=120
        patches={(p["enemy_id"],p["variant_id"]):p for p in stage["stat_overrides"]}
        intros={t:(i,f) for t,i,f in INTRO[n-1]}
        all_known=set(self.learned)
        if 0 in intros:all_known.add(intros[0][0])
        start=self.event(s,0,self.initial(s,all_known,intros.get(0,(None,0))[0]),"opening",100,0,intros.get(0,(None,0))[0])
        events=[start]
        explicit={t:("learn",i,f) for t,(i,f) in intros.items() if t>0}
        explicit.update({t:("application",f) for t,f in APPLICATION[n-1]})
        explicit.update({t:("mb",i,type_) for t,i,type_ in MB[n-1]})
        if n>=5:
            split_at=225 if n==5 else int(duration*.55)
            while any(abs(split_at-t)<=4 for t in explicit):
                split_at+=5
            explicit[split_at]=("split",)
        interval=[12,10,10,9][season-1]
        repeated=[t for t in range(interval,duration-11,interval) if not any(abs(t-x)<=4 for x in explicit)]
        rotation=ROTATIONS[n-1];idx=0
        pending_review=[intros[0][0]] if 0 in intros and n!=1 else []
        elite_count=0 if n==1 else [1,2,3,4][season-1]
        mid_range=[t for t in repeated if .25*duration<t<.85*duration]
        elite_times=set(mid_range[min(len(mid_range)-1,math.floor((j+1)*len(mid_range)/(elite_count+1)))] for j in range(elite_count)) if mid_range else set()
        elite_keys=[int(k) for k in s["elite"]]
        elite_index=0
        for time in sorted(set(repeated)|set(explicit)):
            if time in explicit:
                details=explicit[time];tag=details[0]
                if tag=="learn":
                    id,f=details[1:];all_known.add(id)
                    encounter=self.normal_packet(s,all_known,f,"center",id)
                    events.append(self.event(s,time,encounter,"learn",80,20,id))
                    pending_review.append(id)
                elif tag=="application":
                    encounter=self.normal_packet(s,all_known,details[1],"all")
                    events.append(self.event(s,time,encounter,"application",40))
                elif tag=="mb":
                    id,kind=details[1:];variant="mb_"+kind
                    row=s["normal"].get(str(id),s["elite"].get(str(id)))
                    hits=[15,20,27,34][season-1];size=64 if season<=2 else 96
                    # Fixed design candidate within approved ranges, not final balance.
                    v=self.variant_patch(s,id,variant,row,patches,{"hp":s["ref_attack"]*hits,"size_px":size,
                        "coin":s["elite"].get(str(id),{}).get("coin",[10,14,18,22][season-1])})
                    if kind=="a":
                        v["replace_ability_ids"].append(self.m.ability(trigger("interval",interval_s=6,start_delay_s=2),
                            [dash(64,.9,1.1),{"op":"wait","duration_s":2.0},{"op":"hold","duration_s":1.5}],channel="movement"))
                    elif kind=="b":
                        v["replace_ability_ids"].append(self.m.ability(trigger("interval",interval_s=6,start_delay_s=4),
                            [modifier("mb_exposure","incoming_damage_mult",1.2,2)],channel="phase"))
                    elif kind=="d":
                        for aid in list(v["replace_attack_ids"]):
                            attack=copy.deepcopy(self.root["attacks"][aid]);attack["windup_s"]=max(1.2,attack["windup_s"]);attack["period_s"]=max(attack["period_s"],attack["windup_s"]+2.2)
                            v["replace_attack_ids"]=[self.reg("attacks",attack,"mb_attack")]
                    encounter=self.special_enc(s,id,variant,all_known,patches,kind)
                    events.append(self.event(s,time,encounter,"mb",90,20))
                elif tag=="split":
                    id=self.choose(SPLIT,all_known)
                    base=s["normal"][str(id)]
                    rules=self.source["rules"]["split"]
                    parent=self.variant_patch(s,id,"split_parent",base,patches,{"hp":s["ref_attack"]*rules["hp_in_ref_hits"],"size_px":64,"barrier_hp":0,"coin":rules["coin"]})
                    # Overwrite any migrated parent/child patch with a single
                    # explicit split action and no inherited special child effects.
                    parent["stats_patch"]["size_px"]=64;parent["stats_patch"]["hp"]=s["ref_attack"]*rules["hp_in_ref_hits"];parent["stats_patch"]["barrier"]={"kind":"none","hp":0}
                    parent["reward_patch"]["coin_base"]=rules["coin"]
                    parent["replace_ability_ids"]=[self.m.ability(trigger("on_death"),[{"op":"spawn_children","enemy_id":str(id),"variant_id":"split_child","count":2,"placement":"parent_slots"}],limit=1,cancel=[])]
                    child=self.variant_patch(s,id,"split_child",base,patches,{"hp":s["ref_attack"]*rules["child_hits"],"size_px":32,"barrier_hp":0,"coin":rules["child_coin"],"speed_px_s":base["speed_px_s"]*1.15,"damage":base["damage"]*rules["child_damage_ratio"]})
                    child["stats_patch"]["barrier"]={"kind":"none","hp":0};child["replace_ability_ids"]=[]
                    encounter=self.special_enc(s,id,"split_parent",all_known,patches,"split")
                    events.append(self.event(s,time,encounter,"split",70,20))
            else:
                f=rotation[idx%len(rotation)]
                mode="all" if .45*duration<=time<.7*duration and idx%3==2 else ("center" if idx%2 else "wings")
                if pending_review:
                    encounter=self.normal_packet(s,all_known,f,mode,review=pending_review.pop(0))
                    events.append(self.event(s,time,encounter,"review"))
                    if time in elite_times:
                        later=next((t for t in repeated if t>time and t<duration-30 and t not in elite_times),None)
                        if later is not None:elite_times.add(later)
                elif time in elite_times and elite_keys:
                    id=elite_keys[elite_index%len(elite_keys)]
                    elite_index+=1
                    encounter=self.special_enc(s,id,"elite",all_known,patches,"elite")
                    events.append(self.event(s,time,encounter,"elite",35))
                else:
                    encounter=self.normal_packet(s,all_known,f,mode)
                    events.append(self.event(s,time,encounter,"repeat"))
                idx+=1
        self.learned.update(all_known)
        self.learned.add(s["boss"]["id"])
        cap,period,initial,regular,enhanced=BOSS_RECIPES[n-1]
        boss=self.root["boss_profiles"][stage["boss_profile_id"]]
        boss["initial_encounter_ids"]=[self.boss_encounter(s,initial,patches,"initial")]
        re=self.boss_encounter(s,regular,patches,"regular")
        en=self.boss_encounter(s,enhanced,patches,"enhanced")
        boss["reinforcement_limits"]={"max_alive_units":cap,"max_alive_cells":math.floor(.22*s["field_width_px"]*(s["wall_y"]-64)/1024),
            "max_pending_groups":1,"include_dedicated_guards":False}
        # All later (not just exactly the 50% phase) choose alternate waves.
        choices=[{"op":"phase_is","phase_id":p["id"]} for p in boss["phases"] if p["hp_pct_lte"]<=50]
        phase_cond=choices[0] if len(choices)==1 else {"op":"any","conditions":choices}
        boss["reinforcement_events"]=[{"id":"boss_pulse","clock":"boss_elapsed","at_s":period,"repeat_every_s":period,"until_s":None,"max_runs":None,
            "encounter_id":re,"priority":20,"ttl_s":5,"overflow":"wait_then_expire","tags":["boss_add"],"learn_ids":[],
            "alternatives":[{"condition":{"op":"all","conditions":[phase_cond,{"op":"occurrence_mod","modulus":2,"remainder":0}]},"encounter_id":en}]}]
        stage["normal_events"]=events
        stage["stat_overrides"]=list(patches.values())
        budget=self.budget(s,stage)
        self.manifest.append({"stage":n,"initial_cells_target":INITIAL[n-1],"duration_s":duration,"normal_events":len(events),
            "learn":len(intros),"mb":len(MB[n-1]),"split":int(n>=5),"elite":elite_index,"boss_initial_units":sum(initial.values()),
            "boss_regular_units":sum(regular.values()),"boss_enhanced_units":sum(enhanced.values()),"boss_cap_units":cap,"boss_period_s":period,"normal_coin_budget":budget})
    return self.root,self.manifest

if __name__=="__main__":
    ap=argparse.ArgumentParser()
    ap.add_argument("--source",type=Path,required=True)
    ap.add_argument("--candidate",type=Path,required=True)
    ap.add_argument("--manifest",type=Path,required=True)
    args=ap.parse_args()
    if args.source.resolve()==args.candidate.resolve():raise SystemExit("Cannot overwrite V2 source")
    root,manifest=Builder(read_json(args.source)).compile()
    dump(args.candidate,root);dump(args.manifest,manifest)
    print("ARKANOID_V3_DESIGN_CANDIDATE",len(root["enemies"]),len(root["stages"]),sum(s["normal_events"] for s in manifest),sum(s["mb"] for s in manifest),sum(s["split"] for s in manifest))

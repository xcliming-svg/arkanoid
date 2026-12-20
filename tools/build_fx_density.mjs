// Experimental data only: preserve original JSON, selector and save namespace.
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve, join } from "node:path";
import { fileURLToPath } from "node:url";
import { createHash } from "node:crypto";
const root=resolve(dirname(fileURLToPath(import.meta.url)),"../docs");
const raw=readFileSync(join(root,"arkanoid_campaign_v3.candidate.json"));
const original=JSON.parse(raw.toString("utf8").replace(/^\uFEFF/,""));
if(original.meta.profile!=="fixture" || original.stages.length!==16) throw Error("Unexpected candidate");
const caps=[64,64,96,128,128,160,192,256,256,288,320,384,384,512,640,768];
const capOnly=structuredClone(original);
const stages=capOnly.stages.map((s,i)=>{const before=s.bullet_limit;s.bullet_limit=caps[i];return {stage:s.id,before,experimental:s.bullet_limit};});
const trial=structuredClone(capOnly);
const replacements={}; const attacks=[];
const overrides=new Set();
// Do not expand attacks with special overrides/offsets or sequence plans.
for(const ability of Object.values(trial.abilities)) for(const action of ability.actions??[]) 
 for(const volley of action.volleys??[]) if(volley.angle_override_deg||volley.origin_offsets_px) overrides.add(volley.attack_id);
for(const [id,a] of Object.entries(original.attacks)){
 if(a.kind!=="projectile"||a.sequence_ability_id||a.origin_offsets_px||overrides.has(id)||a.on_hit_effect_ids.length!==0)continue;
 const copy=structuredClone(a);const count=Math.min(21,Math.max(5,a.angles_deg.length*3));
 const min=Math.max(-72,Math.min(...a.angles_deg)-20);
 const max=Math.min(72,Math.max(...a.angles_deg)+20);
 if(min>=max)continue;
 copy.angles_deg=Array.from({length:count},(_,i)=>Math.round((min+(max-min)*i/(count-1))*100)/100);
 copy.damage.amount=a.damage.amount*a.angles_deg.length/count;
 const next="fx_density_"+id;replacements[id]=next;
 trial.attacks[next]=copy;attacks.push({original:id,candidate:next,old_count:a.angles_deg.length,new_count:count,old_damage:a.damage.amount,new_damage:copy.damage.amount});
}
// Rewrite references in experiment only. Original attack definitions remain present unchanged.
function replaceRefs(x){
 if(typeof x==="string") return replacements[x]??x;
 if(Array.isArray(x)) return x.map(replaceRefs);
 if(x&&typeof x==="object")return Object.fromEntries(Object.entries(x).map(([k,v])=>[k,replaceRefs(v)]));
 return x;
}
for(const key of Object.keys(trial)) if(key!=="attacks") trial[key]=replaceRefs(trial[key]);
// S16 alone: separate boss/guard density sequence. This is deliberately an
// experiment, not a proposed final damage/range/cadence approval. Keep the
// original two phase orderings, real guard selectors, physical collisions and
// whole-volley reservation. Divide original cycle damage across each fan;
// period-rate scaling is only a nominal comparison, not actual wall DPS.
const boss=trial.boss_profiles.s16_boss;
const bodyOriginal=original.attacks.attack_a4589de9704f;
const guardOriginal=original.attacks.attack_1e1949c7405a;
const waves=4, bodyCount=64, guardCount=48, period=2.4, windup=0.8, gap=0.12;
const stage16Range=original.arena_profiles[original.stages[15].arena_profile_id].wall_top_px;
const bossFanRecords=[];
for(const [kind,base,count,span] of [["body",bodyOriginal,bodyCount,65],["guards",guardOriginal,guardCount,55]]){
 const projectileId="fx_density_s16_"+kind+"_shot";
 trial.projectiles[projectileId]=structuredClone(original.projectiles[base.projectile_id]);
 // Keep collision radius, lifetime, and interceptability unchanged.
 const id="fx_density_s16_"+kind+"_fan";
 const copy=structuredClone(base);
 copy.projectile_id=projectileId;
 copy.range_px=stage16Range;
 copy.angles_deg=Array.from({length:count},(_,i)=>Math.round((-span+2*span*i/(count-1))*100)/100);
 copy.damage.amount=base.damage.amount*base.angles_deg.length/(waves*count)*period/base.period_s;
 trial.attacks[id]=copy;
 bossFanRecords.push({id,old_count:base.angles_deg.length,new_count:count,waves,old_damage:base.damage.amount,new_damage:copy.damage.amount,range_px:stage16Range});
}
for(const [phase,originalId,order] of [["base","attack_996b9451c1dd",["guards","body"]],["late","attack_d6bd447d9358",["body","guards"]]]){
 const parent=structuredClone(original.attacks[originalId]);
 const ability=structuredClone(original.abilities[parent.sequence_ability_id]);
 const template=ability.actions[0].volleys;
 const volleys=[];
 for(let wave=0;wave<waves;wave++)for(const kind of order){
   const entry=structuredClone(template.find(x=>x.id===kind));
   entry.id=kind+"_"+wave;
   entry.attack_id="fx_density_s16_"+kind+"_fan";
   entry.delay_after_previous_s=volleys.length===0?0:gap;
   // Shift each fan by a small angular offset, without altering the count.
   const leaf=trial.attacks[entry.attack_id];
   entry.angle_override_deg=leaf.angles_deg.map(a=>Math.round((a+(wave-1.5)*1.5)*100)/100);
   volleys.push(entry);
 }
 ability.actions[0].volleys=volleys;
 ability.actions[0].cycle_anchor="body_0";
 const abilityId="fx_density_s16_"+phase+"_sequence";
 trial.abilities[abilityId]=ability;
 parent.sequence_ability_id=abilityId;
 parent.period_s=period;
 parent.windup_s=windup;
 parent.range_px=stage16Range;
 const parentId="fx_density_s16_"+phase+"_attack";
 trial.attacks[parentId]=parent;
 for(const p of boss.phases)if(p.replace_attack_ids.includes(originalId))p.replace_attack_ids=p.replace_attack_ids.map(id=>id===originalId?parentId:id);
}
const boss_density={stage:16,waves_per_source:waves,body_shots_per_wave:bodyCount,guard_shots_per_source_per_wave:guardCount,windup_s:windup,period_s:period,inter_volley_s:gap,range_px:stage16Range,records:bossFanRecords,status:"experimental_not_approved"};
const hash=x=>createHash("sha256").update(x).digest("hex");
const save=(name,data)=>{const bytes=JSON.stringify(data,null,2)+"\n";writeFileSync(join(root,name),bytes);return hash(bytes);};
const cap_sha=save("arkanoid_campaign_v3.fx_cap_only.candidate.json",capOnly);
const fan_sha=save("arkanoid_campaign_v3.fx_density.candidate.json",trial);
writeFileSync(join(root,"arkanoid_campaign_v3.fx_density.manifest.json"),JSON.stringify({status:"unapproved_fixture_only",source_sha:hash(raw),cap_sha,fan_sha,stages,attacks,boss_density,notes:"General fan attacks preserve nominal damage per volley. ST16 boss sequence divides nominal cycle damage over its waves and scales by configured period ratio; real cycle duration, wall damage, and interception can differ. No default activation."},null,2)+"\n");
console.log("FX_DENSITY_CANDIDATES_OK",stages.length,attacks.length);

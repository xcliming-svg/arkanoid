// Integrated exploratory draft, no product writes or engine execution.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
import {createFastModel} from '../fast_sim_core.mjs';import {createMechanismModel} from '../fast_sim_mechanism.mjs';
function integratedSearch(stages,enemies,skills,model,mech,cal,local,prior){
 const defs=Object.fromEntries(skills.map(s=>[s.id,s])),clone=x=>JSON.parse(JSON.stringify(x)),mean=a=>a.reduce((s,x)=>s+x,0)/a.length;
 const roster=s=>JSON.stringify(model.schedule(s).flatMap(e=>e.troops.map(t=>[e.segment,e.formation,t.enemy_id,t.size_px,t.enhanced,t.once,t.count])));
 const ref=stages.map(roster),context=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),fit=id=>context[id]?context[id].alternatives.map(x=>x.k):[context[2].alternatives[0].k,context[9].alternatives[0].k];
 const qs=stages.map(s=>({stage:s.id,tier:s.tier,policy:"P0",seed:501})),original=model.config([]),origDps=[0,7].map((t,i)=>model.build(original,i?16:1,t,"P0").mainPower),global=[];
 function addSkill(changes,id,field,after){const a=field.split("."),before=a.length===2?defs[id][a[0]][a[1]]:defs[id][field];if(Math.abs(after-before)>1e-9)changes.push({table:"skills",id,field,before,after})}
 const late=prior.top[0].numeric_changes.filter(c=>c.table==="skills"&&!["attack","rate","speed","life","split"].includes(c.id));
 for(const [g,rg] of [[3,.12],[4,.16]])for(const motion of [1,1.25,1.5,1.75])for(const enemyHp of [.6,.8])for(const enemyDamage of [.6,.8])for(const rateBase of [.65,.85]){const lateBoost=true;
  const changes=lateBoost?clone(late):[];
  addSkill(changes,"rate","base",rateBase);addSkill(changes,"attack","growth",g);addSkill(changes,"rate","growth",rg);addSkill(changes,"speed","base",270);addSkill(changes,"life","base",12);addSkill(changes,"life","growth",.75);addSkill(changes,"split","effect.damage_scale",.8);
  for(const e of enemies)for(const [field,factor] of [["speed",motion],["hp",enemyHp],["damage",enemyDamage]])if(factor!==1)changes.push({table:"enemies",id:e.id,field,before:e[field],after:e[field]*factor});
  const c=model.config(changes);if(!model.requestAudit(c).valid)throw Error("request contract");
  const early=model.build(c,1,0,"P0").mainPower/origDps[0],later=model.build(c,16,7,"P0").mainPower/origDps[1];
  if(early>2||later/early<1.25)continue;
  global.push({id:`g${g}-r${rg}-v${motion}-hp${enemyHp}-d${enemyDamage}-rate${rateBase}`,changes,earlyMultiplier:early,lateMultiplier:later,motion,lateBoost});
 }
 function schedule(s,f){const changes=[];if(f!==1)for(const [i,g] of s.segments.entries()){
   if(g.repeat<2)continue;const interval=Math.max(1,Math.floor(g.interval*f)),cutoff=g.start+(g.repeat-1)*interval+1;if(interval===g.interval)continue;if(cutoff>g.end)throw Error("schedule beyond segment");
   changes.push({segment:i,interval_before:g.interval,interval_after:interval,request_end_before:g.request_end??g.end,request_end_after:cutoff,request_end_was_present:Object.hasOwn(g,"request_end")});g.interval=interval;g.request_end=cutoff;
  }if(roster(s)!==ref[s.id-1])throw Error("roster change");return changes}
 let runs=0,stageTests=0;
 function evaluate(c,s,q,params,hp,damage,timing){
  const d=c.stages[s.id];d.hp_scale=s.hp_scale*hp;d.damage_scale=s.damage_scale*damage;
  const changes=schedule(d,timing),prep=mech.prepare(c,q),results=params.map(k=>{runs++;const r=mech.run(prep,k);if(![r.progress,r.entry,r.hp].every(x=>Number.isFinite(x)&&x>=0&&x<=1)||r.admitted>r.requested||r.requested>s.expected_count||r.peak>prep.cap+1e-6)throw Error("model accounting");return {progress:r.progress,entry:r.entry,hp:r.hp,won:r.won,peak:r.peak,last:r.last,admitted:r.admitted,requested:r.requested}});
  const progress=Math.min(...results.map(r=>r.progress)),entry=Math.min(...results.map(r=>r.entry)),hpMean=mean(results.map(r=>r.hp)),full=results.every(r=>r.won&&r.entry>=1-1e-9);
  const penalty=Math.max(0,hpMean-.85,.15-hpMean),delta=Math.abs(Math.log(hp))+Math.abs(Math.log(damage))+Math.abs(Math.log(timing));
  const score=.45*progress+.45*entry+.1*(1-penalty)-.005*delta;stageTests++;
  return {stage:s.id,scope:context[s.id]?"HISTORICAL_FIT_LIMITED":"UNVALIDATED_EXTRAPOLATION",hp_factor:hp,damage_factor:damage,timing_factor:timing,hp_scale:d.hp_scale,damage_scale:d.damage_scale,schedule_changes:changes,progress,entry,hpMean,full,score,results};
 }
 const prelim=global.map(p=>{const rows=stages.map((s,i)=>evaluate(model.config(p.changes),s,qs[i],fit(s.id),.55,.55,.8));return {...p,prelimScore:mean(rows.map(r=>r.score)),prelimFull:rows.filter(r=>r.full).length}});
 prelim.sort((a,b)=>b.prelimScore-a.prelimScore||b.prelimFull-a.prelimFull||a.id.localeCompare(b.id));
 const picked=prelim.slice(0,4);
 const candidates=picked.map(p=>{const rows=stages.map((s,i)=>{const options=[];for(const h of [.55,.7,1])for(const d of [.55,.8,1.25])for(const t of [1,.8,.6])options.push(evaluate(model.config(p.changes),s,qs[i],fit(s.id),h,d,t));options.sort((a,b)=>Number(b.full)-Number(a.full)||b.score-a.score||a.hpMean-b.hpMean);return options[0]});return {...p,rows,fullStages:rows.filter(r=>r.full).length,score:mean(rows.map(r=>r.score)),minProgress:Math.min(...rows.map(r=>r.progress)),minEntry:Math.min(...rows.map(r=>r.entry))}});
 candidates.sort((a,b)=>b.fullStages-a.fullStages||b.score-a.score||a.id.localeCompare(b.id));const best=candidates[0],numeric=clone(best.changes);
 for(const r of best.rows)for(const k of ["hp_scale","damage_scale"]){const before=stages[r.stage-1][k];if(Math.abs(r[k]-before)>1e-9)numeric.push({table:"stages",id:r.stage,field:k,before,after:r[k]})}
 const integrated=model.config(numeric);
 for(const row of best.rows){const changes=schedule(integrated.stages[row.stage],row.timing_factor);if(JSON.stringify(changes)!==JSON.stringify(row.schedule_changes))throw Error("integrated schedule mismatch")}
 let parity=0;for(const [i,row] of best.rows.entries()){const prep=mech.prepare(integrated,qs[i]);const replay=fit(row.stage).map(k=>{runs++;const r=mech.run(prep,k);return {progress:r.progress,entry:r.entry,hp:r.hp,won:r.won,peak:r.peak,last:r.last,admitted:r.admitted,requested:r.requested}});if(JSON.stringify(replay)!==JSON.stringify(row.results))throw Error("integrated replay mismatch");parity++}
 return {schema:1,kind:"INTEGRATED_EXPERIMENTAL_DRAFT",acceptance:false,globalCandidates:global.length,stageTests,modelRuns:runs,integratedReplayStages:parity,baselineSignature:cal.baselineSignature,baselineGuard:cal.baselineGuard,selected:{id:best.id,earlyMultiplier:best.earlyMultiplier,lateMultiplier:best.lateMultiplier,fullStages:best.fullStages,minProgress:best.minProgress,minEntry:best.minEntry,score:best.score,numeric_changes:numeric,schedule_changes:best.rows.flatMap(r=>r.schedule_changes.map(g=>({stage:r.stage,...g}))),stages:best.rows},alternatives:candidates.map(c=>({id:c.id,fullStages:c.fullStages,score:c.score,earlyMultiplier:c.earlyMultiplier,lateMultiplier:c.lateMultiplier})),localEvidence:local.all.find(x=>x.speed===.75&&x.life===1.5&&x.attack===1),limitations:["Preliminary common parameter grid; stage tuning independently then integrated replay. No campaign simulation.","Provisional early<=2x nominal DPS and late/early amplification>=1.25 are search constraints, not user-approved final targets.","Historical model fit six stages only; other ten extrapolated. Admission is not engine entry.","Local static physics evidence for speed/life, not all integrated modifications; no measured AFI/ABI. No actual game run."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');const read=p=>fs.readFileSync(path.join(root,p),'utf8');const j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const stages=j('data/legion/stages.json'),enemies=j('data/legion/enemies.json'),tiers=j('tests/legion_tiers.json');const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
const fields=Object.fromEntries(["spring","summer","autumn","winter"].map(s=>{const t=read('data/battlefields/'+s+'.tres');return [s,{width:+t.match(/world_size\s*=\s*Vector2i\((\d+),/)[1],height:+t.match(/world_size\s*=\s*Vector2i\(\d+,\s*(\d+)\)/)[1],wall:+t.match(/wall_top\s*=\s*(\d+)/)[1]}]}));const model=createFastModel(stages,enemies,skills,tiers,fields),mech=createMechanismModel(model),t=Date.now();const result=integratedSearch(stages,enemies,skills,model,mech,j('balance_lab/fun/fast_context_calibration_result.json'),j('balance_lab/fun/local_physics_result.json'),j('balance_lab/fun/fast_fun_screen_result.json'));result.elapsedMs=Date.now()-t;console.log(JSON.stringify(result,null,2));
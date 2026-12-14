// Fixed basic parameters, optimistic row-flow audit and constrained candidate search. No engine launch.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';import {createFastModel} from '../fast_sim_core.mjs';import {createMechanismModel} from '../fast_sim_mechanism.mjs';
function bottleneckSweep(stages,enemies,skills,model,mech,cal,draft,prior){
 const defs=Object.fromEntries(skills.map(s=>[s.id,s])),context=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),fit=id=>context[id]?context[id].alternatives.map(x=>x.k):[context[2].alternatives[0].k,context[9].alternatives[0].k],copy=x=>JSON.parse(JSON.stringify(x)),mean=a=>a.reduce((s,x)=>s+x,0)/a.length;
 const roster=s=>JSON.stringify(model.schedule(s).map(({at,...e})=>e)),ref=stages.map(roster);
 const basicIds=new Set(["attack","rate","speed","life","count"]),fixed=draft.numeric_changes.filter(c=>c.table==="skills"&&basicIds.has(c.id)),current=draft.numeric_changes.filter(c=>c.table!=="stages");
 const change=(base,extra)=>{const map=new Map(base.map(c=>[`${c.table}/${c.id}/${c.field}`,c]));for(const c of extra)map.set(`${c.table}/${c.id}/${c.field}`,c);return [...map.values()]};
 function skill(id,field,after){const a=field.split("."),before=a.length===2?defs[id][a[0]][a[1]]:defs[id][field];return {table:"skills",id,field,before,after}}
 // The 5-segment roster and duration are locked. Adjust segment boundaries
 // only within a front-loading proposal; exact request count is preserved.
 function schedule(s,form){
  const old=stages[s.id-1],delta=[];
  let cursor=0;
  for(const [i,g] of s.segments.entries()){
   const src=old.segments[i],end=i===4?s.duration:Math.round(src.end*form.boundary);
   if(end<=cursor)throw Error("noncontiguous");
   const span=end-cursor,interval=Math.max(1,Math.min(Math.floor(src.interval*form.interval),Math.floor((span-1)/Math.max(1,src.repeat-1))));
   const request_end=cursor+(src.repeat-1)*interval+1;
   if(request_end>end)throw Error("invalid schedule cutoff");
   Object.assign(g,{start:cursor,end,interval,request_end});cursor=end;
   if(src.start!==g.start||src.end!==g.end||src.interval!==g.interval||(src.request_end??src.end)!==g.request_end)delta.push({stage:s.id,segment:i,start_before:src.start,start_after:g.start,end_before:src.end,end_after:g.end,interval_before:src.interval,interval_after:interval,request_end_before:src.request_end??src.end,request_end_after:request_end});
  }
  if(cursor!==s.duration||roster(s)!==ref[s.id-1])throw Error("roster or duration");
  return delta;
 }
 const forms=[{boundary:1,interval:1},{boundary:1,interval:.65},{boundary:.85,interval:.8},{boundary:.7,interval:.7},{boundary:.55,interval:.6}];
 let runs=0,stageTests=0;
 function evaluate(changes,s,hp,damage,form,policy="P0"){
  const c=model.config(changes),st=c.stages[s.id];st.hp_scale=s.hp_scale*hp;st.damage_scale=s.damage_scale*damage;
  const schedule_changes=schedule(st,form),q={stage:s.id,tier:s.tier,policy,seed:501},p=mech.prepare(c,q);
  const rows=fit(s.id).map(k=>{runs++;const r=mech.run(p,k);if(r.admitted>r.requested||r.requested>s.expected_count||r.peak>p.cap+1e-7||![r.progress,r.entry,r.hp].every(x=>Number.isFinite(x)&&x>=0&&x<=1))throw Error("accounting");return {progress:r.progress,entry:r.entry,hp:r.hp,won:r.won,admitted:r.admitted,requested:r.requested,last:r.last}});
  const full=rows.every(r=>r.won&&r.admitted===s.expected_count&&r.entry===1),progress=Math.min(...rows.map(r=>r.progress)),entry=Math.min(...rows.map(r=>r.entry)),endHp=mean(rows.map(r=>r.hp));
  stageTests++;return {stage:s.id,tier:s.tier,policy,scope:context[s.id]?"P0_HISTORICAL_FIT_LIMITED":"UNVALIDATED_EXTRAPOLATION",hp_factor:hp,damage_factor:damage,hp_scale:st.hp_scale,damage_scale:st.damage_scale,form,schedule_changes,full,progress,entry,endHp,score:.45*progress+.45*entry+.1*(1-Math.max(0,endHp-.85,.15-endHp)),rows};
 }
 const rank=(a,b)=>Number(b.full)-Number(a.full)||b.score-a.score||a.endHp-b.endHp;
 // Before further combat search, test optimistic queue admission independent
 // of damage and death. This is a property of this cohort model only.
 function optimistic(s,speedFactor,form){
  const patch=enemies.map(e=>({table:"enemies",id:e.id,field:"speed",before:e.speed,after:e.speed*speedFactor})),c=model.config(patch),st=c.stages[s.id];schedule(st,form);
  const p=mech.prepare(c,{stage:s.id,tier:s.tier,policy:"P0",seed:501});
  return fit(s.id).map(k=>{let q=[],cursor=0,ready=0,admitted=0;for(let t=0;t<s.duration;t++){
    while(cursor<p.pack.length&&p.pack[cursor].at<=t){const e=p.pack[cursor++];if(e.elite.length){const z=q.findIndex(r=>!r.elite);q.splice(z<0?q.length:z,0,...e.elite)}q.push(...e.regular)}
    if(q.length&&ready<t-1)ready=t-1;
    while(q.length&&ready<=t){const r=q.shift();ready+=Math.max(.05,r.clearance*k.row);admitted+=r.count}
   }return {rowFactor:k.row,admitted,entry:admitted/s.expected_count};});
 }
 const capacity=stages.map(s=>{const cases=[1,1.25,1.5,1.75].flatMap(speed=>forms.map(form=>({speed,form,results:optimistic(s,speed,form)})));for(const c of cases)c.minEntry=Math.min(...c.results.map(r=>r.entry));cases.sort((a,b)=>b.minEntry-a.minEntry||a.speed-b.speed);return {stage:s.id,originalSpeedBest:Math.max(...cases.filter(x=>x.speed===1).map(x=>x.minEntry)),maxSpeedBest:cases[0],anyFull:cases.some(x=>x.minEntry===1)}});
 const global=[];
 for(const speed of [1,1.25,1.5,1.75])for(const period of [1,1.75])for(const defense of [1,2,4])for(const active of [1,2]){
  let extra=[];
  for(const e of enemies){extra.push({table:"enemies",id:e.id,field:"speed",before:e.speed,after:e.speed*speed},{table:"enemies",id:e.id,field:"period",before:e.period,after:e.period*period})}
  if(defense>1)extra.push(skill("castleHP","base",defs.castleHP.base*defense),skill("castleHP","growth",Math.min(defs.castleHP.growth*4,defs.castleHP.growth*defense)),skill("repair","growth",defs.repair.growth*defense),skill("def","base",.12),skill("def","growth",.12));
  if(active>1)for(const id of ["bomb","field","chainbomb","frag","split","icicle"])extra.push(skill(id,"effect.damage_scale",Math.min(defs[id].effect.damage_scale*4,(current.find(x=>x.table==="skills"&&x.id===id&&x.field==="effect.damage_scale")?.after??defs[id].effect.damage_scale)*active)));
  const changes=change(current,extra);
  const c=model.config(changes);
  for(const s of fixed){const a=s.field.split("."),d=c.skills[s.id],v=a.length===2?d[a[0]][a[1]]:d[s.field];if(v!==s.after)throw Error("F01 change")}
  if(!model.requestAudit(c).valid)throw Error("invalid request");
  const rows=stages.map(s=>evaluate(changes,s,.55,.55,forms[2]));global.push({id:`v${speed}-p${period}-def${defense}-a${active}`,changes,full:rows.filter(r=>r.full).length,score:mean(rows.map(r=>r.score))});
 }
 global.sort((a,b)=>b.full-a.full||b.score-a.score);
 const selected=global.slice(0,3).map(g=>{const rows=stages.map(s=>{const choices=[];for(const hp of [.55,.75,1])for(const damage of [.55,1,1.25])for(const form of forms)choices.push(evaluate(g.changes,s,hp,damage,form));return choices.sort(rank)[0]});return {...g,rows,full:rows.filter(r=>r.full).length,score:mean(rows.map(r=>r.score))}}).sort((a,b)=>b.full-a.full||b.score-a.score)[0];
 const numeric=copy(selected.changes);
 for(const row of selected.rows)for(const field of ["hp_scale","damage_scale"]){const before=stages[row.stage-1][field];if(row[field]!==before)numeric.push({table:"stages",id:row.stage,field,before,after:row[field]})}
 const c=model.config(numeric);
 let replay=0;for(const row of selected.rows){const s=stages[row.stage-1];const r=evaluate(numeric,s,row.hp_factor,row.damage_factor,row.form);if(JSON.stringify(r.rows)!==JSON.stringify(row.rows))throw Error("replay mismatch");replay++}
 return {schema:1,kind:"FIXED_BASIC_BOTTLENECK_SEARCH",acceptance:false,sourceCandidate:draft.candidate,globalCandidates:global.length,stageTests,modelRuns:runs,optimisticCapacity:capacity,selected:{id:selected.id,fullStages:selected.full,score:selected.score,numeric_changes:numeric,schedule_changes:selected.rows.flatMap(r=>r.schedule_changes),stages:selected.rows},integratedReplayStages:replay,notes:["Basic five values unchanged, all other numeric patches exploratory. Enemy speed/period change invalidates prior candidate binding for F03 until rechecked.","Optimistic queue only removes death, population/crowd cap; not a physical upper bound outside this model.","Stage segment boundaries allowed to change in this search, preserve five contiguous segments, roster and duration. Candidate validator and S16 last packet oracle need updating before use.","Actual engine and economy not executed; no final AFI or actual clear rate."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');const read=p=>fs.readFileSync(path.join(root,p),'utf8');const j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const stages=j('data/legion/stages.json'),enemies=j('data/legion/enemies.json'),tiers=j('tests/legion_tiers.json');const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
const fields=Object.fromEntries(["spring","summer","autumn","winter"].map(s=>{const t=read('data/battlefields/'+s+'.tres');return [s,{width:+t.match(/world_size\s*=\s*Vector2i\((\d+),/)[1],height:+t.match(/world_size\s*=\s*Vector2i\(\d+,\s*(\d+)\)/)[1],wall:+t.match(/wall_top\s*=\s*(\d+)/)[1]}]}));const model=createFastModel(stages,enemies,skills,tiers,fields),mech=createMechanismModel(model),t=Date.now();const result=bottleneckSweep(stages,enemies,skills,model,mech,j('balance_lab/fun/fast_context_calibration_result.json'),j('balance_lab/fun/integrated_draft_v2.json'),j('balance_lab/fun/integrated_fast_result_v2.json'));result.elapsedMs=Date.now()-t;console.log(JSON.stringify(result,null,2));

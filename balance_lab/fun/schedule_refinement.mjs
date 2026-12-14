// Bounded timing refinement of failed stages only.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
import {createFastModel} from '../fast_sim_core.mjs';import {createMechanismModel} from '../fast_sim_mechanism.mjs';
function refineSchedules(stages,model,mech,cal,prior){
 const contexts=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),params=id=>contexts[id]?contexts[id].alternatives.map(x=>x.k):[contexts[2].alternatives[0].k,contexts[9].alternatives[0].k];
 const c=model.config(prior.selected.numeric_changes),copy=x=>JSON.parse(JSON.stringify(x)),ref=stages.map(s=>JSON.stringify(model.schedule(s).map(({at,...r})=>r)));
 let seed=1729;function rnd(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
 function apply(s,changes){for(const ch of changes){const g=s.segments[ch.segment];Object.assign(g,{start:ch.start_after,end:ch.end_after,interval:ch.interval_after,request_end:ch.request_end_after})}if(JSON.stringify(model.schedule(s).map(({at,...r})=>r))!==ref[s.id-1])throw Error("roster");}
 let runs=0,tests=0;function evaluate(id,changes){
  const original=stages[id-1],st=copy(c.stages[id]);apply(st,changes);const cc={...c,stages:{...c.stages,[id]:st}};
  const p=mech.prepare(cc,{stage:id,tier:st.tier,policy:"P0",seed:501}),expected=original.expected_count,lastCount=model.schedule(st).at(-1).troops.reduce((n,t)=>n+t.count,0);
  const rows=params(id).map(k=>{runs++;const r=mech.run(p,k);if(r.admitted>r.requested||r.requested>expected||r.peak>p.cap+1e-7||![r.progress,r.entry,r.hp].every(x=>Number.isFinite(x)&&x>=0&&x<=1))throw Error("accounting");return {progress:r.progress,entry:r.entry,hp:r.hp,won:r.won,admitted:r.admitted,requested:r.requested,last:r.last}});
  const progress=Math.min(...rows.map(r=>r.progress)),entry=Math.min(...rows.map(r=>r.entry)),endHp=rows.reduce((a,b)=>a+b.hp,0)/rows.length,full=rows.every(r=>r.won&&r.admitted===expected&&r.last===lastCount);
  tests++;return {stage:id,progress,entry,endHp,full,rows,changes,expectedLastPacket:lastCount,score:.45*progress+.45*entry+.1*(1-Math.max(0,endHp-.85,.15-endHp))};
 }
 function propose(s,bounds,ratios){let cursor=0;const changes=[],originalLast=model.schedule(s).at(-1).at;
 for(const [i,g] of s.segments.entries()){const end=i===4?s.duration:bounds[i],span=end-cursor,minSpan=g.repeat;if(span<minSpan)return null;const lastLimit=i===4?Math.min(end-1,originalLast):end-1;
  if(lastLimit<cursor+g.repeat-1)return null;const interval=Math.min(Math.floor((lastLimit-cursor)/Math.max(1,g.repeat-1)),Math.max(1,Math.floor(g.interval*ratios[i])));const request_end=cursor+(g.repeat-1)*interval+1;
  if(request_end>end||interval<1)return null;changes.push({stage:s.id,segment:i,start_before:g.start,start_after:cursor,end_before:g.end,end_after:end,interval_before:g.interval,interval_after:interval,request_end_before:g.request_end??g.end,request_end_after:request_end});cursor=end;
 }return changes}
 const best=[];for(const row of prior.selected.stages){
  const old=evaluate(row.stage,row.schedule_changes);if(row.full!==old.full)throw Error("prior model mismatch "+row.stage);let champion=old;
  if(!old.full){
   const s=stages[row.stage-1],seen=new Set(),rank=(a,b)=>Number(b.full)-Number(a.full)||b.score-a.score||b.entry-a.entry||b.progress-a.progress;
   for(let i=0;i<320;i++){
    const bounds=s.segments.slice(0,4).map(g=>Math.round(g.end+(rnd()-.5)*s.duration*.22)),ratios=Array.from({length:5},()=>.65+rnd()*.9),changes=propose(s,bounds,ratios);
    if(!changes)continue;const key=JSON.stringify(changes.map(c=>[c.start_after,c.end_after,c.interval_after]));if(seen.has(key))continue;seen.add(key);const r=evaluate(s.id,changes);if(rank(champion,r)>0)champion=r;
   }
  }
  best.push(champion);
 }
 let replay=0;for(const r of best){const replayed=evaluate(r.stage,r.changes);if(JSON.stringify(r)!==JSON.stringify(replayed))throw Error("replay");replay++}
 return {schema:1,kind:"SCHEDULE_LOCAL_REFINEMENT",acceptance:false,sourceCandidate:prior.selected.id,seed:1729,modelRuns:runs,stageTests:tests,fullStages:best.filter(r=>r.full).length,allEntryStages:best.filter(r=>r.entry===1).length,integratedReplayStages:replay,numeric_changes:prior.selected.numeric_changes,schedule_changes:best.flatMap(r=>r.changes),stages:best,limitations:["Preserves original last request deadline or earlier for modified stages, not necessarily actual arrival time. Exact roster and duration preserved. Fixed P0 fixture tiers; not actual affordability or campaign.","This model's admission only, not actual Godot entry. No engine execution; six historically fit contexts, ten extrapolated."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');const read=p=>fs.readFileSync(path.join(root,p),'utf8');const j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const stages=j('data/legion/stages.json'),enemies=j('data/legion/enemies.json'),tiers=j('tests/legion_tiers.json');const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
const fields=Object.fromEntries(["spring","summer","autumn","winter"].map(s=>{const t=read('data/battlefields/'+s+'.tres');return [s,{width:+t.match(/world_size\s*=\s*Vector2i\((\d+),/)[1],height:+t.match(/world_size\s*=\s*Vector2i\(\d+,\s*(\d+)\)/)[1],wall:+t.match(/wall_top\s*=\s*(\d+)/)[1]}]}));const model=createFastModel(stages,enemies,skills,tiers,fields),mech=createMechanismModel(model),t=Date.now();const result=refineSchedules(stages,model,mech,j('balance_lab/fun/fast_context_calibration_result.json'),j('balance_lab/fun/early_active_sweep_result.json'));result.elapsedMs=Date.now()-t;console.log(JSON.stringify(result,null,2));

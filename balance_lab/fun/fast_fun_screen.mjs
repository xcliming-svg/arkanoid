// Offline exploratory screen; never launches Godot or writes product data.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createFastModel} from '../fast_sim_core.mjs';
import {createMechanismModel} from '../fast_sim_mechanism.mjs';
function fastScreen(stages,enemies,skills,tiers,fields,model,m,validation,search){
 const qs=[{stage:13,tier:5,policy:"P0",seed:501},{stage:16,tier:7,policy:"P0",seed:501}];
 const fits=qs.map(q=>{const f=validation.fits.find(([k])=>k===`${q.stage}/${q.tier}/${q.policy}`)?.[1];if(!f||f.alternatives.length!==3)throw Error("missing prior calibrated coefficients");return f.alternatives.map(z=>z.k)});
 const parents=[{name:"original",changes:[]},...search.ranked.map(x=>({name:x.name,changes:x.changes}))];
 const seen=new Set(),validParents=[],rejected=[];
 for(const p of parents){try{const c=model.config(p.changes);if(!model.requestAudit(c).valid)throw Error("invalid main request");const key=JSON.stringify(p.changes.map(x=>[x.table,x.id,x.field,x.after]).sort());if(!seen.has(key)){seen.add(key);validParents.push(p)}}catch(e){rejected.push({name:p.name,reason:String(e)})}}
 const schedules=[[1,1],[.9,.9],[.8,.8],[.65,.65],[.8,1],[1,.8]];
 function schedulePatch(s,f){
  if(f===1)return [];
  const changes=[];
  for(const [i,g] of s.segments.entries()){
   if(g.repeat<2)continue;
   const interval=Math.max(1,Math.floor(g.interval*f));
   if(interval===g.interval)continue;
   const request_end=g.start+(g.repeat-1)*interval+1;
   if(request_end>g.end)throw Error("schedule exceeds segment");
   changes.push({stage:s.id,segment:i,interval_before:g.interval,interval_after:interval,request_end_before:g.request_end??g.end,request_end_after:request_end});
   g.interval=interval;g.request_end=request_end;
  }
  return changes;
 }
 function roster(s){return JSON.stringify(model.schedule(s).flatMap(e=>e.troops.map(t=>[e.segment,e.formation,t.enemy_id,t.size_px,t.enhanced,t.once,t.count])))}
 const baseRosters=stages.map(roster);
 const out=[],dedup=new Set();let cases=0;
 for(const p of validParents)for(const [f13,f16] of schedules){
  const c=model.config(p.changes),changes=[...schedulePatch(c.stages[13],f13),...schedulePatch(c.stages[16],f16)];
  const key=JSON.stringify([p.name,changes]);if(dedup.has(key))continue;dedup.add(key);
  for(const q of qs){const s=c.stages[q.stage];if(s.duration!==stages[q.stage-1].duration||roster(s)!==baseRosters[q.stage-1])throw Error("schedule roster changed")}
  const results=qs.map((q,i)=>{const prep=m.prepare(c,q);const runs=fits[i].map(k=>{cases++;const r=m.run(prep,k);if(![r.progress,r.entry,r.hp].every(x=>Number.isFinite(x)&&x>=0&&x<=1)||r.admitted>r.requested||r.requested>prep.s.expected_count||r.peak>prep.cap+1e-6)throw Error("approximate model accounting");return {progress:r.progress,entry:r.entry,hp:r.hp,won:r.won,peak:r.peak,requested:r.requested,admitted:r.admitted,last:r.last,dps:r.dps,launchAcceptance:r.launchAcceptance}});return {stage:q.stage,runs,minProgress:Math.min(...runs.map(r=>r.progress)),minEntry:Math.min(...runs.map(r=>r.entry)),minHP:Math.min(...runs.map(r=>r.hp)),allWin:runs.every(r=>r.won)}});
  const robustFull=results.every(r=>r.allWin&&r.minEntry>=1-1e-9);
  const minProgress=Math.min(...results.map(x=>x.minProgress)),minEntry=Math.min(...results.map(x=>x.minEntry));
  // Selection only: bottleneck progression and exposure; not AFI or ABI.
  const screeningScore=.5*minProgress+.5*minEntry;
  out.push({parent:p.name,factors:[f13,f16],numeric_changes:p.changes,schedule_changes:changes,results,robustFull,screeningScore});
 }
 out.sort((a,b)=>b.screeningScore-a.screeningScore||a.schedule_changes.length-b.schedule_changes.length||a.parent.localeCompare(b.parent));
 const baseline=out.find(x=>x.parent==="original"&&x.factors.every(f=>f===1));
 if(!baseline)throw Error("missing baseline");
 const top=out.slice(0,5);
 // Only top candidates are extrapolated to all 16 stages using the focus-fit parameter sets.
 // This is uncalibrated elsewhere and intentionally not used as a completion gate.
 const screening16=top.slice(0,3).map(row=>{
  const c=model.config(row.numeric_changes);
  schedulePatch(c.stages[13],row.factors[0]);schedulePatch(c.stages[16],row.factors[1]);
  return {parent:row.parent,factors:row.factors,stages:stages.map(s=>{
   const q={stage:s.id,tier:s.tier,policy:"P0",seed:501},p=m.prepare(c,q);
   const results=(s.id===13?fits[0]:s.id===16?fits[1]:[fits[0][0],fits[1][0]]).map(k=>{cases++;return m.run(p,k)});
   return {stage:s.id,scope:s.id===13||s.id===16?"historical-fit":"unvalidated-extrapolation",minProgress:Math.min(...results.map(r=>r.progress)),minEntry:Math.min(...results.map(r=>r.entry)),allWin:results.every(r=>r.won),minHp:Math.min(...results.map(r=>r.hp))};
  })};
 });
 return {schema:1,kind:"FAST_EXPLORATION_ONLY",acceptance:false,AFI:null,ABI:null,parents:validParents.length,rejected,candidates:out.length,modelRuns:cases,robustFull:out.filter(r=>r.robustFull).length,baseline,top,screening16,ranked:out.map(({parent,factors,screeningScore,robustFull,results})=>({parent,factors,screeningScore,robustFull,results})),limitations:["Saved historical fit coefficients, not re-trained; current full source hash not checked in this run","No per-ball reflection, exact collision, player action, economy or actual gameplay.","Schedule compression preserves segment totals, troop order and duration, not proof of entry; existing candidate executor cannot apply these schedule changes yet.","S01–S12 and S14–S15 extrapolated from ST13/ST16 coefficients; never certify those stages.","No actual Godot run. No new human fun calibration."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');
const read=p=>fs.readFileSync(path.join(root,p),'utf8');const json=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const stages=json('data/legion/stages.json'),enemies=json('data/legion/enemies.json'),tiers=json('tests/legion_tiers.json');
const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
const fields=Object.fromEntries(["spring","summer","autumn","winter"].map(s=>{const t=read('data/battlefields/'+s+'.tres');return [s,{width:Number(t.match(/world_size\s*=\s*Vector2i\((\d+),/)[1]),height:Number(t.match(/world_size\s*=\s*Vector2i\(\d+,\s*(\d+)\)/)[1]),wall:Number(t.match(/wall_top\s*=\s*(\d+)/)[1])}]}));
const validation=json('build/legion/balance_lab/fast-sim/mechanism-validation.json'),search=json('build/legion/balance_lab/fast-sim/mechanism-search.json'),base=json('build/legion/balance_lab/runs/68D77518F71A3B24A46BB4A6A36C66AD62DE63317759AD336825712AA62CCDF1/representative.report.json');
if(JSON.stringify(stages)!==JSON.stringify(base.stage_snapshot)||JSON.stringify(enemies)!==JSON.stringify(base.enemy_snapshot)||skills.length!==39||!validation.sourceHashChecked)throw Error('baseline mismatch');
const model=createFastModel(stages,enemies,skills,tiers,fields),m=createMechanismModel(model),t=Date.now();
const result=fastScreen(stages,enemies,skills,tiers,fields,model,m,validation,search);result.elapsedMs=Date.now()-t;result.baseline_signature=base.signature;result.baseline_guard=base.guard;
console.log(JSON.stringify(result,null,2));

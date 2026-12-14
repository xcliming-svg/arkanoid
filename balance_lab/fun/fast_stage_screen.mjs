// Offline exploratory screen; never launches Godot or writes product data.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createFastModel} from '../fast_sim_core.mjs';
import {createMechanismModel} from '../fast_sim_mechanism.mjs';
function stageScreen(stages,model,m,validation,previous){
 const fits=validation.fits.map(([key,f])=>({key,params:f.alternatives.map(x=>x.k)}));
 const parent=previous.top[0];if(!parent||previous.kind!=="FAST_EXPLORATION_ONLY"||previous.acceptance!==false)throw Error("invalid parent report");
 const baseConfig=model.config(parent.numeric_changes);if(!model.requestAudit(baseConfig).valid)throw Error("invalid parent count");
 const out=[];let total=0,modelRuns=0;
 const factors=[.55,.7,.85,1,1.25];
 function compress(s,f){let changes=[];for(const [i,g] of s.segments.entries()){
  if(f===1||g.repeat<2)continue;const interval=Math.max(1,Math.floor(g.interval*f));if(interval===g.interval)continue;
  const cutoff=g.start+(g.repeat-1)*interval+1;if(cutoff>g.end)throw Error("cutoff");
  changes.push({stage:s.id,segment:i,interval_before:g.interval,interval_after:interval,request_end_before:g.request_end??g.end,request_end_after:cutoff});
  g.interval=interval;g.request_end=cutoff;
 }return changes;}
 function roster(s){return JSON.stringify(model.schedule(s).flatMap(e=>e.troops.map(t=>[e.segment,e.formation,t.enemy_id,t.size_px,t.enhanced,t.once,t.count])))}
 for(const s of stages){
  const q={stage:s.id,tier:s.tier,policy:"P0",seed:501};
  const fit=fits.find(f=>f.key===`${s.id}/${s.tier}/P0`),params=fit?fit.params:fits.map(f=>f.params[0]);
  const ref=roster(s),rows=[],seen=new Set();
  for(const hp of factors)for(const damage of factors)for(const timing of [1,.8,.65]){
   const changes=parent.numeric_changes.filter(c=>!(c.table==="stages"&&Number(c.id)===s.id&&["hp_scale","damage_scale"].includes(c.field)));
   for(const [field,f] of [["hp_scale",hp],["damage_scale",damage]])if(f!==1)changes.push({table:"stages",id:s.id,field,before:s[field],after:s[field]*f});
   const c=model.config(changes),schedule_changes=compress(c.stages[s.id],timing);
   const k=JSON.stringify([hp,damage,schedule_changes]);if(seen.has(k))continue;seen.add(k);
   if(c.stages[s.id].duration!==s.duration||roster(c.stages[s.id])!==ref)throw Error("fixed contract changed");
   const p=m.prepare(c,q),runs=params.map(k=>{modelRuns++;const r=m.run(p,k);if(![r.progress,r.entry,r.hp].every(x=>Number.isFinite(x)&&x>=0&&x<=1)||r.admitted>r.requested||r.requested>s.expected_count||r.peak>p.cap+1e-6)throw Error("invalid result");return {progress:r.progress,entry:r.entry,hp:r.hp,won:r.won,peak:r.peak,last:r.last};});
   const minProgress=Math.min(...runs.map(r=>r.progress)),minEntry=Math.min(...runs.map(r=>r.entry)),allWin=runs.every(r=>r.won),full=allWin&&minEntry>=1-1e-9;
   const meanHP=runs.reduce((a,r)=>a+r.hp,0)/runs.length, hpPenalty=Math.max(0,.25-meanHP,meanHP-.75); // provisional tension proxy, not AFI
   const distance=Math.abs(Math.log(hp))+Math.abs(Math.log(damage))+Math.abs(Math.log(timing));
   rows.push({hp_factor:hp,damage_factor:damage,timing_factor:timing,hp_scale:c.stages[s.id].hp_scale,damage_scale:c.stages[s.id].damage_scale,schedule_changes,runs,minProgress,minEntry,allWin,full,meanHP,hpPenalty,distance});
  }
  rows.sort((a,b)=>Number(b.full)-Number(a.full)||Math.min(b.minProgress,b.minEntry)-Math.min(a.minProgress,a.minEntry)||b.minEntry-a.minEntry||b.minProgress-a.minProgress||a.hpPenalty-b.hpPenalty||a.distance-b.distance);
  total+=rows.length;out.push({stage:s.id,calibration:fit?"HISTORICAL_FIT":"UNVALIDATED_EXTRAPOLATION",evaluated:rows.length,fullCount:rows.filter(x=>x.full).length,best:rows[0],top:rows.slice(0,3)});
 }
 return {schema:1,kind:"FAST_STAGE_LOCAL_EXPLORATION",acceptance:false,parent:parent.parent,parent_numeric_changes:parent.numeric_changes,stageCandidates:total,modelRuns,stages:out,fullStages:out.filter(x=>x.best.full).length,calibratedFullStages:out.filter(x=>x.calibration==="HISTORICAL_FIT"&&x.best.full).length,AFI:null,ABI:null,notes:["All stages share the parent's skill and enemy numeric changes; individual stage HP/damage/timing sweeps are independent and NOT combined or verified as a campaign.","Historical coefficients, not re-trained. Outside S13/S16 unvalidated extrapolation.","HP penalty .25.. .75 is an experimental ranking tie-break only, not a validated tension or fun target.","No actual collision, economics, retries, player agency or product execution."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');
const read=p=>fs.readFileSync(path.join(root,p),'utf8');const json=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const stages=json('data/legion/stages.json'),enemies=json('data/legion/enemies.json'),tiers=json('tests/legion_tiers.json');
const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
const fields=Object.fromEntries(["spring","summer","autumn","winter"].map(s=>{const t=read('data/battlefields/'+s+'.tres');return [s,{width:Number(t.match(/world_size\s*=\s*Vector2i\((\d+),/)[1]),height:Number(t.match(/world_size\s*=\s*Vector2i\(\d+,\s*(\d+)\)/)[1]),wall:Number(t.match(/wall_top\s*=\s*(\d+)/)[1])}]}));
const validation=json('build/legion/balance_lab/fast-sim/mechanism-validation.json'),previous=json('balance_lab/fun/fast_fun_screen_result.json'),base=json('build/legion/balance_lab/runs/68D77518F71A3B24A46BB4A6A36C66AD62DE63317759AD336825712AA62CCDF1/representative.report.json');
if(JSON.stringify(stages)!==JSON.stringify(base.stage_snapshot)||JSON.stringify(enemies)!==JSON.stringify(base.enemy_snapshot)||skills.length!==39||!validation.sourceHashChecked||previous.baseline_signature!==base.signature||previous.baseline_guard!==base.guard)throw Error('baseline mismatch');
const model=createFastModel(stages,enemies,skills,tiers,fields),m=createMechanismModel(model),t=Date.now();
const result=stageScreen(stages,model,m,validation,previous);result.elapsedMs=Date.now()-t;result.baseline_signature=base.signature;result.baseline_guard=base.guard;
console.log(JSON.stringify(result,null,2));

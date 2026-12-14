// Historical calibration; no Godot or product writes.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';import {createFastModel} from '../fast_sim_core.mjs';import {createMechanismModel} from '../fast_sim_mechanism.mjs';
function calibrateContexts(stages,enemies,model,m,base,history){
 if(JSON.stringify(stages)!==JSON.stringify(base.stage_snapshot)||JSON.stringify(enemies)!==JSON.stringify(base.enemy_snapshot))throw Error("baseline catalog drift");
 const groups=[{name:"baseline",changes:[],r:base}],rejected=[],seen=new Set(["[]"]);
 for(const {name,p,r} of history){
  try{
   if(p.baseline_signature!==base.signature||p.baseline_guard!==base.guard||r.completed!==r.planned||r.pending!==0||r.errors!==0||r.rows.length!==r.completed||r.engine!==base.engine||r.fingerprint?.guard!==r.guard||r.fingerprint?.signature!==r.signature)throw Error("report identity");
   const c=model.config(p.changes);
   for(const [table,snap,keys] of [["stages",r.stage_snapshot,["hp_scale","damage_scale","duration","expected_count","expected_enhanced"]],["enemies",r.enemy_snapshot,["hp","damage","speed","period"]]]){
    if(snap.length!==Object.keys(c[table]).length)throw Error("snapshot count");
    for(const row of snap)for(const k of keys)if(!Number.isFinite(row[k])||Math.abs(row[k]-c[table][row.id][k])>1e-7*Math.max(1,Math.abs(row[k])))throw Error("snapshot mismatch");
   }
   const key=JSON.stringify(p.changes.map(c=>[c.table,String(c.id),c.field,c.after]).sort((a,b)=>JSON.stringify(a).localeCompare(JSON.stringify(b))));
   if(seen.has(key))throw Error("duplicate numeric patch");seen.add(key);
   groups.push({name,changes:p.changes,r});
  }catch(e){rejected.push({name,reason:String(e)})}
 }
 const contexts=[],grid=m.grid,mean=x=>x.reduce((a,b)=>a+b,0)/x.length;let runs=0;
 for(const s of stages){
  const q={stage:s.id,tier:s.tier,policy:"P0",seed:501},samples=[];
  for(const g of groups){
   const rows=g.r.rows.filter(r=>r.stage===q.stage&&r.tier===q.tier&&r.policy==="P0"&&r.status==="COMPLETED"&&r.aim==="legacy"&&r.upgrades==="none"&&r.element==="mixed"&&!r.loadout);
   if(!rows.length)continue;
   const actual={progress:mean(rows.map(r=>r.progress)),entry:mean(rows.map(r=>r.planned_entry_rate)),hp:mean(rows.map(r=>r.hp_end_ratio)),dps:mean(rows.map(r=>r.dps)),basicDps:mean(rows.map(r=>r.basic_dps)),winRate:mean(rows.map(r=>+r.won))};
   if(!Object.values(actual).every(Number.isFinite))throw Error("invalid target");
   const prep=m.prepare(model.config(g.changes),q),predictions=grid.map(k=>{runs++;return m.run(prep,k)});
   samples.push({group:g.name,actual,caseCount:rows.length,predictions});
  }
  if(samples.length<3)continue;
  const loss=(p,a)=>2*(p.progress-a.progress)**2+2*(p.entry-a.entry)**2+.5*(p.hp-a.hp)**2+.15*Math.log((p.dps+10)/(a.dps+10))**2+.1*Math.log((p.basicDps+10)/(a.basicDps+10))**2+.15*(+p.won-a.winRate)**2;
  const fit=list=>grid.map((k,i)=>({index:i,k,loss:mean(list.map(s=>loss(s.predictions[i],s.actual)))})).sort((a,b)=>a.loss-b.loss);
  const estimate=(s,list)=>{const f=fit(list)[0],p=s.predictions[f.index];return {group:s.group,actual:s.actual,predicted:{progress:p.progress,entry:p.entry,hp:p.hp,won:p.won},parameters:f.k}};
  const loo=samples.map(s=>estimate(s,samples.filter(x=>x!==s))),last=samples.filter(x=>/^r[67]-/.test(x.group)),train=samples.filter(x=>!/^r[67]-/.test(x.group)),recent=last.length&&train.length>=3?last.map(s=>estimate(s,train)):[];
  const metrics=rows=>rows.length?{n:rows.length,progressMAE:mean(rows.map(x=>Math.abs(x.predicted.progress-x.actual.progress))),entryMAE:mean(rows.map(x=>Math.abs(x.predicted.entry-x.actual.entry))),hpMAE:mean(rows.map(x=>Math.abs(x.predicted.hp-x.actual.hp))),falseWins:rows.filter(x=>x.predicted.won&&x.actual.winRate===0).length}:null;
  contexts.push({stage:s.id,tier:s.tier,groups:samples.length,cases:samples.reduce((a,b)=>a+b.caseCount,0),actualWins:samples.filter(x=>x.actual.winRate>0).length,alternatives:fit(samples).slice(0,3),loo:metrics(loo),recent:metrics(recent),looRows:loo,recentRows:recent});
 }
 return {schema:1,kind:"HISTORICAL_CONTEXT_CALIBRATION",acceptance:false,baselineSignature:base.signature,baselineGuard:base.guard,acceptedGroups:groups.map(x=>x.name),rejected,modelRuns:runs,contexts,limitations:["Selected historical round winners; not independent new holdout. Group averages, no seed prediction.","Source hashes and individual raw log hashes not rechecked; numeric stage/enemy snapshots and report identities checked.","All-loss contexts cannot establish actual win calibration. New schedule and growth changes outside historical validation.","Model admission approximation is not actual engine entry."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');const read=p=>fs.readFileSync(path.isAbsolute(p)?p:path.join(root,p),'utf8');const json=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const stages=json('data/legion/stages.json'),enemies=json('data/legion/enemies.json'),tiers=json('tests/legion_tiers.json');
const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
const fields=Object.fromEntries(["spring","summer","autumn","winter"].map(s=>{const t=read('data/battlefields/'+s+'.tres');return [s,{width:Number(t.match(/world_size\s*=\s*Vector2i\((\d+),/)[1]),height:Number(t.match(/world_size\s*=\s*Vector2i\(\d+,\s*(\d+)\)/)[1]),wall:Number(t.match(/wall_top\s*=\s*(\d+)/)[1])}]}));
const base=json('build/legion/balance_lab/runs/68D77518F71A3B24A46BB4A6A36C66AD62DE63317759AD336825712AA62CCDF1/representative.report.json'),history=json('build/legion/balance_lab/tuning-v2.1-continuation/round-history.json'),items=history.map(h=>({name:h.best.name,p:json(h.best.patch),r:json(h.best.report)}));const model=createFastModel(stages,enemies,skills,tiers,fields),m=createMechanismModel(model),t=Date.now();const result=calibrateContexts(stages,enemies,model,m,base,items);result.elapsedMs=Date.now()-t;console.log(JSON.stringify(result,null,2));

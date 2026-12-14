import fs from "node:fs/promises";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {performance} from "node:perf_hooks";
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {createFastModel} from "./fast_sim_core.mjs";
import {loadFastDataset} from "./fast_sim_data.mjs";
import {searchFast} from "./fast_sim_search.mjs";
import {createMechanismModel} from "./fast_sim_mechanism.mjs";

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),"..");
const args=process.argv.slice(2), mode=args[0]??"audit";
const opt=(k,d)=>{const i=args.indexOf(k);return i<0?d:args[i+1];};
const integer=(k,d,min,max)=>{const n=Number(opt(k,d));if(!Number.isInteger(n)||n<min||n>max)throw Error("invalid "+k);return n;};
const read=p=>fs.readFile(p,"utf8");
async function verifyFiles(base,fingerprint,paths){
 const index=new Map([...fingerprint.files,...(fingerprint.extra_files??[])].map(f=>[f.path.replace(/\\/g,"/").replace(/^\//,""),f.sha256.toUpperCase()]));
 await Promise.all(paths.map(async f=>{
  const expected=index.get(f);
  if(!expected)throw Error("missing source hash "+f);
  const actual=createHash("sha256").update(await fs.readFile(path.join(base,f))).digest("hex").toUpperCase();
  if(actual!==expected)throw Error("source hash differs "+f);
 }));
}
const out=path.join(root,"build","legion","balance_lab","fast-sim");
async function write(name,obj){await fs.mkdir(out,{recursive:true});const dst=path.join(out,name),tmp=dst+".tmp";await fs.writeFile(tmp,JSON.stringify(obj,null,2)+"\n");await fs.rename(tmp,dst);}
function check(data){
 const {model,stages}=data, c=model.config([]);
 assert.equal(stages.length,16);
 for(const s of stages){let events=model.schedule(s);assert.equal(events.flatMap(e=>e.troops).reduce((a,t)=>a+t.count,0),s.expected_count);assert.equal(events.flatMap(e=>e.troops).reduce((a,t)=>a+(t.enhanced?t.count:0),0),s.expected_enhanced);
  const r=model.raw(c,{stage:s.id,tier:s.tier,policy:"P0",seed:501}).raw;
  assert.ok(r.entered<=r.requested&&r.requested<=s.expected_count&&r.kills<=r.entered+1);assert.ok([r.entry,r.progress,r.hp].every(n=>Number.isFinite(n)&&n>=0&&n<=1));}
 assert.throws(()=>model.config([{table:"stages",id:16,field:"duration",before:900,after:60}]));
 assert.throws(()=>model.config([{table:"enemies",id:41,field:"hp",before:45,after:0}]));
 assert.throws(()=>model.config([{table:"skills",id:"coin",field:"growth",before:.1,after:1}]));
 const q={stage:16,tier:7,policy:"P0",seed:501};
 const a=model.predict(c,q),b=model.predict(c,q);assert.deepEqual(a,b);assert.equal(a.acceptance,false);
 assert.equal(model.predict(c,{stage:1,tier:7,policy:"P3",seed:501}).source,"untrained");
 assert.ok(data.accepted.length>0,"no historical candidate passed source checks");
 assert.ok(model.requestAudit(c).valid);
 const invalid=model.config([{table:"skills",id:"count",field:"base",before:1,after:2}]);
 assert.equal(model.requestAudit(invalid).valid,false);
 assert.equal(model.build(invalid,16,7,"P0").mainPower,0);
 assert.equal(model.build(invalid,16,7,"P0").mainCount,5);
 assert.equal(model.build(c,16,7,"P0").mainCount,4);
 assert.ok(model.build(c,16,7,"P0").mainPower>0);
 return {status:"PASS",scheduleCases:16,expectedST16:13634,expectedST16Enhanced:2450,acceptance:false};
}
try{
 if(!["audit","validate","predict","search","mechanism"].includes(mode))throw Error("usage: node balance_lab/fast_sim.mjs audit|validate|predict|search|mechanism [--limit 0] [--count 512] [--patch path] [--stage 16] [--tier 7] [--policy P0]");
 const start=performance.now(),data=await loadFastDataset(read,root,createFastModel,integer("--limit",0,0,200),verifyFiles);
 const {model}=data,loadMs=performance.now()-start, selftest=check(data);
 const historicalRequestAudit=data.accepted.map(x=>({name:x.name,...model.requestAudit(model.config(x.changes))}));
 const evidence={kind:"exploration-only",acceptance:false,selftest,loadMs,baselineRows:data.baselineRows,accepted:data.accepted.map(({name,cases,report,patch})=>({name,cases,report,patch})),rejected:data.rejected,missingFocus:data.missingFocus,sourceHashChecked:data.sourceHashChecked,trainingRows:[...model.contexts.values()].reduce((n,a)=>n+a.length,0),contexts:model.contexts.size,historicalRequestAudit};
 if(mode==="audit"||mode==="validate"){
  const v=model.validate();const {results,...metrics}=v;
  const {results:strictRows,...strict}=model.validate(null,true);
  const recent=data.accepted.filter(x=>/^r[5678]-/.test(x.name)).map(x=>x.name);
  const {results:recentRows,...recentHoldout}=model.validate(recent,true);
  const c=model.config(data.accepted[0].changes),q={stage:16,tier:7,policy:"P0",seed:501};let timings=[];
  for(let i=0;i<10;i++)model.predict(c,q);
  for(let i=0;i<100;i++){const t=performance.now();model.predict(c,q);timings.push(performance.now()-t);}
  timings.sort((a,b)=>a-b);
  evidence.validation=metrics;evidence.strictValidation=strict;evidence.recentHoldout=recentHoldout;evidence.recentHoldoutGroups=recent;evidence.benchmark={stage:16,cases:100,meanMs:timings.reduce((a,b)=>a+b,0)/timings.length,p50Ms:timings[49],p95Ms:timings[94],maxMs:timings[99],excludesDatasetLoad:true};
  await write("validation.json",{...evidence,results,strictRows,recentRows});console.log("FAST_SIM_VALIDATION "+JSON.stringify({...evidence,accepted:evidence.accepted.length,rejected:evidence.rejected, recentHoldoutGroups:recent.length}));
 }
 if(mode==="audit"||mode==="search"){
  const t=performance.now(),s=searchFast(model,data,integer("--count",512,1,100000));s.elapsedMs=performance.now()-t;assert.equal(s.requested,s.evaluated+s.duplicate+s.equivalent+s.skipped);assert.ok(s.ranked.every(x=>!x.acceptance));await write("search.json",s);console.log("FAST_SIM_SEARCH "+JSON.stringify({...s,ranked:s.ranked.slice(0,3).map(x=>({name:x.name,score:x.score,stage13:x.stage13.predicted,stage16:x.stage16.predicted,extrapolated13:x.stage13.extrapolated,extrapolated16:x.stage16.extrapolated,outOfDomain:x.outOfDomain}))}));
 }
 if(mode==="mechanism"){
  const fitStart=performance.now(),m=createMechanismModel(model),fitMs=performance.now()-fitStart;
  for(const s of data.stages){
   const c=model.config([]),q={stage:s.id,tier:s.tier,policy:"P0",seed:501},p=m.prepare(c,q),r=m.run(p,m.grid[0]);
   assert.ok(r.admitted<=r.requested&&r.requested<=s.expected_count&&r.kills<=r.admitted+1);
   assert.ok(Number.isFinite(r.dps)&&Number.isFinite(r.hp));
  }
  const v=m.validate(),h=m.validate(true),compact=x=>Object.fromEntries(Object.entries(x.contexts).map(([k,{results,...z}])=>[k,z]));
  const parent=data.accepted.find(x=>x.name===data.rank[0]?.name)??data.accepted[0],c=model.config(parent.changes),q={stage:16,tier:7,policy:"P0",seed:501};
  let times=[];for(let i=0;i<100;i++){const t=performance.now();m.predict(c,q);times.push(performance.now()-t);}times.sort((a,b)=>a-b);
  const t=performance.now(),s=searchFast(model,data,integer("--count",2000,1,100000),m);
  s.elapsedMs=performance.now()-t;assert.equal(s.requested,s.evaluated+s.duplicate+s.equivalent+s.skipped);
  assert.ok(s.ranked.every(r=>r.requestAudit.valid&&!r.acceptance));
  for(const r of [...s.ranked,...s.repairOnly]){
   const c=model.config(r.changes);r.envelope13=m.envelope(c,{stage:13,tier:5,policy:"P0",seed:501});r.envelope16=m.envelope(c,q);
  }
  const report={kind:"mechanism-exploration-only",acceptance:false,sourceHashChecked:data.sourceHashChecked,accepted:data.accepted.length,rejected:data.rejected,invalidHistorical:historicalRequestAudit.filter(x=>!x.valid),fitMs,fits:[...m.fits],cv:v,holdout:h,benchmark:{meanMs:times.reduce((a,b)=>a+b,0)/times.length,p95Ms:times[94],maxMs:times[99]},profile16:s.profile16};
  await write("mechanism-validation.json",report);await write("mechanism-search.json",s);
  const patchNames=new Set(),patches=[];
  for(const r of [...s.repairOnly,...s.ranked.filter(x=>x.category==="mechanism").slice(0,4)]){
   const name="mechanism-"+r.name+"-"+r.parent; if(patchNames.has(name))continue;patchNames.add(name);
   const patch={name,baseline_signature:data.baseSignature,baseline_guard:data.baseGuard,hypothesis:"Exploratory request-valid candidate; no game rule change; requires real engine validation",changes:r.changes};
   await write(name+".patch.json",patch);patches.push({name,patch_file:path.join(out,name+".patch.json")});
  }
  await write("mechanism-proposals.json",{acceptance:false,patches});
  console.log("FAST_SIM_MECHANISM "+JSON.stringify({...report,cv:compact(v),holdout:compact(h),invalidHistorical:report.invalidHistorical.length}));
  console.log("FAST_SIM_MECHANISM_SEARCH "+JSON.stringify({requested:s.requested,evaluated:s.evaluated,duplicate:s.duplicate,equivalent:s.equivalent,skipped:s.skipped,elapsedMs:s.elapsedMs,diagnostics:s.diagnostics,repairOnly:s.repairOnly.map(r=>({name:r.name,parent:r.parent,stage13:r.mechanism13,stage16:r.mechanism16,outOfDomain:r.outOfDomain})),patches,acceptance:false}));
 }
 if(mode==="predict"){
  const stage=integer("--stage",16,1,16), tier=integer("--tier",data.stages[stage-1].tier,0,7),policy=opt("--policy","P0"),patch=opt("--patch","");
  const changes=patch?JSON.parse((await read(path.resolve(patch))).replace(/^\uFEFF/,"")).changes:[];
  const r=model.predict(model.config(changes),{stage,tier,policy,seed:501});console.log(JSON.stringify(r,null,2));
 }
 console.log("FAST_SIM_OK");
}catch(e){console.error("FAST_SIM_ERROR "+(e.stack??e));process.exitCode=1;}

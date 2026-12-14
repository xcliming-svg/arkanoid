export function searchFast(model,data,count=512,mechanism=null){
 const parent=data.accepted.find(x=>x.name===data.rank[0]?.name)??data.accepted[0];
 if(!parent)throw Error("no verified parent");
 const key=x=>`${x.table}/${x.id}/${x.field}`;
 const known=new Map();
 for(const a of data.accepted)for(const x of a.changes){
  if(!known.has(key(x)))known.set(key(x),{...x,values:new Set([x.before])});
  known.get(key(x)).values.add(x.after);
 }
 // Only observed, already permitted parameter dimensions. Extend within original
 // bounds, never change spawn schedule, IDs, rules or protected economy skills.
 const dims=[...known.values()].filter(x=>x.table!=="stages"||[13,16].includes(Number(x.id))).filter(x=>x.before>0);
 const focusQ13={stage:13,tier:5,policy:"P0",seed:501},focusQ16={stage:16,tier:7,policy:"P0",seed:501};
 const parentScores=data.accepted.map(a=>{const c=model.config(a.changes);return {a,s13:model.predict(c,focusQ13),s16:model.predict(c,focusQ16)};}).filter(x=>x.s13.predicted&&x.s16.predicted);
 const leader13=[...parentScores].sort((a,b)=>b.s13.predicted.progress-a.s13.predicted.progress)[0]?.a??parent;
 const leader16=[...parentScores].sort((a,b)=>b.s16.predicted.entry-a.s16.predicted.entry)[0]?.a??parent;
 const parents=[...new Map([parent,leader13,leader16].map(p=>[p.name,p])).values()];
 const parentPrediction=parentScores.find(x=>x.a.name===parent.name);
 const seed0=18347;let seed=seed0;const rand=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296);
 const seen=new Set(data.accepted.map(x=>JSON.stringify(x.changes.map(c=>[key(c),c.after]).sort((a,b)=>a[0].localeCompare(b[0]))))), rows=[];
 let skipped=0,duplicate=0,equivalent=0;
 const pairKey=(a,b)=>model.featureKey(a)+"|"+model.featureKey(b);
 const pairSeen=new Set(data.accepted.map(a=>{const c=model.config(a.changes);return pairKey(model.raw(c,focusQ13),model.raw(c,focusQ16));}));
 const relevance=new Set(data.stages.filter(s=>[13,16].includes(s.id)).flatMap(s=>s.segments.flatMap(g=>g.troops.map(t=>t.enemy_id))));
 const relevantDims=dims.filter(d=>d.table!=="enemies"||relevance.has(Number(d.id)));
 if(!relevantDims.length)throw Error("no relevant dimensions");
 const baseConfig=model.config([]),parentConfig=model.config(parent.changes);
 const profile16=mechanism?.profile(parentConfig,focusQ16)??null;
 const rowIds=profile16?.slowestRowWork.map(x=>x.id)??[];
 const plannedSweeps=mechanism?[1,2,4,8,rowIds.length].filter((x,i,a)=>x>0&&a.indexOf(x)===i).flatMap(n=>[1.45,1.60,1.75].map(factor=>({n,factor}))):[];
 // Explore every row-bottleneck species speed within the pre-existing bound.
 for(const id of rowIds){const e=baseConfig.enemies[id];if(!relevantDims.some(x=>x.table==="enemies"&&x.id===id&&x.field==="speed"))relevantDims.push({table:"enemies",id,field:"speed",before:e.speed,values:new Set([e.speed,e.speed*1.45,e.speed*1.60,e.speed*1.75])});}
 for(let i=0;i<count;i++){
  const chosen=parents[i%parents.length],parentMap=new Map(chosen.changes.map(x=>[key(x),{...x}]));
  if(i>=parents.length&&i%4===0){for(const x of (i%8===0?leader13:leader16).changes){if(x.table==="stages"||!parentMap.has(key(x)))parentMap.set(key(x),{...x});}}
  const sweep=plannedSweeps[i-parents.length];
  if(sweep){for(const id of rowIds.slice(0,sweep.n)){
   const before=baseConfig.enemies[id].speed,k=`enemies/${id}/speed`,prev=parentMap.get(k)?.after??before,after=Math.max(prev,before*sweep.factor);
   if(after!==before)parentMap.set(k,{table:"enemies",id,field:"speed",before,after});
  }}
  const mutations=i<parents.length||sweep||i%17===0?0:1+Math.floor(rand()*5);
  for(let j=0;j<mutations;j++){
   const d=relevantDims[Math.floor(rand()*relevantDims.length)],vals=[...d.values],prev=parentMap.get(key(d))?.after??d.before;
   let v;
   if(rand()<.55)v=vals[Math.floor(rand()*vals.length)];
   else{
    let lo=d.table==="enemies"?d.before*.6:d.table==="stages"?d.before*.55:d.before*.25,
        hi=d.table==="enemies"?d.before*1.75:d.table==="stages"?d.before*1.25:d.before*4;
    if(d.id==="def")hi=Math.min(hi,.12);
    if(d.id==="count"){lo=Math.max(1,lo);hi=Math.min(3,hi);}
    if(d.id==="rate"&&d.field==="base")lo=Math.max(lo,.4);
    if(d.field==="cd")lo=Math.max(lo,3);
    if(d.field.includes("slow_"))hi=Math.min(hi,.8);
    v=Math.max(lo,Math.min(hi,prev*(.75+.5*rand())));
    if(d.id==="count")v=Math.round(v);else v=Number(v.toFixed(6));
   }
   if(Math.abs(v-d.before)<1e-9)parentMap.delete(key(d));else parentMap.set(key(d),{table:d.table,id:d.id,field:d.field,before:d.before,after:v});
  }
  let changes=[...parentMap.values()].sort((a,b)=>key(a).localeCompare(key(b)));
  let repairedCount=false;
  try{
   if(!model.requestAudit(model.config(changes)).valid){
    changes=changes.filter(x=>!(x.table==="skills"&&x.id==="count"));repairedCount=true;
   }
  }catch(e){skipped++;continue;}
  const sig=JSON.stringify(changes.map(c=>[key(c),c.after]));if(seen.has(sig)){duplicate++;continue;}seen.add(sig);
  let c;try{c=model.config(changes);if(!model.requestAudit(c).valid)throw Error("invalid main count");}catch(e){skipped++;continue;}
  const ra=model.raw(c,focusQ13),rb=model.raw(c,focusQ16),pk=pairKey(ra,rb);
  if(pairSeen.has(pk)){equivalent++;continue;}pairSeen.add(pk);
  const a=model.predict(c,focusQ13,"",ra),b=model.predict(c,focusQ16,"",rb);
  if(!a.predicted||!b.predicted||!a.extrapolated||!b.extrapolated){skipped++;continue;}
  // Conservative acquisition: agreement + worst bottleneck + exploration penalty.
  const p13=(a.predicted.progress+a.extrapolated.progress)/2, p16=(b.predicted.entry+b.extrapolated.entry)/2;
  const d=Math.max(a.nearestDistance,b.nearestDistance);
  const score=Math.min(p13,p16)+.25*(p13+p16)-.10*d-.10*(Math.abs(a.predicted.progress-a.extrapolated.progress)+Math.abs(b.predicted.entry-b.extrapolated.entry));
  const directionalScore=Math.min(a.extrapolated.progress,b.extrapolated.entry)+.25*(a.extrapolated.progress+b.extrapolated.entry);
  const m13=mechanism?.predict(c,focusQ13)??null,m16=mechanism?.predict(c,focusQ16)??null;
  const mechanismScore=m13&&m16?Math.min(m13.progress,m16.entry)+.25*(m13.progress+m16.entry)+.05*(Number(m13.won)+Number(m16.won)):null;
  rows.push({name:`fast-${i+1}`,parent:chosen.name,score,directionalScore,mechanismScore,mechanism13:m13,mechanism16:m16,repairedCount,requestAudit:model.requestAudit(c),changes,stage13:a,stage16:b,outOfDomain:a.outOfDomain||b.outOfDomain,acceptance:false});
 }
 rows.sort((a,b)=>b.score-a.score||a.name.localeCompare(b.name));
 const shortlist=[], used=new Set();
 const distinct=(r)=>JSON.stringify([r.stage13.predicted.progress,r.stage16.predicted.entry,r.stage13.extrapolated.progress,r.stage16.extrapolated.entry,...(r.mechanism13?[r.mechanism13.progress,r.mechanism16.entry,r.mechanism16.enhanced]:[])].map(x=>Math.round(x*200)));
 function take(list,limit,category){let n=0;for(const r of list){const k=distinct(r);if(used.has(k))continue;used.add(k);shortlist.push({...r,category});if(++n>=limit)break;}}
 take(rows,8,"balanced");
 if(mechanism)take([...rows].sort((a,b)=>b.mechanismScore-a.mechanismScore||b.score-a.score),8,"mechanism");
 take([...rows].sort((a,b)=>b.stage13.extrapolated.progress-a.stage13.extrapolated.progress||b.score-a.score),4,"ST13");
 take([...rows].sort((a,b)=>b.stage16.extrapolated.entry-a.stage16.extrapolated.entry||b.score-a.score),4,"ST16");
 take([...rows].sort((a,b)=>b.directionalScore-a.directionalScore||b.score-a.score),4,"directional");
 const repairOnly=rows.filter(r=>r.repairedCount&&r.changes.length>0&&parents.some(p=>JSON.stringify(r.changes.map(c=>[key(c),c.after]))===JSON.stringify(p.changes.filter(c=>!(c.table==="skills"&&c.id==="count")).sort((a,b)=>key(a).localeCompare(key(b))).map(c=>[key(c),c.after]))));
 const bestBy=(fn)=>{const r=rows.reduce((a,b)=>!a||fn(b)>fn(a)?b:a,null);return r?{name:r.name,value:fn(r)}:null;};
 const diagnostics={bestST13Progress:bestBy(r=>r.stage13.predicted.progress),bestST16Entry:bestBy(r=>r.stage16.predicted.entry),bestDirectionalST13:bestBy(r=>r.stage13.extrapolated.progress),bestDirectionalST16:bestBy(r=>r.stage16.extrapolated.entry),bothPredictedTargets:rows.filter(r=>r.stage13.predicted.progress>=.999999&&r.stage16.predicted.entry>=.999999&&r.stage13.predicted.winProbability>=.5&&r.stage16.predicted.winProbability>=.5).length,bothDirectionalTargets:rows.filter(r=>r.stage13.extrapolated.progress>=.999999&&r.stage16.extrapolated.entry>=.999999&&r.stage13.extrapolated.won>=.5&&r.stage16.extrapolated.won>=.5).length,outOfDomain:rows.filter(r=>r.outOfDomain).length,shortlisted:shortlist.length,repairedCount:rows.filter(r=>r.repairedCount).length,mechanismBothTargets:rows.filter(r=>r.mechanism13?.won&&r.mechanism16?.won&&r.mechanism16?.entry>=.999999).length,bestMechanismST13:mechanism?bestBy(r=>r.mechanism13?.progress??0):null,bestMechanismST16:mechanism?bestBy(r=>r.mechanism16?.entry??0):null};
 return {diagnostics,profile16,plannedSweeps,parent:parent.name,parents:[...new Set(parents.map(x=>x.name))],parentPrediction:parentPrediction?{stage13:parentPrediction.s13,stage16:parentPrediction.s16}:null,requested:count,evaluated:rows.length,duplicate,equivalent,skipped,seed:seed0,ranked:shortlist,repairOnly,acceptance:false,notes:"Exploration only; no product promotion, no engine launch, no official or holdout credit."};
}

// Independent cold-cache and roster verification.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function adapt(core,mech){
 const a="slice(0,slots[tier])",b="slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)";
 if(!core.includes(a))throw Error("adapter mismatch");
 return [Function(core.replace(/^export /m,"").replace(a,b)+"\nreturn createFastModel;")(),Function(mech.replace(/^export /m,"")+"\nreturn createMechanismModel;")()];
}
function verifySchedule(draft,cal,tiers,fields,create,make,prior,result,original){
 const defs=draft.skills,price=Object.fromEntries(draft.economy.priceRows.map(d=>[d.id,d.permanentPrices])),ctx=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),econ=new Set(["coin","heart","coinfountain"]),skillById=Object.fromEntries(defs.map(d=>[d.id,d]));
 const weight={attack:1.6,rate:1.5,count:1.8,crit:1.5,size:1.2,def:1.5,castleHP:1.5,repair:1.3,bomb:1.8,aux:1.7,critd:1.4,speed:1,life:1,knock:1,frag:1,fire:1,split:1.3,shield:1.3,ice:.9,emergency:1.1};
 let modelCalls=0;
 const ranks=Object.fromEntries(defs.map(d=>[d.id,[0]])),model=create(draft.stages,draft.enemies,defs,ranks,fields),m=make(model),cfg=model.config([]),cache=new Map();
 function setup(stages){return (stage,r,scenario)=>{
   const s=stages[stage-1],key=JSON.stringify([stage,s.hp_scale,s.damage_scale,s.segments.map(g=>[g.start,g.end,g.interval,g.request_end??g.end]),scenario,defs.map(d=>r[d.id])]);
   if(cache.has(key))return cache.get(key);
   for(const d of defs)ranks[d.id][0]=r[d.id];
   const ks=ctx[stage]?ctx[stage].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k];
   const c={...cfg,stages:{...cfg.stages,[stage]:s}},v=m.run(m.prepare(c,{stage,tier:0,policy:"P0",seed:501}),ks[scenario%ks.length]),row={won:v.won,kills:v.kills,entry:v.entry,progress:v.progress,hp:v.hp,last:v.last};
   if(!Number.isInteger(row.kills)||row.kills<0||row.kills>s.expected_count)throw Error("kill accounting");
   modelCalls++;cache.set(key,row);return row;
 };}
 function campaign(outcome,scenario,policy){
  let coins=0,earned=0,spent=0,remainder=0,seed=(501+scenario*7919)>>>0,wonStages=0,retries=0,log=[],r=Object.fromEntries(defs.map(d=>[d.id,0]));
  for(const s of draft.stages){
   let won=false;
   for(let attempt=1;attempt<=5;attempt++){
    const before=coins,purchases=[],target=Math.min(7,s.tier+(attempt>1?Math.floor((attempt-1)/2):0)),forecast=draft.stages.slice(s.id-1).reduce((n,x)=>n+x.expected_count,0)*.65;
    while(true){
     const options=defs.filter(d=>{
      const id=d.id,n=r[id],cost=price[id][n];if(n>=d.max||cost>coins||!d.req.every(k=>r[k]>0)||d.owners.length&&!d.owners.some(k=>r[k]>0))return false;
      if(!econ.has(id))return n<(tiers[id]?.[target]??0);
      if(policy.name==="none"||s.id<policy.start||attempt>1||coins-cost<policy.reserve)return false;
      if(id==="coin")return n<policy.coinMax&&cost<=forecast*.1;
      if(id==="heart")return policy.fountainMax>0&&n===0&&r.coin>0&&cost+price.coinfountain[0]<=forecast*.12;
      return n<policy.fountainMax&&cost<=forecast*.12;
     });
     if(!options.length)break;
     const score=d=>(econ.has(d.id)?policy.weight:weight[d.id]??.65)*(r[d.id]===0?1.5:1)/Math.sqrt(price[d.id][r[d.id]]);
     options.sort((a,b)=>score(b)-score(a)||a.id.localeCompare(b.id));
     const id=options[0].id,cost=price[id][r[id]];coins-=cost;spent+=cost;r[id]++;purchases.push({id,rank:r[id],cost});
    }
    const v=outcome(s.id,r,scenario),kills=v.kills,elite=policy.enhanced?Math.min(s.expected_enhanced,kills,Math.round(kills*s.expected_enhanced/s.expected_count)):0;
    let fountain=0;
    // A deterministic per-modeled-kill draw, not engine RNG and not a measured enemy identity.
    for(let i=0;i<kills;i++){seed=(Math.imul(seed,1664525)+1013904223)>>>0;if(seed/4294967296<.06*r.coinfountain)fountain+=2}
    const base=kills+2*elite,tt=base*(10+r.coin)+remainder,credit=Math.floor(tt/10);remainder=tt%10;
    const reward=credit+fountain;earned+=reward;coins+=reward;
    if(coins<0||coins!==earned-spent)throw Error("ledger");
    log.push({stage:s.id,attempt,before,target,purchases,ranks:{...r},...v,enhancedAssumed:elite,multiplierBonus:credit-base,fountainBonus:fountain,reward,remainder,after:coins});
    if(v.won){won=true;wonStages++;break}retries++;
   }
   if(!won)break;
  }
  return {scenario,policy,wonStages,retries,maxAttempts:Math.max(...log.map(l=>l.attempt)),earned,spent,coins,finalRanks:r,log};
 }
 function summary(r){
  let investment=0,income=0,breakEven=null,firstFountain=null;const purchases=[];
  for(const l of r.log){
   for(const p of l.purchases.filter(p=>econ.has(p.id))){investment+=p.cost;purchases.push({stage:l.stage,attempt:l.attempt,...p});if(p.id==="coinfountain"&&!firstFountain)firstFountain=l.stage;}
   income+=l.multiplierBonus+l.fountainBonus;
   if(investment>0&&income>=investment&&!breakEven)breakEven={stage:l.stage,attempt:l.attempt};
  }
  return {scenario:r.scenario,won:r.wonStages,retries:r.retries,maxAttempts:r.maxAttempts,earned:r.earned,coins:r.coins,investment,bonusIncome:income,net:income-investment,firstFountain,breakEven,finalRanks:Object.fromEntries([...econ].map(id=>[id,r.finalRanks[id]])),purchases};
 }


 const stages=result.selected.stages,none={name:"none",enhanced:false},invest=prior.selectedPolicy;
 for(const [i,s] of stages.entries()){
  const b=draft.stages[i],o=original[i],strip=x=>({...Object.fromEntries(Object.entries(x).filter(([k])=>!["hp_scale","damage_scale","segments"].includes(k))),segments:x.segments.map(({start,end,interval,request_end,...g})=>g)});
  if(JSON.stringify(strip(b))!==JSON.stringify(strip(s))||JSON.stringify(strip(o))!==JSON.stringify(strip(s)))throw Error("stage invariant");const ro=x=>JSON.stringify(model.schedule(x).map(({at,...v})=>v));if(ro(s)!==ro(o))throw Error("roster invariant");let cursor=0;for(const g of s.segments){if(g.start!==cursor||!Number.isInteger(g.interval)||g.interval<1||(g.request_end??g.end)>g.end)throw Error("timing invariant");cursor=g.end;}if(cursor!==s.duration||model.schedule(s).at(-1).at>model.schedule(o).at(-1).at||s.id===16&&model.schedule(s).at(-1).at!==743)throw Error("deadline invariant");
  for(const k of ["hp_scale","damage_scale"])if(s[k]<.55*o[k]-1e-9||s[k]>1.25*o[k]+1e-9)throw Error("stage range");
 }
 const replay=()=>[none,invest,{...invest,enhanced:true}].flatMap(p=>[0,1,2].map(s=>campaign(setup(stages),s,p)));
 const first=replay(),n1=modelCalls;cache.clear();const second=replay(),n2=modelCalls-n1;
 if(n1!==n2||JSON.stringify(first)!==JSON.stringify(second)||JSON.stringify(first)!==JSON.stringify([...result.selected.runs,...result.enhancedSensitivity]))throw Error("uncached mismatch");
 const high=stages.map(s=>{for(const d of defs)ranks[d.id][0]=tiers[d.id]?.[s.tier]??0;const ks=ctx[s.id]?ctx[s.id].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k],c={...cfg,stages:{...cfg.stages,[s.id]:s}},prep=m.prepare(c,{stage:s.id,tier:0,policy:"P0",seed:501}),last=model.schedule(s).at(-1).troops.reduce((n,t)=>n+t.count,0),rows=ks.map(k=>{modelCalls++;const r=m.run(prep,k);return {won:r.won,admitted:r.admitted,expected:s.expected_count,last:r.last,expectedLast:last,hp:r.hp,progress:r.progress}});return {stage:s.id,rows,pass:rows.every(r=>r.won&&r.admitted===r.expected&&r.last===r.expectedLast)};});
 const excluded=new Set(["coin","heart","coinfountain"]),combat=defs.filter(d=>!excluded.has(d.id));
 const rankAudit=stages.map(s=>{
  const logs=first.slice(0,6).map(r=>r.log.find(l=>l.stage===s.id&&l.attempt===1)),ref=Object.fromEntries(combat.map(d=>[d.id,tiers[d.id]?.[s.tier]??0]));
  const exact=logs.filter(l=>l&&combat.every(d=>l.ranks[d.id]===ref[d.id]));
  return {stage:s.id,season:s.season,tier:s.tier,firstWins:logs.filter(l=>l?.won).length,exactCombatRanks:exact.length,exactRankWins:exact.filter(l=>l.won).length,firstHp:logs.map(l=>l?.hp??null),referenceRanks:ref,firstRanks:logs.map(l=>l?.ranks??null)};
 });
 return {schema:1,kind:"INDEPENDENT_UNCACHED_SCHEDULE_REPLAY",acceptance:false,scheduleInvariants:true,replayMatchesSaved:true,replayMatchesRepeated:true,campaigns:first.length,complete:first.filter(r=>r.wonStages===16).length,maxAttempts:Math.max(...first.map(r=>r.maxAttempts)),callsFirst:n1,callsSecond:n2,modelCalls,high,rankAudit,conditionalSpringBound:{stages:[2,3,4],exactRankWins:rankAudit.filter(r=>[2,3,4].includes(r.stage)).reduce((n,r)=>n+r.exactRankWins,0),denominator:24,statement:"At these measured first-attempt ranks and P0 coefficients, high-tier survival forces identical combat outputs; changing stage scalars alone while preserving these ranks cannot lower spring first clears below 18/24. Different earned ranks, agent protocol or model calibration may change this; not a proof for all possible configurations."},limitations:["Same existing model and coefficient paths, not independent actual engine or human data.","No product changes; schedule and scalar candidate is not accepted."]};
}


const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const [create,make]=adapt(read('balance_lab/fast_sim_core.mjs'),read('balance_lab/fast_sim_mechanism.mjs'));const r=verifySchedule(j('balance_lab/fun/integrated_draft_v5_difficulty.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('tests/legion_tiers.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,create,make,j('balance_lab/fun/economy_skill_result.json'),j('balance_lab/fun/schedule_scalar_joint_result.json'),j('data/legion/stages.json'));console.log(JSON.stringify(r,null,2));
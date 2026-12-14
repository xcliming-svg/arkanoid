// Earned coin skill and challenge sensitivity; no product writes.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function adapt(core,mech){
 const a="slice(0,slots[tier])",b="slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)";
 if(!core.includes(a))throw Error("adapter mismatch");
 return [Function(core.replace(/^export /m,"").replace(a,b)+"\nreturn createFastModel;")(),Function(mech.replace(/^export /m,"")+"\nreturn createMechanismModel;")()];
}
function economySkillProbe(draft,cal,tiers,fields,challenge,create,make,prior){
 const defs=draft.skills,price=Object.fromEntries(draft.economy.priceRows.map(d=>[d.id,d.permanentPrices])),ctx=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),econ=new Set(["coin","heart","coinfountain"]),skillById=Object.fromEntries(defs.map(d=>[d.id,d]));
 const weight={attack:1.6,rate:1.5,count:1.8,crit:1.5,size:1.2,def:1.5,castleHP:1.5,repair:1.3,bomb:1.8,aux:1.7,critd:1.4,speed:1,life:1,knock:1,frag:1,fire:1,split:1.3,shield:1.3,ice:.9,emergency:1.1};
 let modelCalls=0;
 function setup(stages){
  const ranks=Object.fromEntries(defs.map(d=>[d.id,[0]])),model=create(stages,draft.enemies,defs,ranks,fields),m=make(model),c=model.config([]),cache=new Map();
  return (stage,r,scenario)=>{
   const key=stage+"/"+scenario+"/"+defs.map(d=>r[d.id]).join(",");
   if(cache.has(key))return cache.get(key);
   for(const d of defs)ranks[d.id][0]=r[d.id];
   const ks=ctx[stage]?ctx[stage].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k];
   const v=m.run(m.prepare(c,{stage,tier:0,policy:"P0",seed:501}),ks[scenario%ks.length]),row={won:v.won,kills:v.kills,entry:v.entry,progress:v.progress,hp:v.hp,last:v.last};
   if(!Number.isInteger(row.kills)||row.kills<0||row.kills>stages[stage-1].expected_count)throw Error("kill accounting");
   modelCalls++;cache.set(key,row);return row;
  };
 }
 const current=setup(draft.stages),hard=setup(challenge.proposedStages);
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
 const none={name:"none",enhanced:false},baseline=[0,1,2].map(s=>campaign(current,s,none));
 for(let i=0;i<3;i++){
  const a=baseline[i],b=prior.selected.campaigns[i];
  if(a.earned!==b.earned||a.spent!==b.spent||a.wonStages!==b.wonStages||a.retries!==b.retries)throw Error("original no-bonus replay mismatch "+i);
 }
 const variants=[];
 for(const start of [2,4,6])for(const coinMax of [2,3,5])for(const fountainMax of [1,3,5])for(const weight of [1.5,3]){
  const policy={name:"investment",start,coinMax,fountainMax,reserve:0,weight,enhanced:false},runs=[0,1,2].map(s=>campaign(current,s,policy)),ss=runs.map(summary),complete=runs.filter(r=>r.wonStages===16).length;
  variants.push({policy,runs,summary:ss,complete,score:complete*1e7+Math.min(...runs.map(r=>r.wonStages))*1e5+ss.reduce((n,r)=>n+r.net-r.retries*500,0)});
 }
 const selected=variants.filter(v=>v.complete===3&&v.runs.every(r=>r.finalRanks.coinfountain>0)).sort((a,b)=>b.score-a.score)[0];
 if(!selected)throw Error("no full fountain campaign");
 const enhanced=[0,1,2].map(s=>campaign(current,s,{...selected.policy,enhanced:true}));
 const challengeNone=[0,1,2].map(s=>campaign(hard,s,none)),challengeInvest=[0,1,2].map(s=>campaign(hard,s,selected.policy));
 if(JSON.stringify(campaign(current,0,selected.policy))!==JSON.stringify(selected.runs[0]))throw Error("replay");
 let ledgerChecks=0,purchaseChecks=0;
 for(const run of [...baseline,...selected.runs,...enhanced,...challengeNone,...challengeInvest]){
  let balance=0,rem=0,r=Object.fromEntries(defs.map(d=>[d.id,0]));for(const l of run.log){
   if(l.before!==balance)throw Error("before");
   for(const p of l.purchases){const d=skillById[p.id];if(p.rank!==r[p.id]+1||p.cost!==price[p.id][r[p.id]]||p.cost>balance||!d.req.every(id=>r[id]>0)||d.owners.length&&!d.owners.some(id=>r[id]>0))throw Error("purchase audit");r[p.id]++;balance-=p.cost;purchaseChecks++}
   if(JSON.stringify(r)!==JSON.stringify(l.ranks))throw Error("rank audit");
   const tt=(l.kills+2*l.enhancedAssumed)*(10+r.coin)+rem;rem=tt%10;
   const reward=Math.floor(tt/10)+l.fountainBonus;
   if(rem!==l.remainder||reward!==l.reward||l.fountainBonus%2||l.fountainBonus<0||l.fountainBonus>2*l.kills||(!r.coinfountain&&l.fountainBonus))throw Error("reward audit");
   balance+=reward;if(balance!==l.after)throw Error("balance audit");ledgerChecks++;
  }
 }
 return {schema:1,candidate:draft.candidate,kind:"ECONOMY_SKILL_INVESTMENT_SENSITIVITY",scope:"COHORT_MODEL",acceptance:false,modelCalls,policyCount:variants.length,selectedPolicy:selected.policy,selected:selected.runs,baseline,enhancedSensitivity:enhanced,challengeNone,challengeInvest,summary:{selected:selected.summary,baseline:baseline.map(summary),enhancedSensitivity:enhanced.map(summary),challengeNone:challengeNone.map(summary),challengeInvest:challengeInvest.map(summary)},variants:variants.map(({policy,complete,summary,score})=>({policy,complete,summary:summary.map(({won,net,finalRanks})=>({won,net,finalRanks})),score})),ledgerChecks,purchaseChecks,replay:true,originalBaselineReplay:true,limitations:["Exact proposed reward arithmetic on rounded cohort kills. Main cases conservatively treat all kills as one base coin; enhanced sensitivity uses proportional estimated enhanced kills, not observed kill identities.","Coinfountain seeded Bernoulli +2 per kill, 6% per rank; coin +10% per rank with tenths carry; heart prerequisite cost included, health drops not simulated.","Fixed existing price and graph; no free ranks or coin grants. Start zero. No within-battle purchases, real engine or human success probability. Challenge candidate is separately screened, not promoted."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const [create,make]=adapt(read('balance_lab/fast_sim_core.mjs'),read('balance_lab/fast_sim_mechanism.mjs'));const t=Date.now(),r=economySkillProbe(j('balance_lab/fun/integrated_draft_v3_economy.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('tests/legion_tiers.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,j('balance_lab/fun/challenge_sweep_result.json'),create,make,j('balance_lab/fun/economy_price_search_result.json'));r.elapsedMs=Date.now()-t;console.log(JSON.stringify(r,null,2));

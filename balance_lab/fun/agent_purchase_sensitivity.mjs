// Predeclared policy sensitivity; no product changes.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function adapt(core,mech){
 const a="slice(0,slots[tier])",b="slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)";
 if(!core.includes(a))throw Error("adapter mismatch");
 return [Function(core.replace(/^export /m,"").replace(a,b)+"\nreturn createFastModel;")(),Function(mech.replace(/^export /m,"")+"\nreturn createMechanismModel;")()];
}
function auditPolicy(draft,cal,tiers,fields,create,make,prior,design,previous){
 const defs=draft.skills,price=Object.fromEntries(draft.economy.priceRows.map(d=>[d.id,d.permanentPrices])),ctx=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),econ=new Set(["coin","heart","coinfountain"]),skillById=Object.fromEntries(defs.map(d=>[d.id,d]));
 const weight={attack:1.6,rate:1.5,count:1.8,crit:1.5,size:1.2,def:1.5,castleHP:1.5,repair:1.3,bomb:1.8,aux:1.7,critd:1.4,speed:1,life:1,knock:1,frag:1,fire:1,split:1.3,shield:1.3,ice:.9,emergency:1.1};
 let modelCalls=0;
 const ranks=Object.fromEntries(defs.map(d=>[d.id,[0]])),model=create(draft.stages,draft.enemies,defs,ranks,fields),m=make(model),cfg=model.config([]),cache=new Map();
 function setup(stages){return (stage,r,scenario,agent='P0')=>{
   const s=stages[stage-1],key=JSON.stringify([stage,s.hp_scale,s.damage_scale,s.segments.map(g=>[g.start,g.end,g.interval,g.request_end??g.end]),scenario,agent,defs.map(d=>r[d.id])]);
   if(cache.has(key))return cache.get(key);
   for(const d of defs)ranks[d.id][0]=r[d.id];
   const ks=ctx[stage]?ctx[stage].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k];
   const c={...cfg,stages:{...cfg.stages,[stage]:s}},v=m.run(m.prepare(c,{stage,tier:0,policy:agent,seed:501}),ks[scenario%ks.length]),row={won:v.won,kills:v.kills,entry:v.entry,progress:v.progress,hp:v.hp,last:v.last};
   if(!Number.isInteger(row.kills)||row.kills<0||row.kills>s.expected_count)throw Error("kill accounting");
   modelCalls++;cache.set(key,row);return row;
 };}
 function campaign(outcome,scenario,policy,agentPlan=()=>"P0",combatWeight=weight){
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
     const score=d=>(econ.has(d.id)?policy.weight:combatWeight[d.id]??.65)*(r[d.id]===0?1.5:1)/Math.sqrt(price[d.id][r[d.id]]);
     options.sort((a,b)=>score(b)-score(a)||a.id.localeCompare(b.id));
     const id=options[0].id,cost=price[id][r[id]];coins-=cost;spent+=cost;r[id]++;purchases.push({id,rank:r[id],cost});
    }
    const agent=agentPlan(s.id,attempt),v=outcome(s.id,r,scenario,agent),kills=v.kills,elite=policy.enhanced?Math.min(s.expected_enhanced,kills,Math.round(kills*s.expected_enhanced/s.expected_count)):0;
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



 const stages=draft.stages,none={name:"none",enhanced:false},invest=prior.selectedPolicy,policies=[none,invest],targets=design.hypotheses.first_clear_rate,order=design.hypotheses.season_order;
 const plans=[{id:"P0-control",fn:()=> "P0",w:weight},{id:"P1-fixed",fn:()=> "P1",w:weight},{id:"P2-fixed",fn:()=> "P2",w:weight},{id:"P3-fixed",fn:()=> "P3",w:weight},{id:"P2-first-P0-retry",fn:(s,a)=>a===1?"P2":"P0",w:weight},{id:"P0-defense-first",fn:()=> "P0",w:{...weight,def:3,castleHP:3,repair:2.6,attack:.8,rate:.75,count:.9}},{id:"P0-attack-first",fn:()=> "P0",w:{...weight,def:.75,castleHP:.75,repair:.65,attack:3.2,rate:3,count:3.6}},{id:"P0-uniform",fn:()=> "P0",w:Object.fromEntries(defs.map(d=>[d.id,1]))}];
 function summarize(runs){return {complete:runs.filter(r=>r.wonStages===16).length,seasonal:order.map((season,i)=>{const ids=stages.filter(s=>s.season===season).map(s=>s.id),firsts=runs.flatMap(r=>r.log.filter(l=>ids.includes(l.stage)&&l.attempt===1)),won=firsts.filter(l=>l.won).length,total=runs.length*ids.length,first=won/total,byFive=runs.flatMap(r=>r.log.filter(l=>ids.includes(l.stage)&&l.won)).length/total;return {season,first,byFive,coverage:firsts.length/total,target:targets[i],pass:first>=targets[i][0]&&first<=targets[i][1]&&byFive>=design.hypotheses.clear_by_five_minimum[i]};}),maxAttempts:Math.max(...runs.map(r=>r.maxAttempts))};}
 function runPlan(plan){const outcome=setup(stages),runs=policies.flatMap(p=>[0,1,2].map(s=>campaign(outcome,s,p,plan.fn,plan.w)));return {id:plan.id,...summarize(runs),runs};}
 const rows=plans.map(runPlan);
 if(JSON.stringify(rows[0].runs)!==JSON.stringify(previous.selected.runs))throw Error("V6 replay mismatch");
 const cohort=rows.filter(x=>["P0-control","P1-fixed","P2-fixed","P3-fixed"].includes(x.id)).flatMap(x=>x.runs),cohortSummary=summarize(cohort);
 const sensitivity=rows.slice(1).map(x=>({id:x.id,complete:x.complete,pass:x.seasonal.filter(y=>y.pass).length,first:x.seasonal.map(y=>y.first)}));
 const before=modelCalls;cache.clear();const repeated=plans.map(runPlan);if(JSON.stringify(rows)!==JSON.stringify(repeated))throw Error("repeat");
 let checks=0;for(const row of rows)for(const r of row.runs){let coins=0,rem=0,rank=Object.fromEntries(defs.map(d=>[d.id,0]));for(const l of r.log){if(coins!==l.before)throw Error("before");for(const p of l.purchases){const d=skillById[p.id];if(!d.req.every(k=>rank[k]>0)||d.owners.length&&!d.owners.some(k=>rank[k]>0)||p.rank!==rank[p.id]+1||p.rank>d.max||p.cost!==price[p.id][rank[p.id]]||p.cost>coins)throw Error("purchase");rank[p.id]++;coins-=p.cost;}const tt=(l.kills+2*l.enhancedAssumed)*(10+rank.coin)+rem;rem=tt%10;const reward=Math.floor(tt/10)+l.fountainBonus;if(reward!==l.reward||rem!==l.remainder||JSON.stringify(rank)!==JSON.stringify(l.ranks))throw Error("reward");coins+=reward;if(coins!==l.after)throw Error("after");checks++;}}
 return {schema:1,kind:"AGENT_AND_PURCHASE_POLICY_SENSITIVITY",acceptance:false,baselineReplay:true,coldReplay:true,modelCalls,firstPassCalls:before,secondPassCalls:modelCalls-before,ledgerChecks:checks,cohortSummary,sensitivity,rows,limitations:["P0/P1/P2/P3 are existing distinct equipment and power heuristics, not validated human skill levels. Coefficients calibrated primarily with P0; other-policy outcomes are exploratory.","Equal-weight four-policy cohort is a diagnostic not an approved probability distribution. Adaptive P2/P0 and purchase weight variants are sensitivity only; no target fitting or promotion.","Same V6 numeric settings and schedule. No engine run."]};
}

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const [create,make]=adapt(read('balance_lab/fast_sim_core.mjs'),read('balance_lab/fast_sim_mechanism.mjs'));const r=auditPolicy(j('balance_lab/fun/integrated_draft_v6_difficulty.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('tests/legion_tiers.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,create,make,j('balance_lab/fun/economy_skill_result.json'),j('balance_lab/fun/design_targets.json'),j('balance_lab/fun/schedule_scalar_joint_result.json'));console.log(JSON.stringify(r,null,2));
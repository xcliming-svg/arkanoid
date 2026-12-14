// Prefix beam search; existing earned-rank evaluator. Offline only.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function adapt(core,mech){
 const a="slice(0,slots[tier])",b="slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)";
 if(!core.includes(a))throw Error("adapter mismatch");
 return [Function(core.replace(/^export /m,"").replace(a,b)+"\nreturn createFastModel;")(),Function(mech.replace(/^export /m,"")+"\nreturn createMechanismModel;")()];
}
function beamDifficulty(draft,cal,tiers,fields,challenge,create,make,prior,design,previous,start=null,end=16,width=8){
 const defs=draft.skills,price=Object.fromEntries(draft.economy.priceRows.map(d=>[d.id,d.permanentPrices])),ctx=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),econ=new Set(["coin","heart","coinfountain"]),skillById=Object.fromEntries(defs.map(d=>[d.id,d]));
 const weight={attack:1.6,rate:1.5,count:1.8,crit:1.5,size:1.2,def:1.5,castleHP:1.5,repair:1.3,bomb:1.8,aux:1.7,critd:1.4,speed:1,life:1,knock:1,frag:1,fire:1,split:1.3,shield:1.3,ice:.9,emergency:1.1};
 let modelCalls=0;
 const ranks=Object.fromEntries(defs.map(d=>[d.id,[0]])),model=create(draft.stages,draft.enemies,defs,ranks,fields),m=make(model),cfg=model.config([]),cache=new Map();
 function setup(stages){return (stage,r,scenario)=>{
   const s=stages[stage-1],key=stage+"/"+s.hp_scale+"/"+s.damage_scale+"/"+scenario+"/"+defs.map(d=>r[d.id]).join(",");
   if(cache.has(key))return cache.get(key);
   for(const d of defs)ranks[d.id][0]=r[d.id];
   const ks=ctx[stage]?ctx[stage].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k];
   const c={...cfg,stages:{...cfg.stages,[stage]:s}},v=m.run(m.prepare(c,{stage,tier:0,policy:"P0",seed:501}),ks[scenario%ks.length]),row={won:v.won,kills:v.kills,entry:v.entry,progress:v.progress,hp:v.hp,last:v.last};
   if(!Number.isInteger(row.kills)||row.kills<0||row.kills>s.expected_count)throw Error("kill accounting");
   modelCalls++;cache.set(key,row);return row;
 };}
 function campaign(outcome,scenario,policy,stages=draft.stages){
  let coins=0,earned=0,spent=0,remainder=0,seed=(501+scenario*7919)>>>0,wonStages=0,retries=0,log=[],r=Object.fromEntries(defs.map(d=>[d.id,0]));
  for(const s of stages){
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


 const base=draft.stages,none={name:"none",enhanced:false},invest=prior.selectedPolicy,policies=[none,invest],targets=design.hypotheses.first_clear_rate,order=design.hypotheses.season_order;
 const key=st=>JSON.stringify(st.map(s=>[s.hp_scale,s.damage_scale]));
 const baseline=policies.flatMap(p=>[0,1,2].map(s=>campaign(setup(base),s,p)));
 for(let i=0;i<3;i++)if(baseline[i].earned!==prior.baseline[i].earned||baseline[i+3].earned!==prior.selected[i].earned)throw Error("V3 replay");
 const priorRuns=policies.flatMap(p=>[0,1,2].map(s=>campaign(setup(previous.selected.stages),s,p)));
 if(JSON.stringify(priorRuns)!==JSON.stringify(previous.selected.runs))throw Error("V4 replay");
 function assess(stages){
   const runs=policies.flatMap(p=>[0,1,2].map(s=>campaign(setup(stages),s,p,stages)));
   const complete=runs.filter(r=>r.wonStages===stages.length).length,seasonal=order.map((season,i)=>{
    const ids=stages.filter(s=>s.season===season).map(s=>s.id),n=ids.length,firsts=runs.flatMap(r=>r.log.filter(l=>ids.includes(l.stage)&&l.attempt===1)),wins=firsts.filter(l=>l.won).length,success=runs.flatMap(r=>r.log.filter(l=>ids.includes(l.stage)&&l.won)).length;
    const [lo,hi]=targets[i],loN=Math.ceil(24*lo-1e-9),hiN=Math.floor(24*hi+1e-9),rem=6*(4-n);
    return {season,n,wins,observed:firsts.length,first:n?wins/(6*n):null,byFive:n?success/(6*n):null,irreversible:Math.max(0,wins-hiN,loN-wins-rem),deviation:n?Math.abs(wins-(lo+hi)*3*n):0,target:targets[i]};
   });
   const irreversible=seasonal.reduce((n,s)=>n+s.irreversible,0),deviation=seasonal.reduce((n,s)=>n+s.deviation,0),retries=runs.reduce((n,r)=>n+r.retries,0),change=stages.reduce((n,s,i)=>n+Math.abs(Math.log(s.hp_scale/base[i].hp_scale))+Math.abs(Math.log(s.damage_scale/base[i].damage_scale)),0);
   return {stages,complete,seasonal,irreversible,deviation,retries,change,score:(6-complete)*1000+irreversible*20+deviation*.5+retries*.025+change*.01,clears:runs.map(r=>r.wonStages),state:runs.map(r=>[r.coins,Object.values(r.finalRanks)])};
 }
 let beam=start?.beam??[{stages:[]}],history=start?.history??[],count=0;const from=beam[0].stages.length;
 if(beam.some(b=>b.stages.length!==from))throw Error("prefix checkpoint");
 for(let i=from;i<end;i++){
  const s=base[i],opts=challenge.allOptions.find(x=>x.stage===s.id).options;
  const choices=[...new Map([...opts,{hp_scale:s.hp_scale,damage_scale:s.damage_scale},{hp_scale:previous.selected.stages[i].hp_scale,damage_scale:previous.selected.stages[i].damage_scale}].map(q=>[q.hp_scale+"/"+q.damage_scale,q])).values()];
  const candidates=[];for(const b of beam)for(const q of choices){const v=assess([...b.stages,{...s,hp_scale:q.hp_scale,damage_scale:q.damage_scale}]);count++;candidates.push(v)}
  candidates.sort((a,b)=>a.score-b.score||key(a.stages).localeCompare(key(b.stages)));
  // Preserve distinct earned rank/coin states and first-clear distributions.
  const seen=new Set();beam=[];for(const v of candidates){const sig=JSON.stringify([v.seasonal.map(x=>x.wins),v.state,v.clears]);if(seen.has(sig))continue;seen.add(sig);beam.push(v);if(beam.length===width)break;}
  const best=beam[0];history.push({stage:s.id,choices:choices.length,evaluated:candidates.length,completeCandidates:candidates.filter(v=>v.complete===6).length,best:{score:best.score,complete:best.complete,seasonal:best.seasonal.map(x=>({season:x.season,n:x.n,wins:x.wins,first:x.first,irreversible:x.irreversible})),retries:best.retries},beamSize:beam.length});
 }
 const best=beam[0],output={schema:1,kind:"EARNED_RANK_PREFIX_BEAM",acceptance:false,baselineReplay:true,priorReplay:true,width,from,end,modelCalls,trialCount:count,history,beam,best,limitations:["Six existing deterministic coefficient paths, not human clear probabilities. Existing high-tier-valid options only; no product changes. Prefix path search, not exhaustive. Enhanced sensitivity and all-coefficient high tier validation required on final selection."]};
 if(end===16){
  const runs=policies.flatMap(p=>[0,1,2].map(s=>campaign(setup(best.stages),s,p))),extra=[0,1,2].map(s=>campaign(setup(best.stages),s,{...invest,enhanced:true}));
  const high=best.stages.map(s=>{for(const d of defs)ranks[d.id][0]=tiers[d.id]?.[s.tier]??0;const ks=ctx[s.id]?ctx[s.id].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k],c={...cfg,stages:{...cfg.stages,[s.id]:s}},prep=m.prepare(c,{stage:s.id,tier:0,policy:"P0",seed:501}),last=model.schedule(s).at(-1).troops.reduce((n,t)=>n+t.count,0);return {stage:s.id,pass:ks.every(k=>{modelCalls++;const r=m.run(prep,k);return r.won&&r.admitted===s.expected_count&&r.last===last})}});
  let ledgerChecks=0;for(const r of [...runs,...extra]){let coins=0,rem=0,rank=Object.fromEntries(defs.map(d=>[d.id,0]));for(const l of r.log){if(coins!==l.before)throw Error("before");for(const p of l.purchases){const d=skillById[p.id];if(!d.req.every(k=>rank[k]>0)||d.owners.length&&!d.owners.some(k=>rank[k]>0)||p.rank!==rank[p.id]+1||p.cost!==price[p.id][rank[p.id]]||p.cost>coins)throw Error("purchase");rank[p.id]++;coins-=p.cost}const tt=(l.kills+2*l.enhancedAssumed)*(10+rank.coin)+rem;rem=tt%10;const reward=Math.floor(tt/10)+l.fountainBonus;if(reward!==l.reward||rem!==l.remainder||JSON.stringify(rank)!==JSON.stringify(l.ranks))throw Error("reward");coins+=reward;if(coins!==l.after)throw Error("after");ledgerChecks++;}}
  const repeated=policies.flatMap(p=>[0,1,2].map(s=>campaign(setup(best.stages),s,p)));
  if(JSON.stringify(runs)!==JSON.stringify(repeated))throw Error("replay");
  Object.assign(output,{runs,enhancedSensitivity:extra,high,ledgerChecks,repeatExact:true,modelCalls,meetsNumericalGate:best.complete===6&&best.seasonal.every((x,i)=>x.n===4&&x.first>=targets[i][0]&&x.first<=targets[i][1]&&x.byFive>=design.hypotheses.clear_by_five_minimum[i])&&high.every(x=>x.pass)&&extra.every(x=>x.wonStages===16)});
 }
 return output;
}

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const [create,make]=adapt(read('balance_lab/fast_sim_core.mjs'),read('balance_lab/fast_sim_mechanism.mjs'));const end=Number(process.argv[2]??16),start=process.argv[3]?j(process.argv[3]):null;const result=beamDifficulty(j('balance_lab/fun/integrated_draft_v3_economy.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('tests/legion_tiers.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,j('balance_lab/fun/challenge_sweep_result.json'),create,make,j('balance_lab/fun/economy_skill_result.json'),j('balance_lab/fun/design_targets.json'),j('balance_lab/fun/optional_economy_difficulty_result.json'),start,end,8);console.log(JSON.stringify(result,null,2));
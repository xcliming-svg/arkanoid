// Refined coordinate and paired exact campaign search. Offline only.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function adapt(core,mech){
 const a="slice(0,slots[tier])",b="slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)";
 if(!core.includes(a))throw Error("adapter mismatch");
 return [Function(core.replace(/^export /m,"").replace(a,b)+"\nreturn createFastModel;")(),Function(mech.replace(/^export /m,"")+"\nreturn createMechanismModel;")()];
}
function campaignDifficulty(draft,cal,tiers,fields,challenge,create,make,prior,design,previous,beam){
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

 const base=draft.stages,none={name:"none",enhanced:false},invest=prior.selectedPolicy,policies=[none,invest],mean=a=>a.reduce((n,v)=>n+v,0)/a.length,order=design.hypotheses.season_order,targets=design.hypotheses.first_clear_rate;
 const evaluated=new Map(),trials=[];
 function assess(stages,label){
  const key=JSON.stringify(stages.map(s=>[s.hp_scale,s.damage_scale]));if(evaluated.has(key))return evaluated.get(key);
  const out=setup(stages),runs=policies.flatMap(p=>[0,1,2].map(s=>campaign(out,s,p)));
  const seasonal=order.map((season,i)=>{
   const ids=stages.filter(s=>s.season===season).map(s=>s.id),firsts=runs.flatMap(r=>r.log.filter(l=>ids.includes(l.stage)&&l.attempt===1)),first=firsts.filter(l=>l.won).length/(runs.length*ids.length),byFive=runs.flatMap(r=>r.log.filter(l=>ids.includes(l.stage)&&l.won)).length/(runs.length*ids.length),distance=Math.max(targets[i][0]-first,first-targets[i][1],0);
   return {season,first,byFive,target:targets[i],distance,observedFirsts:firsts.length,minimum:design.hypotheses.clear_by_five_minimum[i]};
  });
  const complete=runs.filter(r=>r.wonStages===16).length,score=(6-complete)*10+seasonal.reduce((n,s)=>n+s.distance,0)+.005*mean(runs.map(r=>r.retries))+ .01*mean(stages.map((s,i)=>Math.abs(Math.log(s.hp_scale/base[i].hp_scale))+Math.abs(Math.log(s.damage_scale/base[i].damage_scale))));
  const r={label,stages,runs,seasonal,complete,score,retries:runs.map(r=>r.retries),clears:runs.map(r=>r.wonStages)};
  evaluated.set(key,r);trials.push({label,complete,score,first:seasonal.map(s=>s.first),clears:r.clears,retries:r.retries});return r;
 }
 const clone=x=>JSON.parse(JSON.stringify(x)),apply=(stages,id,p)=>stages.map(s=>s.id===id?{...s,hp_scale:p.hp_scale,damage_scale:p.damage_scale}:s);
 const original=assess(base,"baseline");
 for(let i=0;i<3;i++)if(original.runs[i].earned!==prior.baseline[i].earned||original.runs[i+3].earned!==prior.selected[i].earned)throw Error("baseline replay "+i);

 const candidates=challenge.rows.map(row=>{
  const all=challenge.allOptions.find(x=>x.stage===row.stage).options,groups=new Map();
  for(const q of all){const k=q.firstWin.toFixed(8);if(!groups.has(k))groups.set(k,[]);groups.get(k).push(q)}
  const pool=[row.base,row.best];
  for(const group of groups.values()){
   pool.push(...group.slice().sort((a,b)=>a.score-b.score).slice(0,2),group.slice().sort((a,b)=>b.hp_scale-a.hp_scale||b.damage_scale-a.damage_scale)[0],group.slice().sort((a,b)=>b.damage_scale-a.damage_scale||b.hp_scale-a.hp_scale)[0],group.slice().sort((a,b)=>a.hp_scale-b.hp_scale||a.damage_scale-b.damage_scale)[0]);
  }
  return [...new Map(pool.map(p=>[p.hp_scale+"/"+p.damage_scale,p])).values()];
 });
 const v4=assess(previous.selected.stages,"prior-V4");
 if(JSON.stringify(v4.runs)!==JSON.stringify(previous.selected.runs))throw Error("V4 replay");
 const beamTrial=assess(beam.best.stages,"prior-beam");
 let champion=[original,v4,beamTrial].sort((a,b)=>a.score-b.score)[0];
 const rounds=[];
 for(const ids of [[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16],[16,15,14,13,12,11,10,9,8,7,6,5,4,3,2,1]]){
  const oldScore=champion.score;
  for(const id of ids){
   const baseNow=champion;
   const tested=candidates[id-1].filter(p=>p.hp_scale!==baseNow.stages[id-1].hp_scale||p.damage_scale!==baseNow.stages[id-1].damage_scale).map(p=>assess(apply(baseNow.stages,id,p),"S"+id+"-"+p.hp_scale+"-"+p.damage_scale));
   champion=[baseNow,...tested].sort((a,b)=>a.score-b.score)[0];
  }
  rounds.push({oldScore,newScore:champion.score,seasonal:champion.seasonal});
 }
 // Joint search over neighboring stages; only complete exact earned-rank replays.
 for(const pair of [[1,2],[3,4],[5,6],[7,8],[9,10],[11,12],[13,14],[15,16]]){
  const b=champion,[a,z]=pair,ranked=id=>candidates[id-1].map(q=>({q,r:assess(apply(b.stages,id,q),"pair-screen-S"+id)})).sort((x,y)=>x.r.score-y.r.score).slice(0,5).map(x=>x.q);
  const left=ranked(a),right=ranked(z),tested=[];
  for(const x of left)for(const y of right)tested.push(assess(apply(apply(b.stages,a,x),z,y),"pair-"+a+"-"+z));
  champion=[b,...tested].sort((x,y)=>x.score-y.score)[0];
 }
 const full=assess(champion.stages,"final");
 const extra=[0,1,2].map(s=>campaign(setup(champion.stages),s,{...invest,enhanced:true}));
 const high=champion.stages.map(s=>{
  for(const d of defs)ranks[d.id][0]=tiers[d.id]?.[s.tier]??0;
  const ks=ctx[s.id]?ctx[s.id].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k],c={...cfg,stages:{...cfg.stages,[s.id]:s}},prep=m.prepare(c,{stage:s.id,tier:0,policy:"P0",seed:501}),last=model.schedule(s).at(-1).troops.reduce((n,t)=>n+t.count,0);
  const rows=ks.map(k=>{modelCalls++;const r=m.run(prep,k);return {won:r.won,entry:r.entry,admitted:r.admitted,last:r.last,hp:r.hp}});
  return {stage:s.id,pass:rows.every(v=>v.won&&v.admitted===s.expected_count&&v.last===last),rows};
 });
 if(JSON.stringify(campaign(setup(champion.stages),0,none))!==JSON.stringify(full.runs[0]))throw Error("replay");
 if(!high.every(x=>x.pass))throw Error("high tier");
 let checks=0;for(const r of [...full.runs,...extra]){let coins=0,rem=0,rank=Object.fromEntries(defs.map(d=>[d.id,0]));for(const l of r.log){if(coins!==l.before)throw Error("before");for(const p of l.purchases){const d=skillById[p.id];if(!d.req.every(k=>rank[k]>0)||d.owners.length&&!d.owners.some(k=>rank[k]>0)||p.rank!==rank[p.id]+1||p.cost!==price[p.id][rank[p.id]]||p.cost>coins)throw Error("purchase");rank[p.id]++;coins-=p.cost}
 const tt=(l.kills+2*l.enhancedAssumed)*(10+rank.coin)+rem;rem=tt%10;const reward=Math.floor(tt/10)+l.fountainBonus;if(reward!==l.reward||rem!==l.remainder||JSON.stringify(rank)!==JSON.stringify(l.ranks))throw Error("reward");coins+=reward;if(coins!==l.after)throw Error("after");checks++;}}
 return {schema:1,kind:"REFINED_JOINT_DIFFICULTY_REPLAY",rounds,priorV4Score:v4.score,priorBeamScore:beamTrial.score,candidate:draft.candidate,acceptance:false,modelCalls,trialCount:trials.length,baseline:{seasonal:original.seasonal,retries:original.retries,clears:original.clears},selected:{seasonal:full.seasonal,score:full.score,complete:full.complete,stages:full.stages,runs:full.runs,retries:full.retries,clears:full.clears,changes:full.stages.filter((s,i)=>s.hp_scale!==base[i].hp_scale||s.damage_scale!==base[i].damage_scale).map(s=>({stage:s.id,hp_before:base[s.id-1].hp_scale,hp_after:s.hp_scale,damage_before:base[s.id-1].damage_scale,damage_after:s.damage_scale}))},enhancedSensitivity:extra,high,ledgerChecks:checks,replay:true,trials,limitations:["Selected deterministic coefficient scenarios, not human first-clear rates. Same existing price and reward, no free ranks or resources. Enhanced proportional assumption not actual enemy identities.","Uses refined high-tier-valid grid, two all-stage coordinate sweeps and eight paired sweeps, exact earned rank replays; not exhaustive.","Selection on six paths; enhanced sensitivity evaluated afterward. No actual Godot, independent seed or real player validation. Existing V3 not overwritten."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const [create,make]=adapt(read('balance_lab/fast_sim_core.mjs'),read('balance_lab/fast_sim_mechanism.mjs'));const r=campaignDifficulty(j('balance_lab/fun/integrated_draft_v3_economy.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('tests/legion_tiers.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,j('balance_lab/fun/difficulty_refined_grid_result.json'),create,make,j('balance_lab/fun/economy_skill_result.json'),j('balance_lab/fun/design_targets.json'),j('balance_lab/fun/optional_economy_difficulty_result.json'),j('balance_lab/fun/difficulty_prefix_beam_result.json'));console.log(JSON.stringify(r,null,2));
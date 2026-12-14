// Joint schedule and HP/damage scalar search; offline only.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function adapt(core,mech){
 const a="slice(0,slots[tier])",b="slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)";
 if(!core.includes(a))throw Error("adapter mismatch");
 return [Function(core.replace(/^export /m,"").replace(a,b)+"\nreturn createFastModel;")(),Function(mech.replace(/^export /m,"")+"\nreturn createMechanismModel;")()];
}
function jointScheduleSearch(draft,cal,tiers,fields,create,make,prior,design,original,previous){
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


 const base=previous.selected.stages,none={name:"none",enhanced:false},invest=prior.selectedPolicy,policies=[none,invest],order=design.hypotheses.season_order,targets=design.hypotheses.first_clear_rate;
 const timing=s=>s.segments.map(g=>[g.start,g.end,g.interval,g.request_end??g.end]);
 const key=ss=>JSON.stringify(ss.map(s=>[s.hp_scale,s.damage_scale,timing(s)]));
 const roster=s=>JSON.stringify(model.schedule(s).map(({at,...x})=>x));
 const sameExceptTiming=s=>JSON.stringify({...s,segments:s.segments.map(({start,end,interval,request_end,...g})=>g)});
 const highCache=new Map();let highCalls=0,invalid=0;const highCheck=s=>{
  const k=key([s]);if(highCache.has(k))return highCache.get(k);
  for(const d of defs)ranks[d.id][0]=tiers[d.id]?.[s.tier]??0;
  const ks=ctx[s.id]?ctx[s.id].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k],c={...cfg,stages:{...cfg.stages,[s.id]:s}},prep=m.prepare(c,{stage:s.id,tier:0,policy:"P0",seed:501}),last=model.schedule(s).at(-1).troops.reduce((n,t)=>n+t.count,0);
  const rows=ks.map(k=>{highCalls++;const r=m.run(prep,k);return {won:r.won,admitted:r.admitted,last:r.last,hp:r.hp,progress:r.progress,kills:r.kills}});
  const z={stage:s.id,pass:rows.every(r=>r.won&&r.admitted===s.expected_count&&r.last===last),rows};highCache.set(k,z);return z;
 };
 const evals=new Map(),trials=[];
 function assess(stages,label){
  const k=key(stages);if(evals.has(k))return evals.get(k);
  const runs=policies.flatMap(p=>[0,1,2].map(s=>campaign(setup(stages),s,p)));
  const complete=runs.filter(r=>r.wonStages===16).length,seasonal=order.map((season,i)=>{
   const ids=stages.filter(s=>s.season===season).map(s=>s.id),firsts=runs.flatMap(r=>r.log.filter(l=>ids.includes(l.stage)&&l.attempt===1)),first=firsts.filter(l=>l.won).length/24,byFive=runs.flatMap(r=>r.log.filter(l=>ids.includes(l.stage)&&l.won)).length/24;
   return {season,first,byFive,target:targets[i],distance:Math.max(targets[i][0]-first,first-targets[i][1],0),observedFirsts:firsts.length};
  });
  const distance=seasonal.reduce((n,s)=>n+s.distance,0),retries=runs.reduce((n,r)=>n+r.retries,0),delta=stages.reduce((n,s,i)=>n+timing(s).flat().reduce((a,v,j)=>a+Math.abs(v-timing(base[i]).flat()[j]),0)/s.duration,0);
  const score=(6-complete)*100+distance+retries*.00025+delta*.0001;
  if(!Number.isFinite(score))throw Error('nonfinite score '+label);const r={label,stages,runs,seasonal,complete,score,distance,retries};evals.set(k,r);trials.push({label,score,distance,complete,first:seasonal.map(x=>x.first)});return r;
 }
 const control=assess(base,"V6-schedule");
 if(JSON.stringify(control.runs)!==JSON.stringify(previous.selected.runs))throw Error("V6 replay");
 let rng=172901;function rand(){rng=(Math.imul(rng,1664525)+1013904223)>>>0;return rng/4294967296;}
 function propose(s,ref,style){
  const endLimit=model.schedule(ref).at(-1).at,gs=s.segments,ends=gs.slice(0,4).map(g=>g.end);
  const jitter=style===0?.12:style===1?.25:.40;
  const bounds=ends.map((v,i)=>Math.round(v+(rand()-.5)*s.duration*jitter)).sort((a,b)=>a-b);
  let start=0;const segments=[];
  for(let i=0;i<5;i++){
   const g=gs[i],end=i===4?s.duration:bounds[i],limit=i===4?Math.min(end-1,endLimit):end-1;
   if(end<=start||limit<start+g.repeat-1)return null;
   const max=Math.floor((limit-start)/Math.max(1,g.repeat-1));
   const interval=Math.min(max,Math.max(1,Math.round(g.interval*(.45+rand()*1.65))));
   let actualStart=start;
   // S16 must preserve the existing last requested packet at 743s.
   if(i===4&&s.id===16){const exact=endLimit-start;if(exact<0||exact%(g.repeat-1)!==0)return null;const dt=exact/(g.repeat-1);if(dt<1)return null;segments.push({...g,start,end,interval:dt,request_end:endLimit+1});}
   else segments.push({...g,start:actualStart,end,interval,request_end:actualStart+(g.repeat-1)*interval+1});
   start=end;
  }
  const v={...s,segments};if(sameExceptTiming(v)!==sameExceptTiming(s)||roster(v)!==roster(ref)||model.schedule(v).at(-1).at>endLimit)throw Error("roster/timing invariant");
  return v;
 }

 let champion=control;const screens=[];
 // Joint numeric/timing sweep: choose high-tier-valid scalar choices and 
 // exact campaign candidates. Fixed-price purchasing and all roster rules preserved.
 for(const pass of [0,1]){
  const ids=pass===0?[1,2,3,4,13,14,15,16,9,10,11,12,5,6,7,8]:[16,15,14,13,12,11,10,9,8,7,6,5,4,3,2,1];
  for(const id of ids){
   const anchor=champion,st=anchor.stages[id-1],ref=original[id-1],seen=new Set([key([st])]),eligible=[];let generated=0;
   const fixed=anchor.runs.map(r=>({scenario:r.scenario,rank:r.log.find(l=>l.stage===id&&l.attempt===1)?.ranks})).filter(x=>x.rank);
   const factors=[.55,.7,.85,1,1.15,1.25],variants=[st];for(let k=0;k<10;k++){const q=propose(st,ref,k%3);if(q)variants.push(q);}
   const pairs=[];for(const h of factors)for(const dmg of factors)pairs.push([h*ref.hp_scale,dmg*ref.damage_scale]);
   const proposals=[...pairs.map(([hp_scale,damage_scale])=>({...st,hp_scale,damage_scale}))];
   for(const q of variants.slice(1)){
    proposals.push(q);
    for(let z=0;z<4;z++){const [hp_scale,damage_scale]=pairs[Math.floor(rand()*pairs.length)];proposals.push({...q,hp_scale,damage_scale});}
   }
   for(const q of proposals){
    const k=key([q]);if(seen.has(k))continue;seen.add(k);generated++;
    if(!highCheck(q).pass)continue;
    const config=anchor.stages.map(s=>s.id===id?q:s),out=setup(config),rows=fixed.map(x=>out(id,x.rank,x.scenario)),wins=rows.filter(x=>x.won).length,kills=rows.reduce((n,x)=>n+x.kills,0);
    eligible.push({q,wins,kills});
   }
   const pool=[];for(const w of [...new Set(eligible.map(x=>x.wins))]){
    const group=eligible.filter(x=>x.wins===w).sort((a,b)=>a.kills-b.kills);
    pool.push(...group.slice(0,2),...group.slice(-2));
   }
   const chosen=[...new Map(pool.map(x=>[key([x.q]),x])).values()];
   const tests=chosen.map(x=>assess(anchor.stages.map(s=>s.id===id?x.q:s),"P"+pass+"-S"+id));
   champion=[anchor,...tests].sort((a,b)=>a.score-b.score)[0];
   screens.push({pass,id,generated,highPassed:eligible.length,fullCampaignCandidates:tests.length,before:anchor.score,after:champion.score,first:champion.seasonal.map(x=>x.first)});
  }
 }
 const final=champion,high=final.stages.map(highCheck),extra=[0,1,2].map(s=>campaign(setup(final.stages),s,{...invest,enhanced:true}));
 const n=modelCalls;cache.clear();const replay=policies.flatMap(p=>[0,1,2].map(s=>campaign(setup(final.stages),s,p)));
 if(JSON.stringify(replay)!==JSON.stringify(final.runs))throw Error("cold replay");
 let ledger=0;for(const r of [...replay,...extra]){let coins=0,rem=0,rank=Object.fromEntries(defs.map(d=>[d.id,0]));for(const l of r.log){if(coins!==l.before)throw Error("before");for(const p of l.purchases){const d=skillById[p.id];if(!d.req.every(k=>rank[k]>0)||d.owners.length&&!d.owners.some(k=>rank[k]>0)||p.rank!==rank[p.id]+1||p.cost!==price[p.id][rank[p.id]]||p.cost>coins)throw Error("purchase");rank[p.id]++;coins-=p.cost}const tt=(l.kills+2*l.enhancedAssumed)*(10+rank.coin)+rem;rem=tt%10;const reward=Math.floor(tt/10)+l.fountainBonus;if(reward!==l.reward||rem!==l.remainder||JSON.stringify(rank)!==JSON.stringify(l.ranks))throw Error("reward");coins+=reward;if(coins!==l.after)throw Error("after");ledger++;}}
 return {schema:1,kind:"JOINT_TIMING_SCALAR_EARNED_RANK_SEARCH",acceptance:false,baselineReplay:true,coldReplay:true,modelCalls,highCalls,totalModelCalls:modelCalls+highCalls,invalidProposals:invalid,trialCount:trials.length,screens,trials,baseline:{score:control.score,seasonal:control.seasonal},selected:final,high,enhancedSensitivity:extra,ledgerChecks:ledger,coldReplayCalls:modelCalls-n,changedStages:final.stages.filter((s,i)=>key([s])!==key([base[i]])).map(s=>s.id),numericGate:final.complete===6&&high.every(x=>x.pass)&&extra.every(x=>x.wonStages===16)&&final.seasonal.every((x,i)=>x.distance===0&&x.byFive>=design.hypotheses.clear_by_five_minimum[i]),limitations:["Same deterministic model/coefficients and purchase policies; no human clear rate or actual entry measurement.","Stage timing and HP/damage scales within original 0.55–1.25 range change. Existing roster, repeats, formation, duration, last request not later than original; S16 last request fixed. Random bounded proposals with local screening and exact campaign replay, not exhaustive. No product changes."]};
}

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const [create,make]=adapt(read('balance_lab/fast_sim_core.mjs'),read('balance_lab/fast_sim_mechanism.mjs'));const r=jointScheduleSearch(j('balance_lab/fun/integrated_draft_v5_difficulty.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('tests/legion_tiers.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,create,make,j('balance_lab/fun/economy_skill_result.json'),j('balance_lab/fun/design_targets.json'),j('data/legion/stages.json'),j('balance_lab/fun/schedule_campaign_search_result.json'));console.log(JSON.stringify(r,null,2));
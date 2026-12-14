// Equal earned-budget build comparison, no product writes.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function adapters(core,mech){
 const a='const order=policy==="P2"?',b='const order=Array.isArray(policy)?policy:policy==="P2"?',c='slice(0,slots[tier])',d="slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)";
 if(!core.includes(a)||!core.includes(c)||!mech.includes("return {progress:clamp(now/s.duration),"))throw Error("adapter mismatch");
 return [core.replace(/^export /m,"").replace(a,b).replace(c,d),mech.replace(/^export /m,"").replace("return {progress:clamp(now/s.duration),","return {minimumHp:clamp(minHp/b.hp),progress:clamp(now/s.duration),")];
}
function diversitySearch(draft,cal,fields,campaigns,create,make){
 const defs=draft.skills,byId=Object.fromEntries(defs.map(d=>[d.id,d])),price=Object.fromEntries(draft.economy.priceRows.map(p=>[p.id,p.permanentPrices])),ranks=Object.fromEntries(defs.map(d=>[d.id,[0]])),model=create(draft.stages,draft.enemies,defs,ranks,fields),mech=make(model),cfg=model.config([]),contexts=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),mean=a=>a.reduce((n,x)=>n+x,0)/a.length;
 const activeOrder={
 balanced:["bomb","chainbomb","field","split","pierce","icicle","shield","frag","crit","fire","frost","ice","knock","size","firefrag"],
 precision:["crit","size","knock","pierce","frag","bomb","split","shield","ice","fire"],
 fragment:["split","frag","pierce","firefrag","bomb","chainbomb","field","shield","crit"],
 fire:["field","firefrag","fire","bomb","chainbomb","frag","crit","shield","split"],
 frost:["icicle","frost","ice","pierce","split","bomb","shield","frag","crit"],
 fortress:["shield","frontstop","blockade","knock","frost","ice","bomb","split","field","chainbomb","crit"],
 auxiliary:["bomb","split","frag","pierce","shield","crit","field","chainbomb","ice","fire"]
 };
 const allActives=defs.filter(d=>d.type==="A").map(d=>d.id);
 for(const k of Object.keys(activeOrder))activeOrder[k]=[...new Set([...activeOrder[k],...allActives])];
 const basic=["attack","rate","life","count","speed"],defense=["def","castleHP","repair","emergency","shield","wideShield","wallUnlock","wall","blockade","frontstop"];
 const focus={precision:["crit","critd","size","knock","pierce","fragp"],fragment:["frag","fragp","split","resplit","pierce","firefrag"],fire:["crit","fire","burn","firefrag","field","frag","knock","size"],frost:["ice","slow","frost","icicle","speed","life"],fortress:defense,auxiliary:["count","aux","auxexpand","speed","life","attack","rate"],balanced:[]};
 function weight(d,style,rank,boost){let w=basic.includes(d.id)?1.7:defense.includes(d.id)?1.3:d.group==="economy"?.08:.85;if(focus[style].includes(d.id))w*=boost;return w*(rank===0?1.25:1)}
 function buy(budget,style,boost,expo){
  const r=Object.fromEntries(defs.map(d=>[d.id,0])),purchases=[];let coins=budget;
  while(true){const options=defs.filter(d=>d.group!=="economy"&&r[d.id]<d.max&&price[d.id][r[d.id]]<=coins&&d.req.every(id=>r[id]>0)&&(!d.owners.length||d.owners.some(id=>r[id]>0)));
   if(!options.length)break;
   options.sort((a,b)=>weight(b,style,r[b.id],boost)/price[b.id][r[b.id]]**expo-weight(a,style,r[a.id],boost)/price[a.id][r[a.id]]**expo||a.id.localeCompare(b.id));
   const d=options[0],cost=price[d.id][r[d.id]];coins-=cost;r[d.id]++;purchases.push({id:d.id,rank:r[d.id],cost});
  }
  return {ranks:r,spent:budget-coins,coins,purchases};
 }
 let modelRuns=0;
 function evaluate(stage,build,ks,style){
  for(const d of defs)ranks[d.id][0]=build.ranks[d.id];
  const p=mech.prepare(cfg,{stage,tier:0,policy:activeOrder[style],seed:501});
  const rows=ks.map(k=>{modelRuns++;const r=mech.run(p,k);if(![r.entry,r.progress,r.hp,r.minimumHp,r.dps].every(Number.isFinite)||r.admitted>r.requested||r.kills>r.admitted)throw Error("model accounting");return {won:r.won,progress:r.progress,entry:r.entry,hp:r.hp,minHp:r.minimumHp,kills:r.kills,dps:r.dps,basicDps:r.basicDps,activeDps:r.activeDps,rawIncoming:r.rawIncoming,blockedSeconds:r.blockedSeconds,launchAcceptance:r.launchAcceptance}});
  return {equipped:p.b.equipped,mainPower:p.b.mainPower,auxPower:p.b.auxPower,skillPower:p.b.skillPower,rows,summary:{allWin:rows.every(r=>r.won),minEntry:Math.min(...rows.map(r=>r.entry)),minProgress:Math.min(...rows.map(r=>r.progress)),minHp:Math.min(...rows.map(r=>r.minHp)),meanKills:mean(rows.map(r=>r.kills)),meanDamageRate:mean(rows.map(r=>r.dps)),activeDamageShare:mean(rows.map(r=>r.activeDps/Math.max(1e-9,r.dps))),meanIncoming:mean(rows.map(r=>r.rawIncoming)),unspent:build.coins}};
 }
 const stages=[4,7,11,16],results=[];
 for(const id of stages){
  // Identical total resource across alternatives: lower median of earned balances
  // at the first start of this stage, computed from the original earned ledgers.
  const budgets=campaigns.map(c=>c.log.filter(l=>l.stage<id).reduce((n,l)=>n+l.reward,0)).sort((a,b)=>a-b),budget=budgets[Math.floor((budgets.length-1)/2)];
  const ks=contexts[id]?contexts[id].alternatives.map(x=>x.k):[contexts[2].alternatives[0].k,contexts[9].alternatives[0].k],seen=new Set(),builds=[];
  for(const style of Object.keys(activeOrder))for(const boost of style==="balanced"?[1]:[2,4,7])for(const expo of [.35,.5,.75]){
   const b=buy(budget,style,boost,expo),key=style+"/"+JSON.stringify(b.ranks);if(seen.has(key))continue;seen.add(key);
   const result=evaluate(id,b,ks,style);builds.push({id:`${style}-${boost}-${expo}`,style,boost,expo,...b,...result});
  }
  const viable=builds.filter(b=>b.summary.allWin&&b.summary.minEntry>=.95&&b.spent>=budget*.9);
  const axes=["minHp","meanKills","minEntry","unspent"];
  const pareto=viable.filter(a=>!viable.some(b=>a!==b&&axes.every(k=>b.summary[k]>=a.summary[k]-1e-8)&&axes.some(k=>b.summary[k]>a.summary[k]+1e-8)));
  let pair=null;
  for(let i=0;i<pareto.length;i++)for(let k=i+1;k<pareto.length;k++){
   const a=pareto[i],b=pareto[k];if(a.style===b.style)continue;
   const rankDistance=defs.reduce((n,d)=>n+Math.abs(a.ranks[d.id]-b.ranks[d.id]),0),differentSlots=new Set([...a.equipped.filter(x=>!b.equipped.includes(x)),...b.equipped.filter(x=>!a.equipped.includes(x))]).size,shareGap=Math.abs(a.summary.activeDamageShare-b.summary.activeDamageShare),score=rankDistance+differentSlots*3+shareGap*10;
   if(rankDistance<3||differentSlots<1)continue;
   if(!pair||score>pair.score)pair={a:a.id,b:b.id,rankDistance,differentSlots,shareGap,score};
  }
  const stress=pair?[pair.a,pair.b].map(id2=>{const b=builds.find(x=>x.id===id2),r=evaluate(id,b,mech.grid,b.style);return {id:id2,...r.summary,cases:r.rows.length,wonCases:r.rows.filter(x=>x.won).length,fullEntryCases:r.rows.filter(x=>x.entry>=1-1e-9).length}}):[];
  results.push({stage:id,budget,budgetEvidence:budgets,calibrationScope:contexts[id]?"HISTORIC_CONTEXT":"EXTRAPOLATION",candidateCount:builds.length,viableCount:viable.length,paretoCount:pareto.length,paretoIds:pareto.map(b=>b.id),pair,stress,builds});
 }
 const replay=results.map(r=>{if(!r.pair)return null;const b=r.builds.find(x=>x.id===r.pair.a),ks=contexts[r.stage]?contexts[r.stage].alternatives.map(x=>x.k):[contexts[2].alternatives[0].k,contexts[9].alternatives[0].k],rep=evaluate(r.stage,b,ks,b.style);if(JSON.stringify(rep.rows)!==JSON.stringify(b.rows))throw Error("replay mismatch");return r.stage}).filter(Boolean);
 return {schema:1,kind:"EQUAL_EARNED_BUDGET_BUILD_DIVERSITY",candidate:draft.candidate,scope:"COHORT_MODEL_ONLY",acceptance:false,stages:results,modelRuns,replay,stagePairs:results.filter(r=>r.pair).length,viabilityRule:"All selected coefficients survive and >=95% admission; spend at least 90% of same earned budget. 95% is a screening threshold, not F04 full admission.",dominanceAxes:axesDescription(),limitations:["Same available budget, not identical spend; hypothetical legal respec from zero, no forced grants. No actual player or actual campaign path for these builds.","Loadout order controlled, owned-slot count calculated; engine cast aim/position/timing not simulated. All 48 grid stress cases are deterministic sensitivity, not win probabilities.","Season representatives S04/S07/S11/S16; S04/S07/S11 extrapolated. Pareto membership depends on chosen axes and heuristic model, no universal optimality.","This only addresses part of F09; active aim target and all 27 metrics remain incomplete."]};
 function axesDescription(){return ["minimum normalized HP across selected coefficients","mean modeled kills","minimum admission fraction","unspent earned coins"]}
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const [core,mech]=adapters(read('balance_lab/fast_sim_core.mjs'),read('balance_lab/fast_sim_mechanism.mjs')),create=Function(core+'\nreturn createFastModel;')(),make=Function(mech+'\nreturn createMechanismModel;')();const e=j('balance_lab/fun/economy_price_search_result.json'),r=j('balance_lab/fun/economy_reserve_refine_result.json');const t=Date.now(),result=diversitySearch(j('balance_lab/fun/integrated_draft_v3_economy.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,[...e.selected.campaigns,...r.selected.flatMap(t=>t.runs)],create,make);result.elapsedMs=Date.now()-t;console.log(JSON.stringify(result,null,2));

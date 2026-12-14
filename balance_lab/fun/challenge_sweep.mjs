// Stage difficulty sensitivity, existing cohort model and earned ranks. No product writes.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function adapters(core,mech){
 const a='const order=policy==="P2"?',b='const order=Array.isArray(policy)?policy:policy==="P2"?',c='slice(0,slots[tier])',d="slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)";
 if(!core.includes(a)||!core.includes(c)||!mech.includes("return {progress:clamp(now/s.duration),"))throw Error("adapter mismatch");
 return [core.replace(/^export /m,"").replace(a,b).replace(c,d),mech.replace(/^export /m,"").replace("return {progress:clamp(now/s.duration),","return {minimumHp:clamp(minHp/b.hp),progress:clamp(now/s.duration),")];
}

function challengeSweep(draft,originalStages,cal,tiers,fields,design,campaigns,create,make){
 const defs=draft.skills,ranks=Object.fromEntries(defs.map(d=>[d.id,[0]])),model=create(draft.stages,draft.enemies,defs,ranks,fields),mech=make(model),cfg=model.config([]),ctx=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),mean=a=>a.reduce((n,x)=>n+x,0)/a.length,copy=x=>JSON.parse(JSON.stringify(x));let calls=0;
 const pars=id=>ctx[id]?ctx[id].alternatives.map(a=>a.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k];
 function setRanks(r){for(const d of defs)ranks[d.id][0]=r[d.id]??0}
 const fitRows=[],allOptions=[];
 for(const s of draft.stages){
  const original=originalStages[s.id-1],firsts=campaigns.map(c=>({scenario:c.scenario,ranks:c.log.find(l=>l.stage===s.id&&l.attempt===1).ranks})),unique=Array.from(new Map(firsts.map(x=>[x.scenario+"/"+JSON.stringify(x.ranks),x])).values()),recommended=Object.fromEntries(defs.map(d=>[d.id,tiers[d.id]?.[s.tier]??0])),ks=pars(s.id);
  const originalLast=model.schedule(s).at(-1).troops.reduce((n,t)=>n+t.count,0);
  const hpChoices=[...new Set([s.hp_scale,...[.55,.7,.85,1,1.1,1.25].map(f=>original.hp_scale*f)])].sort((a,b)=>a-b),damageChoices=[...new Set([s.damage_scale,...[.55,.85,1.1,1.25].map(f=>original.damage_scale*f)])].sort((a,b)=>a-b);
  const options=[];
  for(const hp_scale of hpChoices)for(const damage_scale of damageChoices){
   const c={...cfg,stages:{...cfg.stages,[s.id]:{...cfg.stages[s.id],hp_scale,damage_scale}}};
   setRanks(recommended);const prep=mech.prepare(c,{stage:s.id,tier:0,policy:"P0",seed:501});
   const high=ks.map(k=>{calls++;return mech.run(prep,k)});
   if(!high.every(v=>v.won&&v.admitted===s.expected_count&&v.last===originalLast))continue;
   const first=unique.map(a=>{setRanks(a.ranks);const p=mech.prepare(c,{stage:s.id,tier:0,policy:"P0",seed:501});calls++;const v=mech.run(p,ks[a.scenario%ks.length]);return {key:a.scenario+"/"+JSON.stringify(a.ranks),won:v.won,minimumHp:v.minimumHp,progress:v.progress,entry:v.entry,kills:v.kills}});
   const resultByKey=Object.fromEntries(first.map(a=>[a.key,a])),out=firsts.map(a=>resultByKey[a.scenario+"/"+JSON.stringify(a.ranks)]);
   const win=mean(out.map(v=>+v.won)),hp=mean(high.map(v=>v.minimumHp)),incoming=mean(high.map(v=>v.rawIncoming)),minProgress=Math.min(...out.map(v=>v.progress)),highEntry=Math.min(...high.map(v=>v.entry));
   // Score calibrated sensitivity, not an estimate of human probability.
   const target=design.hypotheses.first_clear_rate[design.hypotheses.season_order.indexOf(s.season)],mid=(target[0]+target[1])/2;
   const distance=Math.abs(win-mid),change=Math.abs(Math.log(hp_scale/s.hp_scale))+Math.abs(Math.log(damage_scale/s.damage_scale));
   options.push({hp_scale,damage_scale,firstWin:win,highMinHpMean:hp,firstMinProgress:minProgress,meanIncoming:incoming,highEntry,highMinHp:Math.min(...high.map(v=>v.minimumHp)),score:distance+.12*Math.abs(hp-.4)+.10*(1-minProgress)+.015*change,first:out.map(({key,...a})=>a),high:high.map(v=>({hp:v.hp,minimumHp:v.minimumHp,entry:v.entry,won:v.won,kills:v.kills,last:v.last}))});
  }
  if(!options.length)throw Error("no high-tier baseline "+s.id);
  const baseline=options.find(a=>a.hp_scale===s.hp_scale&&a.damage_scale===s.damage_scale);if(!baseline)throw Error("baseline not full "+s.id);
  options.sort((a,b)=>a.score-b.score||b.firstMinProgress-a.firstMinProgress);
  const best=options[0];fitRows.push({stage:s.id,season:s.season,uniqueFirstProfiles:unique.length,optionsPassingHighTier:options.length,base:baseline,best,minFirstWin:Math.min(...options.map(x=>x.firstWin)),maxFirstWin:Math.max(...options.map(x=>x.firstWin))});allOptions.push({stage:s.id,options:options.map(({first,high,...a})=>a)});
 }
 const chosen=copy(draft);for(const s of chosen.stages){const b=fitRows[s.id-1].best;s.hp_scale=b.hp_scale;s.damage_scale=b.damage_scale}
 const seasonal=design.hypotheses.season_order.map((season,i)=>{const a=fitRows.filter(s=>s.season===season),target=design.hypotheses.first_clear_rate[i],base=mean(a.map(x=>x.base.firstWin)),best=mean(a.map(x=>x.best.firstWin)),minAttainable=mean(a.map(x=>x.minFirstWin)),maxAttainable=mean(a.map(x=>x.maxFirstWin));return {season,target,base,best,minAttainable,maxAttainable,baseHighMinHp:mean(a.map(x=>x.base.highMinHpMean)),bestHighMinHp:mean(a.map(x=>x.best.highMinHpMean)),targetFeasibleInGrid:minAttainable<=target[1]&&maxAttainable>=target[0]}});
 return {schema:1,kind:"FIXED_HIGH_TIER_EARNED_PROFILE_DIFFICULTY_SCREEN",candidate:draft.candidate,acceptance:false,modelRuns:calls,rows:fitRows,seasonal,allOptions,proposedStages:chosen.stages,limitations:["Uses prior first-attempt purchased ranks frozen; no campaign re-run yet. Coefficient scenarios not probabilities; duplicate campaign profiles weighted equally to prior selected paths.","High-tier fixed fixtures must survive and admit all. HP and damage scales constrained to existing 0.55..1.25× original values. Existing schedule and economy fixed.","Independent stage choices may change later earnings; candidate must replay from zero before promotion. Ten contexts extrapolated."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const [core,mech]=adapters(read('balance_lab/fast_sim_core.mjs'),read('balance_lab/fast_sim_mechanism.mjs')),create=Function(core+'\nreturn createFastModel;')(),make=Function(mech+'\nreturn createMechanismModel;')();const e=j('balance_lab/fun/economy_price_search_result.json'),r=j('balance_lab/fun/economy_reserve_refine_result.json');const t=Date.now(),result=challengeSweep(j('balance_lab/fun/integrated_draft_v3_economy.json'),j('data/legion/stages.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('tests/legion_tiers.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,j('balance_lab/fun/design_targets.json'),[...e.selected.campaigns,...r.selected.flatMap(t=>t.runs)],create,make);result.elapsedMs=Date.now()-t;console.log(JSON.stringify(result,null,2));

// Targeted expensive-node saving policies; no product writes.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';import {createMechanismModel} from '../fast_sim_mechanism.mjs';
function economyReserve(draft,cal,tiers,fields,create,make,saved){
 const defs=draft.skills,byId=Object.fromEntries(defs.map(d=>[d.id,d])),ctx=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),params=id=>ctx[id]?ctx[id].alternatives.map(x=>x.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k],ranks=Object.fromEntries(defs.map(d=>[d.id,[0]]));
 const model=create(draft.stages,draft.enemies,defs,ranks,fields),mech=make(model),cfg=model.config([]),cache=new Map();
 const budget=defs.map(d=>({id:d.id,firstTier:tiers[d.id]?.findIndex(x=>x>0)??-1}));
 const base={attack:[8,70,400,1800,8200],rate:[10,80,450,2100,11000],life:[12,100,650,2600,11000],count:[18,180,1800],speed:[35,150,750,2600,10500],def:[12,90,420,1500,4200],castleHP:[25,150,600,2200,5800],repair:[70,250,750,1800,3800],emergency:[600,1700,4500],crit:[12,180,800,1700,4000],size:[12,180,650,1500,3800],knock:[45,400,1500],frag:[55,350,1200],fire:[50],bomb:[160,500,1800,3500,6500],ice:[120],shield:[100,550,1600],split:[450,1600,4500],pierce:[500,1600,4500],frost:[650,1800,4500],field:[1300,2800,5200,7800,11500],chainbomb:[1100,2300,4100,6500,10000],icicle:[1500,2900,5100,8000,12000],firefrag:[900,2200,5000],critd:[600,2300,5500],burn:[550,2200,6500],fragp:[850,3000,7200],resplit:[6500],aux:[800],auxexpand:[6500],slow:[700,2600,6400],wideShield:[1200,2800,6500,11500,18000],wallUnlock:[400],wall:[850,2000,5500,9000,15000],blockade:[1600,3500,6500,10000,16000],frontstop:[1900,3800,7500,12000,20000],coin:[25,150,600,2100,6500],heart:[40,180,700,2200,5500],coinfountain:[1000,2600,6000,11000,18000]};
 if(defs.some(d=>base[d.id]?.length!==d.max))throw Error("price coverage");
 function roundPrice(n){const step=n>=1000?100:n>=100?10:n>=30?5:1;return Math.max(1,Math.round(n/step)*step)}
 function prices(scale,rareScale){return Object.fromEntries(defs.map(d=>[d.id,base[d.id].map((p,i)=>roundPrice(p*(i===0&&["attack","rate","life","count","crit","size"].includes(d.id)?1:scale)*(d.type==="D"||d.id==="aux"||d.type==="P"&&d.group==="attack"&&i>=3?rareScale:1)))]));}
 const legal=(d,r)=>d.req.every(id=>(r[id]??0)>0)&&(!d.owners.length||d.owners.some(id=>(r[id]??0)>0));
 const weight={attack:1.6,rate:1.5,count:1.8,crit:1.5,size:1.2,def:1.5,castleHP:1.5,repair:1.3,bomb:1.8,aux:1.7,critd:1.4,speed:1,life:1,knock:1,frag:1,fire:1,split:1.3,shield:1.3,ice:.9,emergency:1.1};
 function outcome(id,r,scenario){const key=id+"/"+scenario+"/"+defs.map(d=>r[d.id]??0).join(",");if(cache.has(key))return cache.get(key);for(const d of defs)ranks[d.id][0]=r[d.id]??0;const k=params(id)[scenario%params(id).length],prep=mech.prepare(cfg,{stage:id,tier:0,policy:"P0",seed:501}),v=mech.run(prep,k);const result={won:v.won,kills:v.kills,entry:v.entry,progress:v.progress,hp:v.hp,last:v.last};cache.set(key,result);return result}
 function campaign(price,scenario,policy=0){let coins=0,earned=0,spent=0,r=Object.fromEntries(defs.map(d=>[d.id,0])),log=[],history=[],retries=0,wonStages=0,maxAttempts=0;
 for(const s of draft.stages){let won=false;
 for(let attempt=1;attempt<=5;attempt++){
 const before=coins,purchases=[],target=Math.min(7,s.tier+(attempt>1?Math.floor((attempt-1)/2):0));
 // Purchase a legal subset of the designated tier (no grants, no rank reset).
 while(true){const avail=defs.filter(d=>!(policy?.node===d.id&&s.id>=policy.start&&coins<price[d.id][r[d.id]]+policy.buffer)&&r[d.id]<(tiers[d.id]?.[target]??0)&&legal(d,r)&&price[d.id][r[d.id]]<=coins);
 if(!avail.length)break;
 const focus=policy?.node&&s.id>=policy.start?byId[policy.node]:null;
 if(focus&&target>=4&&r[focus.id]===0&&legal(focus,r)&&price[focus.id][0]+policy.buffer>coins&&attempt===1)break;
 if(focus&&target>=4&&r[focus.id]===0&&legal(focus,r)&&price[focus.id][0]+policy.buffer<=coins){
 const cost=price[focus.id][0];coins-=cost;spent+=cost;r[focus.id]++;purchases.push({id:focus.id,rank:r[focus.id],cost});continue;
 }
 avail.sort((a,b)=>{
 const score=d=>{const cost=price[d.id][r[d.id]],w=weight[d.id]??.65;return (w*(r[d.id]===0?1.5:1))/(Math.sqrt(cost))};
 return score(b)-score(a)||a.id.localeCompare(b.id)});
 const d=avail[0],cost=price[d.id][r[d.id]];coins-=cost;spent+=cost;r[d.id]++;purchases.push({id:d.id,rank:r[d.id],cost});}
 const result=outcome(s.id,r,scenario),reward=result.kills;coins+=reward;earned+=reward;
 if(coins!==earned-spent||coins<0)throw Error("ledger");
 log.push({stage:s.id,attempt,targetTier:target,before,purchases,ranks:{...r},...result,reward,after:coins});
 if(result.won){won=true;wonStages++;history.push({stage:s.id,attempts:attempt,coins,earned,spent,ranks:{...r}});maxAttempts=Math.max(maxAttempts,attempt);break}
 retries++;
 }
 if(!won)break;
 }
 return {scenario,policy,wonStages,retries,maxAttempts,earned,spent,coins,log,history,finalRanks:r};
 }
 const price=Object.fromEntries(saved.selected.priceRows.map(row=>[row.id,row.permanentPrices])),trials=[];
 for(const node of ["resplit","auxexpand"])for(const start of [10,11,12,13])for(const buffer of [0,2000,4000]){
 const policy={node,start,buffer},runs=[0,1,2].map(s=>{const r=campaign(price,s,policy);r.targetPurchase=r.log.flatMap(l=>l.purchases.filter(p=>p.id===node).map(p=>({...p,stage:l.stage,attempt:l.attempt}))).at(0)??null;return r;});
 const cleared=runs.filter(r=>r.wonStages===16).length,bought=runs.filter(r=>r.targetPurchase).length,minStages=Math.min(...runs.map(r=>r.wonStages)),retryBuys=runs.filter(r=>r.targetPurchase?.attempt>1).length;
 trials.push({policy,cleared,bought,minStages,retryBuys,runs,score:100*cleared+10*bought+minStages+retryBuys});
 }
 const best=["resplit","auxexpand"].map(n=>trials.filter(t=>t.policy.node===n).sort((a,b)=>b.score-a.score||a.policy.start-b.policy.start||a.policy.buffer-b.policy.buffer)[0]);
 for(const t of best){const r=campaign(price,0,t.policy),o={...t.runs[0]};delete o.targetPurchase;if(JSON.stringify(r)!==JSON.stringify(o))throw Error("replay");}
 return {schema:1,candidate:draft.candidate,kind:"TARGETED_SAVING_REFINEMENT",selected:best,trials:trials.map(({runs,...t})=>t),modelRuns:cache.size,replay:true,limitations:["Exploratory deterministic model only; selected policies not empirical human behavior. Same prices, no currency or rank grants. Reserve buffer is an agent purchasing policy, not a game restriction."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const core=read('balance_lab/fast_sim_core.mjs').replace(/^export /m,'').replace('slice(0,slots[tier])',"slice(0,[0,0,5,8,11,14].filter(n=>Object.values(c.skills).filter(d=>d.type==='A'&&r(d.id)>0).length>=n).length)");const create=Function(core+'\nreturn createFastModel;')();const t=Date.now(),r=economyReserve(j('balance_lab/fun/integrated_draft_v3.json'),j('balance_lab/fun/fast_context_calibration_result.json'),j('tests/legion_tiers.json'),j('balance_lab/fun/economy_fixture_outcomes.json').fields,create,createMechanismModel,j('balance_lab/fun/economy_price_search_result.json'));r.elapsedMs=Date.now()-t;console.log(JSON.stringify(r,null,2));
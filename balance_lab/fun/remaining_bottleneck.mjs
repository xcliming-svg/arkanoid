// Targeted remaining bottleneck search; no product writes.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
import {createFastModel} from '../fast_sim_core.mjs';import {createMechanismModel} from '../fast_sim_mechanism.mjs';
function finalBottleneck(stages,enemies,skills,model,mech,cal,prior){
 const ctx=Object.fromEntries(cal.contexts.map(c=>[c.stage,c])),params=id=>ctx[id]?ctx[id].alternatives.map(x=>x.k):[ctx[2].alternatives[0].k,ctx[9].alternatives[0].k];
 const defs=Object.fromEntries(skills.map(s=>[s.id,s])),clone=x=>JSON.parse(JSON.stringify(x)),ref=stages.map(s=>JSON.stringify(model.schedule(s).map(({at,...r})=>r))),failing=prior.stages.filter(r=>!r.full).map(r=>r.stage),earlyIds=new Set(failing.flatMap(id=>stages[id-1].segments.flatMap(g=>g.troops.map(t=>t.enemy_id))));
 const base=prior.numeric_changes;let runs=0,checks=0;
 function makeChanges(crit,knock,bomb,speed,slow){const map=new Map(base.map(c=>[`${c.table}/${c.id}/${c.field}`,c]));
 const put=(table,id,field,before,after)=>map.set(`${table}/${id}/${field}`,{table,id,field,before,after});
 put("skills","crit","base",defs.crit.base,crit);
 put("skills","knock","base",defs.knock.base,defs.knock.base*knock);
 put("skills","knock","growth",defs.knock.growth,defs.knock.growth*knock);
 put("skills","knock","cd",defs.knock.cd,3);
 put("skills","bomb","base",defs.bomb.base,defs.bomb.base*bomb);
 put("skills","bomb","growth",defs.bomb.growth,defs.bomb.growth*bomb);
 put("skills","bomb","cd",defs.bomb.cd,3);
 put("skills","ice","base",defs.ice.base,defs.ice.base*slow);
 put("skills","ice","cd",defs.ice.cd,3);
 for(const e of enemies)if(earlyIds.has(e.id))put("enemies",e.id,"speed",e.speed,e.speed*speed);
 return [...map.values()].filter(c=>c.before!==c.after);}
 function schedule(s,changes){for(const x of changes)Object.assign(s.segments[x.segment],{start:x.start_after,end:x.end_after,interval:x.interval_after,request_end:x.request_end_after});
 if(JSON.stringify(model.schedule(s).map(({at,...r})=>r))!==ref[s.id-1])throw Error("roster");}
 function evaluate(c,id,changes,tier=null){const s=clone(c.stages[id]);schedule(s,changes);const last=model.schedule(s).at(-1).troops.reduce((a,t)=>a+t.count,0),p=mech.prepare({...c,stages:{...c.stages,[id]:s}},{stage:id,tier:tier??s.tier,policy:"P0",seed:501});
 const rows=params(id).map(k=>{runs++;const r=mech.run(p,k);if(r.admitted>r.requested||r.requested>s.expected_count||r.peak>p.cap+1e-7)throw Error("accounting");return {progress:r.progress,entry:r.entry,hp:r.hp,won:r.won,requested:r.requested,admitted:r.admitted,last:r.last}});
 const progress=Math.min(...rows.map(r=>r.progress)),entry=Math.min(...rows.map(r=>r.entry)),hpMean=rows.reduce((a,r)=>a+r.hp,0)/rows.length,full=rows.every(r=>r.won&&r.admitted===s.expected_count&&r.last===last);
 checks++;return {stage:id,tier:tier??s.tier,full,progress,entry,hpMean,expectedLastPacket:last,changes,rows,score:.45*progress+.45*entry+.1*(1-Math.max(0,hpMean-.85,.15-hpMean))};}
 const cand=[];
 for(const crit of [3,3.5,4,5])for(const knock of [1,2,4])for(const bomb of [1.5,2.5,4])for(const speed of [.8,1,1.25,1.5,1.75])for(const slow of [1,4]){
 const changes=makeChanges(crit,knock,bomb,speed,slow),c=model.config(changes);
 if(!model.requestAudit(c).valid)throw Error("request");
 const rows=failing.map(id=>evaluate(c,id,prior.stages[id-1].changes));
 cand.push({id:`crit${crit}-knock${knock}-bomb${bomb}-speed${speed}-ice${slow}`,changes,rows,full:rows.filter(x=>x.full).length,score:rows.reduce((a,b)=>a+b.score,0)/rows.length});}
 cand.sort((a,b)=>b.full-a.full||b.score-a.score||a.id.localeCompare(b.id));
 const top=cand.slice(0,12).map(g=>{const c=model.config(g.changes),rows=prior.stages.map(r=>evaluate(c,r.stage,r.changes));return {...g,rows,full:rows.filter(r=>r.full).length,score:rows.reduce((a,b)=>a+b.score,0)/rows.length}}).sort((a,b)=>b.full-a.full||b.score-a.score);
 const best=top[0],c=model.config(best.changes);
 let seed=95173;function rnd(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
 function propose(s,bounds,ratios){let cursor=0;const changes=[],originalLast=model.schedule(s).at(-1).at;
 for(const [i,g] of s.segments.entries()){const end=i===4?s.duration:bounds[i],span=end-cursor;if(span<g.repeat)return null;const lastLimit=i===4?Math.min(end-1,originalLast):end-1;if(lastLimit<cursor+g.repeat-1)return null;const interval=Math.min(Math.floor((lastLimit-cursor)/Math.max(1,g.repeat-1)),Math.max(1,Math.floor(g.interval*ratios[i])));const cutoff=cursor+(g.repeat-1)*interval+1;if(cutoff>end||interval<1)return null;changes.push({stage:s.id,segment:i,start_before:g.start,start_after:cursor,end_before:g.end,end_after:end,interval_before:g.interval,interval_after:interval,request_end_before:g.request_end??g.end,request_end_after:cutoff});cursor=end;}return changes;}
 const rows=best.rows.map(row=>{let champ=row;if(row.full)return row;const s=stages[row.stage-1],seen=new Set();
 for(let i=0;i<180;i++){const bounds=s.segments.slice(0,4).map(g=>Math.round(g.end+(rnd()-.5)*s.duration*.25)),ratios=Array.from({length:5},()=>.65+rnd()*.9),ch=propose(s,bounds,ratios);if(!ch)continue;const key=JSON.stringify(ch.map(x=>[x.start_after,x.end_after,x.interval_after]));if(seen.has(key))continue;seen.add(key);const r=evaluate(c,row.stage,ch);if(Number(r.full)>Number(champ.full)||r.full===champ.full&&r.score>champ.score)champ=r;}return champ;});
 let replay=0;for(const r of rows){if(JSON.stringify(r)!==JSON.stringify(evaluate(c,r.stage,r.changes)))throw Error("replay");replay++;}
 const uplift=rows.filter(x=>!x.full).map(r=>({stage:r.stage,experiments:[1,2].filter(d=>r.tier+d<=7).map(d=>evaluate(c,r.stage,r.changes,r.tier+d))}));
 return {schema:1,kind:"REMAINING_BOTTLENECK_FIXED_TIER",acceptance:false,sourceCandidate:prior.sourceCandidate,candidate:best.id,globalCandidates:cand.length,modelRuns:runs,stageTests:checks,fullStages:rows.filter(x=>x.full).length,entryStages:rows.filter(x=>x.entry===1).length,replay,numeric_changes:best.changes,schedule_changes:rows.flatMap(r=>r.changes),stages:rows,uplift,limitations:["Fixed original tier and P0 loadout for scored result. Uplift is diagnostic only; no free growth or claim of accessibility.","Same six historical fits and ten unvalidated extrapolations. No engine execution. Model effects and launch acceptance approximated.","Candidate not adopted until complete numeric/physical and fairness gates; early active boosts may distort challenge."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');const read=p=>fs.readFileSync(path.join(root,p),'utf8');const j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const stages=j('data/legion/stages.json'),enemies=j('data/legion/enemies.json'),tiers=j('tests/legion_tiers.json');const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
const fields=Object.fromEntries(["spring","summer","autumn","winter"].map(s=>{const t=read('data/battlefields/'+s+'.tres');return [s,{width:+t.match(/world_size\s*=\s*Vector2i\((\d+),/)[1],height:+t.match(/world_size\s*=\s*Vector2i\(\d+,\s*(\d+)\)/)[1],wall:+t.match(/wall_top\s*=\s*(\d+)/)[1]}]}));const model=createFastModel(stages,enemies,skills,tiers,fields),mech=createMechanismModel(model),t=Date.now();const result=finalBottleneck(stages,enemies,skills,model,mech,j('balance_lab/fun/fast_context_calibration_result.json'),j('balance_lab/fun/schedule_refinement_result.json'));result.elapsedMs=Date.now()-t;console.log(JSON.stringify(result,null,2));

// Static rank audit: selected scalar bounds only, no Godot launch or product writes.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
function rankAudit(skills,tiers,local,previous){
 const original=Object.fromEntries(skills.map(x=>[x.id,x]));
 function inspect(changes){
  const defs=JSON.parse(JSON.stringify(original)),seen=new Set();
  for(const c of changes.filter(x=>x.table==="skills")){
   const k=c.id+"/"+c.field;if(seen.has(k))throw Error("duplicate "+k);seen.add(k);
   const parts=c.field.split("."),obj=parts.length===2?defs[c.id]?.[parts[0]]:defs[c.id],f=parts.at(-1);
   if(!obj||typeof obj[f]!=="number"||Math.abs(obj[f]-c.before)>1e-8||!Number.isFinite(c.after))throw Error("invalid patch "+k);
   obj[f]=c.after;
  }
  const issues=[],rows=[];
  const value=(id,r,t=0)=>{const d=defs[id];r=Math.max(0,Math.min(d.max,r));t=r>0?Math.max(0,Math.min(d.extra,t)):0;if(d.type==="A"&&r===0)return 0;if(id==="rate")return d.base/(1+d.growth*r);if(id==="speed")return d.base*(1+d.growth*r);return d.base+d.growth*(d.type==="A"?r+t-1:r)};
  function assertAt(ok,id,r,t,rule){if(!ok)issues.push({id,rank:r,extra:t,rule})}
  const whole=(x,min,max)=>Number.isInteger(x)&&x>=min&&x<=max;
  const limits={count:[1,4],frag:[1,8],firefrag:[1,8],split:[1,5],pierce:[0,7],icicle:[1,10],fragp:[0,3],resplit:[0,1]};
  for(const d of Object.values(defs)){
   const levels=[];
   for(let r=0;r<=d.max;r++)for(let t=0;t<=(d.type==="A"&&r>0?d.extra:0);t++){
    const v=value(d.id,r,t),cooldown=d.id==="crit"?v:d.cd;
    assertAt(Number.isFinite(v)&&v>=0,d.id,r,t,"finite nonnegative");
    if(["attack","rate","speed","life","castleHP"].includes(d.id))assertAt(v>0,d.id,r,t,"positive scalar");
    if(d.type==="A"&&r>0)assertAt(v>0&&cooldown>0,d.id,r,t,"active scalar/cooldown positive");
    if(limits[d.id]&&(d.type!=="A"||r>0))assertAt(whole(v,...limits[d.id]),d.id,r,t,"integer runtime range");
    if(d.id==="wideShield")assertAt(v<=.4,d.id,r,t,"shield half width <= .4");
    if(d.id==="wallUnlock")assertAt(v<=1,d.id,r,t,"wall ratio <= 1");
    if(d.id==="def")assertAt(v<=1,d.id,r,t,"def ratio <=1");
    const permanentCost=Array.from({length:r},(_,i)=>20+5*(d.stage-1)+15*i).reduce((a,b)=>a+b,0);
    const bonusCost=Array.from({length:t},(_,i)=>20+5*(d.stage-1)+15*i).reduce((a,b)=>a+b,0);
    levels.push({rank:r,extra:t,value:v,cooldown,permanentCost,bonusCost});
   }
   rows.push({id:d.id,type:d.type,stage:d.stage,max:d.max,extra:d.extra,base:d.base,growth:d.growth,levels});
  }
  for(let a=0;a<=defs.aux.max;a++)for(let x=0;x<=defs.auxexpand.max;x++)if(a>0)assertAt(whole(value("aux",a)+value("auxexpand",x),0,4),"aux",a,x,"aux request source count <=4");
  const curve=Array.from({length:8},(_,t)=>{
   const v=id=>value(id,tiers[id]?.[t]??0),shotsPerSecond=v("count")/v("rate");
   const auxPerSecond=(tiers.aux[t]>0?v("aux")+v("auxexpand"):0)/defs.aux.effect.interval;
   const cost=rows.reduce((a,d)=>a+(d.levels.find(x=>x.rank===(tiers[d.id]?.[t]??0)&&x.extra===0)?.permanentCost??0),0);
   return {tier:t,attack:v("attack"),speed:v("speed"),lifetime:v("life"),interval:v("rate"),count:v("count"),mainBallsPerSecond:shotsPerSecond,auxBallsPerSecond:auxPerSecond,nominalMainDps:v("attack")*shotsPerSecond,nominalAuxDps:v("attack")*auxPerSecond*defs.aux.effect.damage_scale,mainBallSecondsUpperEstimate:shotsPerSecond*v("life"),fixturePermanentCost:cost,splitMaxFamily:tiers.split[t]>0?Array.from({length:2+Math.trunc(v("resplit"))},(_,i)=>v("split")**i).reduce((a,b)=>a+b,0):null};
  });
  return {valid:issues.length===0,issues,levels:rows.reduce((a,d)=>a+d.levels.length,0),rows,curve};
 }
 const baseline=inspect([]),old=inspect(previous.top[0].numeric_changes);
 const variants=local.pareto.map(p=>{const changes=[];for(const [id,f] of [["speed",p.speed],["life",p.life],["attack",p.attack]]){for(const field of ["base","growth"]){const before=original[id][field],after=id==="speed"&&field==="growth"?before:before*f;if(after!==before)changes.push({table:"skills",id,field,before,after});}}return {factors:{speed:p.speed,life:p.life,attack:p.attack},changes,audit:inspect(changes)}});
 // A local speed/life multiplier is a proposed parameter conversion, not a replay of gameplay.
 const invalid=inspect([{table:"skills",id:"count",field:"base",before:1,after:2}]);
 if(!baseline.valid||invalid.valid||!invalid.issues.some(x=>x.id==="count")||variants.some(x=>!x.audit.valid))throw Error("static selftest failure");
 return {schema:1,kind:"STATIC_RANK_AUDIT",acceptance:false,baseline,previousBottleneckCandidate:old,localParetoCandidates:variants,selftests:3,limitations:["All scalar rank/bonus combinations and selected runtime bounds, not graph reachability, full world request validation or in-engine tests.","Fixture cost excludes earned coins, refunds and retry economics; no prediction of actual time to afford a tier.","Nominal DPS and lifetime occupancy are algebraic estimates, not realized damage/density. Basic launch count valid does not imply launch acceptance.","Local factor-to-skill patch conversion scales speed base only; other base/growth factors as shown. No product application."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');const read=p=>fs.readFileSync(path.join(root,p),'utf8');const json=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
console.log(JSON.stringify(rankAudit(skills,json('tests/legion_tiers.json'),json('balance_lab/fun/local_physics_result.json'),json('balance_lab/fun/fast_fun_screen_result.json')),null,2));

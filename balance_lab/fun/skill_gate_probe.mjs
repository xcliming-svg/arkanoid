// Source-derived skill rank and request-contract audit with local factorial tests.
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
 return inspect(previous.top[0].numeric_changes);
}
function localLab(catalog){
 const EPS=.01,DT=1/60,clamp=(x,a,b)=>Math.max(a,Math.min(b,x)),dot=(a,b)=>a[0]*b[0]+a[1]*b[1],unit=a=>{let n=Math.hypot(...a);return n?[a[0]/n,a[1]/n]:[0,0]},mul=(a,k)=>[a[0]*k,a[1]*k],add=(a,b)=>[a[0]+b[0],a[1]+b[1]],rot=(v,a)=>[v[0]*Math.cos(a)-v[1]*Math.sin(a),v[0]*Math.sin(a)+v[1]*Math.cos(a)];
 function overlap(p,r,b){const x=p[0]-clamp(p[0],b.x,b.x+b.w),y=p[1]-clamp(p[1],b.y,b.y+b.h);return x*x+y*y<=r*r}
 function sweep(p,v,b,r){
  let n=unit([p[0]-clamp(p[0],b.x,b.x+b.w),p[1]-clamp(p[1],b.y,b.y+b.h)]),best=Infinity,normal=[0,0];
  if(overlap(p,r,b)){if(!dot(n,n))n=mul(unit(v),-1);if(dot(v,n)<0)return {t:0,n}}
  const lo=[b.x,b.y],hi=[b.x+b.w,b.y+b.h];
  for(let i=0;i<2;i++){if(Math.abs(v[i])<=1e-7)continue;const side=v[i]>0?-1:1,t=((side<0?lo[i]:hi[i])+side*r-p[i])/v[i],j=1-i,z=p[j]+v[j]*t;if(t>=0&&t<=1&&t<best&&z>=lo[j]&&z<=hi[j]){best=t;normal=[0,0];normal[i]=side}}
  for(const x of [lo[0],hi[0]])for(const y of [lo[1],hi[1]]){const off=[p[0]-x,p[1]-y],a=dot(v,v),b0=dot(off,v),c=dot(off,off)-r*r,d=b0*b0-a*c;if(a<=1e-7||d<0)continue;const t=c<=0?0:(-b0-Math.sqrt(d))/a;if(t>=0&&t<=1&&t<best){const nn=unit(add(off,mul(v,t)));if(dot(v,nn)<0){best=t;normal=nn}}}
  return {t:best,n:normal};
 }
 function simulate(scene,req){
  const {W,H}=scene,targets=scene.targets.map((x,i)=>({...x,id:i,hp:x.hp})),roots=new Set(),reflected=new Set(),productive=new Set(),hits=new Set(),visited=new Set(),bins=new Set();
  let seq=0,totalDamage=0,afterBounceDamage=0,contacts=0,enemyBounces=0,wallBounces=0,shieldBounces=0,spawned=0,ended=0,exits=0,activeSeconds=0,effectiveSeconds=0,maxGeneration=0,events=0,firstHit=null,firstReflection=null,children=0,peak=0;
  const active=[],pending=[];
  function create(p,v,r,damage,life,kind,generation,root,hasBounce,pierce,effect){
   const id=++seq;root=root??id;roots.add(root);spawned++;maxGeneration=Math.max(maxGeneration,generation);
   return {id,root,p,v,r,damage,life,kind,generation,hasBounce,pierce,effect,split:false,contact:new Set(),dead:false,worked:false,age:0};
  }
  const origin=req.origin??[W/2,H-32],rad=req.radius??5;
  for(let i=0;i<(req.count??1);i++){const v=rot(req.velocity,(i-((req.count??1)-1)/2)*.10);active.push(create(origin.slice(),v,rad,req.damage,req.life,req.kind??"basic",0,null,false,req.pierce??0,req.effect??{}))}
  function effect(b){
   let count=0,kind=b.kind,r=b.r,life=0,damage=0,pierce=0;
   if(b.kind==="split"&&!b.split&&b.generation<b.effect.maximum_generation){b.split=true;count=b.effect.child_count;life=Math.min(b.life,b.effect.lifetime_cap);damage=b.damage*b.effect.damage_scale}
   else if(b.kind==="frag"){count=b.effect.fragment_count;kind="fragment";r=b.effect.diameter/2;life=b.effect.lifetime;damage=b.damage*b.effect.damage_scale;pierce=b.effect.pierce??0}
   if(!(life>0))return;
   for(let i=0;i<count;i++){const v=rot(b.v,2*Math.PI*i/count),p=add(b.p,mul(unit(v),EPS)).map((x,j)=>clamp(x,r,(j?H:W)-r));pending.push(create(p,v,r,damage,life,kind,b.generation+1,b.root,b.hasBounce,pierce,b.effect));children++}
  }
  function damage(b,t){const d=Math.min(t.hp,b.damage);if(d<=0)return;t.hp-=d;totalDamage+=d;if(b.hasBounce)afterBounceDamage+=d;if(reflected.has(b.id))productive.add(b.id);b.worked=true;hits.add(b.root+"/"+t.id);contacts++;if(firstHit===null)firstHit={id:b.id,afterBounce:b.hasBounce};}
  function reflect(b,n,kind,corner){
   reflected.add(b.id);b.hasBounce=true;if(firstReflection===null)firstReflection=kind;
   if(kind==="enemy")enemyBounces++;else if(kind==="shield")shieldBounces++;else wallBounces++;
   bins.add(Math.floor((Math.atan2(b.v[1],b.v[0])+Math.PI)/(.25*Math.PI))+"/"+Math.floor(clamp(b.p[0]/W,0,.999)*8));
   b.v=corner?mul(b.v,-1):add(b.v,mul(n,-2*dot(b.v,n)));b.p=add(b.p,mul(n,EPS));
  }
  function move(b,duration){
   let remaining=duration,guard=0;
   while(remaining>1e-6&&!b.dead){
    if(++guard>128||++events>1000000)throw Error("event budget exceeded");
    for(const id of b.contact)if(targets[id].hp<=0||!overlap(b.p,b.r+EPS,targets[id]))b.contact.delete(id);
    const v=mul(b.v,remaining);let hit={t:Infinity,n:[0,0],kind:"none",corner:false};
    function boundary(t,n,kind){
     if(t<0||t>1)return;
     if(["wall","shield","exit"].includes(hit.kind)&&Math.abs(t-hit.t)<=1e-6&&dot(hit.n,n)===0){hit={t:Math.min(t,hit.t),n:add(hit.n,n),kind:kind==="exit"||hit.kind==="exit"?"exit":kind==="shield"||hit.kind==="shield"?"shield":"wall",corner:true};return}
     if(t<hit.t)hit={t,n,kind,corner:false}
    }
    if(v[0]<0)boundary((b.r-b.p[0])/v[0],[1,0],"wall");else if(v[0]>0)boundary((W-b.r-b.p[0])/v[0],[-1,0],"wall");
    if(v[1]<0)boundary((b.r-b.p[1])/v[1],[0,1],"wall");else if(v[1]>0){const t=Math.max(0,(H-b.r-b.p[1])/v[1]),x=b.p[0]+v[0]*t;boundary(t,[0,-1],scene.shield&&x>=scene.shield[0]&&x<=scene.shield[1]?"shield":"exit")}
    const minX=Math.min(b.p[0],b.p[0]+v[0])-b.r,maxX=Math.max(b.p[0],b.p[0]+v[0])+b.r,minY=Math.min(b.p[1],b.p[1]+v[1])-b.r,maxY=Math.max(b.p[1],b.p[1]+v[1])+b.r;
    for(const t of targets){if(t.hp<=0||b.contact.has(t.id)||t.x>maxX||t.x+t.w<minX||t.y>maxY||t.y+t.h<minY)continue;const z=sweep(b.p,v,t,b.r);if(z.t<hit.t)hit={...z,kind:"enemy",target:t,corner:false}}
    for(const w of scene.walls??[]){const z=sweep(b.p,v,w,b.r);if(z.t<hit.t)hit={...z,kind:"wall",corner:false}}
    if(!Number.isFinite(hit.t)){b.p=add(b.p,v);b.age+=remaining;break}
    b.p=add(b.p,mul(v,hit.t));const consumed=remaining*hit.t;b.age+=consumed;remaining-=consumed;
    visited.add(Math.floor(clamp(b.p[0]/W,0,.999)*8)+"/"+Math.floor(clamp(b.p[1]/H,0,.999)*8));
    if(hit.kind==="exit"){b.dead=true;exits++;break}
    if(hit.kind==="enemy"){b.contact.add(hit.target.id);damage(b,hit.target);effect(b);if(b.pierce>0){b.pierce--;b.p=add(b.p,mul(unit(b.v),EPS))}else reflect(b,hit.n,"enemy",false)}
    else {effect(b);reflect(b,hit.n,hit.kind,hit.corner)}
    const dt=Math.min(remaining,1e-6);remaining-=dt;b.age+=dt;
   }
  }
  let ticks=0;
  while(active.length){
   if(++ticks>3600||spawned>2000)throw Error("fixture limit exceeded");
   peak=Math.max(peak,active.length);
   for(const b of active){const d=Math.min(DT,Math.max(0,b.life));b.life-=d;if(d>0)move(b,d);if(b.life<=1e-12)b.dead=true}
   const keep=[];for(const b of active){if(b.dead){ended++;activeSeconds+=b.age;if(b.worked)effectiveSeconds+=b.age}else keep.push(b)}
   active.length=0;active.push(...keep,...pending);pending.length=0;
  }
  if(spawned!==ended||afterBounceDamage>totalDamage+1e-8||productive.size>reflected.size||effectiveSeconds>activeSeconds+1e-8)throw Error("accounting");
  return {spawned,ended,children,maxGeneration,exits,contacts,damage:totalDamage,reflectedDamage:afterBounceDamage,reflectedBalls:reflected.size,productiveBalls:productive.size,uniqueTargets:hits.size,roots:roots.size,activeSeconds,effectiveSeconds,peak,enemyBounces,wallBounces,shieldBounces,firstHit,firstReflection,contactCells:visited.size,pathBins:bins.size,ticks};
 }
 let tests=0;function check(x,label){if(!x)throw Error("selftest "+label);tests++}
 const near=(x,y)=>Math.abs(x-y)<1e-8;
 const s=sweep([10,100],[200,0],{x:100,y:90,w:32,h:32},5);check(near(s.t,.425)&&s.n[0]===-1&&s.n[1]===0,"source edge fixture");
 check(!overlap([94,84],5,{x:100,y:90,w:32,h:32}),"circle vs AABB corner");
 const scene={W:1024,H:480,targets:[]},frag={kind:"frag",radius:5,damage:10,life:DT,velocity:[-120,-120],origin:[6,6],effect:{fragment_count:4,diameter:6,lifetime:1,damage_scale:.3}};
 let z=simulate(scene,frag);check(z.children===4&&z.wallBounces>=1&&z.maxGeneration===1,"source corner one fragment event");
 z=simulate(scene,{...frag,origin:[6,474],velocity:[-120,120]});check(z.children===0&&z.exits===1&&z.wallBounces===0,"source bottom corner exit");
 z=simulate({...scene,shield:[400,624]},{radius:5,damage:10,life:.03,origin:[512,474],velocity:[0,120]});check(z.shieldBounces===1&&z.exits===0,"shield return");
 const one={W:300,H:300,targets:[{x:130,y:100,w:40,h:40,hp:100}]};
 z=simulate(one,{radius:5,damage:10,life:1,origin:[150,268],velocity:[0,-360]});check(z.contacts===1&&z.damage===10&&z.reflectedDamage===0&&z.enemyBounces===1,"direct hit before bounce");
 z=simulate(one,{radius:5,damage:10,life:.8,origin:[150,268],velocity:[0,-360],pierce:1});check(z.contacts===1&&z.enemyBounces===0,"pierce no duplicate");
 z=simulate({...one,targets:[]},{kind:"split",radius:8,damage:10,life:2,origin:[10,10],velocity:[-360,-360],effect:{child_count:2,maximum_generation:2,lifetime_cap:1,damage_scale:.64}});check(z.spawned<=7&&z.maxGeneration<=2&&z.ended===z.spawned,"split bounded tree");
 const defs=Object.fromEntries(catalog.skills.map(x=>[x.id,x])),tiers=catalog.tiers;
 function value(id,t){const d=defs[id],r=tiers[id]?.[t]??0;if(d.type==="A"&&!r)return 0;if(id==="rate")return d.base/(1+d.growth*r);if(id==="speed")return d.base*(1+d.growth*r);return d.base+d.growth*(d.type==="A"?r-1:r)}
 const fixtures=[];
 for(const [i,f] of catalog.fields.entries())for(const density of ["sparse","staggered","dense"]){
  const targets=[],n=density==="sparse"?6:density==="staggered"?12:24,cols=density==="sparse"?6:8,rows=Math.ceil(n/cols),size=32+16*i;
  for(let j=0;j<n;j++){const col=j%cols,row=Math.floor(j/cols),x=(col+.5+(row%2?.2:0))*f.W/cols-size/2,y=f.H*(.18+.16*row)+((j*17)%31);targets.push({x:clamp(x,0,f.W-size),y,w:size,h:size,hp:30*(i+1)})}
  fixtures.push({season:f.season,W:f.W,H:f.H,targets,density,tier:[0,2,4,7][i]});
 }

 return {simulate,fixtures,value,selftests:tests};
}
function skillGate(skills,tiers,fields,draft,rankAudit,localLab){
 const defs=Object.fromEntries(draft.skills.map(s=>[s.id,s])),orig=Object.fromEntries(skills.map(s=>[s.id,s])),audit=rankAudit(skills,tiers,null,{top:[{numeric_changes:draft.numeric_changes}]}),issues=[];
 const val=(id,r,t=0)=>{const d=defs[id];return d.type==="A"&&r===0?0:id==="rate"?d.base/(1+d.growth*r):id==="speed"?d.base*(1+d.growth*r):d.base+d.growth*(d.type==="A"?r+t-1:r)};
 const check=(b,id,r,t,rule)=>{if(!b)issues.push({id,rank:r,extra:t,rule})},whole=(x,a,b)=>Number.isInteger(x)&&x>=a&&x<=b,pos=x=>Number.isFinite(x)&&x>0;
 const allPos=(obj,keys)=>keys.every(k=>pos(obj[k]));
 const request=(id,r,t,dependencies)=>{const d=defs[id],v=k=>val(k,k===id?r:dependencies[k]??0,k===id?t:0),scalar=v(id),effect=JSON.parse(JSON.stringify(d.effect));if(effect.value_key)effect[effect.value_key]=scalar;
 for(const k of Object.keys(effect))if(k.endsWith("_from"))effect[k.slice(0,-5)]=v(effect[k]);
 if("slow_base" in effect)effect.slow=Math.min(effect.slow_cap,effect.slow_base+effect.slow);
 const coefficient="damage_from" in effect?effect.damage:(effect.direct_scale??1);
 const q={id,kind:effect.kind==="defense"?"defense":"ball",value:scalar,damage:v("attack")*coefficient,base_damage:v("attack"),diameter:id==="size"?scalar:16,speed:v("speed")*(effect.speed_scale??1),lifetime:v("life"),pierce:id==="pierce"?Math.trunc(scalar):0,count:1,effect};
 if("multiplier" in effect)effect.effective_tick_scale=(effect.burn_scale??effect.damage_scale??1)*effect.multiplier;
 if(id==="split")effect.maximum_generation=1+Math.trunc(effect.additional_generations);
 if(id==="shield"){effect.reflection_half_ratio=effect.reflection;effect.reflection_full_ratio=2*effect.reflection}
 return q};
 function valid(q){const e=q.effect,id=q.id;
 if(q.kind==="defense"){if(!pos(q.value))return false;if(id==="shield")return pos(e.duration)&&Number.isFinite(e.reflection_half_ratio)&&e.reflection_half_ratio>=0&&e.reflection_half_ratio<=.4+1e-12;if(id==="wallUnlock")return q.value<=1&&allPos(e,["duration","growth_time"]);return ["frontstop","blockade"].includes(id)}
 if(!allPos(q,["damage","base_damage","diameter","speed","lifetime"])||!whole(q.pierce,0,7))return false;
 switch(id){case "crit":case "size":case "pierce":return true;case "knock":return pos(e.distance);case "fire":return allPos(e,["duration","tick","effective_tick_scale"]);case "ice":return allPos(e,["duration","slow"])&&e.slow<=.8;
 case "frag":case "firefrag":return allPos(e,["diameter","lifetime","damage_scale"])&&whole(e.fragment_count,1,8)&&(id==="frag"?whole(e.pierce??0,0,3):allPos(e,["burn_duration","burn_tick","effective_tick_scale"]));case "split":return allPos(e,["damage_scale","lifetime_cap"])&&whole(e.child_count,1,5)&&whole(e.maximum_generation,1,2);
 case "bomb":return allPos(e,["radius","damage_scale"]);case "chainbomb":return allPos(e,["radius","damage_scale","interval"]);case "field":return allPos(e,["radius","duration","tick","effective_tick_scale"]);case "frost":return allPos(e,["radius","duration","tick","refresh_duration","slow"])&&e.slow<=.7;case "icicle":return allPos(e,["diameter","lifetime","damage_scale","speed"])&&whole(e.icicle_count,1,10)&&whole(e.pierce,0,1);default:return false}}
 const rows=[],maxRanks=Object.fromEntries(draft.skills.map(s=>[s.id,s.max])),minRanks=Object.fromEntries(draft.skills.map(s=>[s.id,0]));let requests=0;
 for(const a of audit.rows){const d=defs[a.id],old=orig[a.id];for(const k of ["type","req","owners","stage","max","extra","targets"])check(JSON.stringify(d[k])===JSON.stringify(old[k]),d.id,0,0,"fixed "+k);
 const levels=a.levels.map(l=>{const {rank:r,extra:t}=l,prev=r===0?null:t>0?val(d.id,r,t-1):val(d.id,r-1),effectCases=[];
 if(d.type==="A"&&r>0)for(const [label,dependencies] of [["minimum_dependency_values",minRanks],["maximum_dependency_values",maxRanks]]){const q=request(d.id,r,t,dependencies);requests++;check(valid(q),d.id,r,t,"request "+label);effectCases.push({label,request:q})}
 return {...l,previousScalar:prev,scalarDelta:prev===null?null:l.value-prev,effectCases};});rows.push({...a,oldDefinition:old,candidateDefinition:d,levels});}
 const lab=localLab({skills:draft.skills,tiers,fields});
 const experiments=[];
 // Orthogonal 2x2 tests on the fixed static collision fixture, with legal
 // owned skill rank and dependency combinations. Damage is observed, not formula alone.
 for(const kind of ["split","frag"]){
  const samples=[];const scene=lab.fixtures.find(s=>s.tier===7&&s.density==="staggered"),v=lab.value("speed",7),damage=lab.value("attack",7),life=lab.value("life",7),d=defs[kind];
  for(const highRank of [false,true])for(const highDep of [false,true]){
   const r=highRank?d.max:1,dep=highDep?(kind==="split"?1:defs.fragp.max):0,scalar=val(kind,r,0),effect=kind==="split"?{child_count:scalar,maximum_generation:1+dep,lifetime_cap:d.effect.lifetime_cap,damage_scale:d.effect.damage_scale}:{fragment_count:scalar,pierce:dep,diameter:d.effect.diameter,lifetime:d.effect.lifetime,damage_scale:d.effect.damage_scale};
   const shots=[-45,-25,0,25,45].map(angle=>{const a=angle*Math.PI/180;return lab.simulate(scene,{velocity:[Math.sin(a)*v,-Math.cos(a)*v],damage,life,radius:8,kind,effect})});
   const mean=k=>shots.reduce((s,x)=>s+x[k],0)/shots.length;
   samples.push({highRank,highDependency:highDep,rank:r,dependencyRank:dep,meanDamage:mean("damage"),meanChildren:mean("children"),meanEffectiveBallSeconds:mean("effectiveSeconds"),maxGeneration:Math.max(...shots.map(x=>x.maxGeneration)),allFamiliesAccounted:shots.every(x=>x.spawned===x.ended)});
  }
  const interaction=samples[3].meanDamage-samples[2].meanDamage-samples[1].meanDamage+samples[0].meanDamage;
  experiments.push({kind,dependency:kind==="split"?"resplit":"fragp",samples,damageInteraction:interaction,pass:samples.every(x=>x.allFamiliesAccounted&&Number.isFinite(x.meanDamage))});
 }
 const scalarLevels=rows.reduce((n,r)=>n+r.levels.length,0);return {schema:1,gate:"F02",scope:"STATIC_SKILL_EFFECT_CONTRACT_AND_LOCAL_FACTORIAL",candidate:draft.candidate,skillCount:rows.length,scalarLevels,activeRequestCases:requests,sourceFixtureChecks:lab.selftests,scalarIssues:audit.issues,requestIssues:issues,skillRows:rows,synergyExperiments:experiments,pass:rows.length===39&&scalarLevels===329&&audit.valid&&issues.length===0&&experiments.every(x=>x.pass),limitations:["Endpoint dependency sweeps and every scalar level, not all cross-product rank combinations or actual Godot acceptance. Minimum dependency values are conservative input bounds, not asserted reachable builds.","Local 2x2 split/resplit and frag/fragp tests are controlled fixtures, not exhaustive skill-pair or live combat synergy. Negative/zero interaction is reported, not assumed benefit.","Economy and player difficulty acceptance remain F07/F08; this gate does not certify all gameplay effects."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');const read=p=>fs.readFileSync(path.join(root,p),'utf8');const json=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));
const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
const tiers=json('tests/legion_tiers.json'),draft=json('balance_lab/fun/integrated_draft_v2.json');const fields=["spring","summer","autumn","winter"].map(season=>{const f=read('data/battlefields/'+season+'.tres');return {season,W:+f.match(/world_size\s*=\s*Vector2i\((\d+),/)[1],H:+f.match(/wall_top\s*=\s*(\d+)/)[1]}});const result=skillGate(skills,tiers,fields,draft,rankAudit,localLab);console.log(JSON.stringify(result,null,2));

// Exploration only; reuses prior ballistic fixture implementation.
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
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
  const active=[],pending=[],lives=[],bounceBins=new Map(),pathCells=new Set(),contactTimes=[],stream=Array.isArray(req.launches),horizon=stream?Math.ceil(req.duration*60):0;let ticks=0,launchCursor=0,replenished=0,requests=0,accepted=0;const initialTargetCount=targets.length,replacement=[];const population=[],kindStats={};
  function create(p,v,r,damage,life,kind,generation,root,hasBounce,pierce,effect){
   const id=++seq;root=root??id;roots.add(root);spawned++;kindStats[kind]=(kindStats[kind]??0)+1;maxGeneration=Math.max(maxGeneration,generation);
   return {id,root,p,v,r,damage,life,kind,generation,hasBounce,pierce,effect,split:false,contact:new Set(),dead:false,worked:false,age:0,born:ticks};
  }
  const origin=req.origin??[W/2,H-32],rad=req.radius??5;
  if(!stream)for(let i=0;i<(req.count??1);i++){const v=rot(req.velocity,(i-((req.count??1)-1)/2)*.10);active.push(create(origin.slice(),v,rad,req.damage,req.life,req.kind??"basic",0,null,false,req.pierce??0,req.effect??{}))}
  function effect(b,causedByBounce=false){
   let count=0,kind=b.kind,r=b.r,life=0,damage=0,pierce=0;
   if(b.kind==="split"&&!b.split&&b.generation<b.effect.maximum_generation){b.split=true;count=b.effect.child_count;life=Math.min(b.life,b.effect.lifetime_cap);damage=b.damage*b.effect.damage_scale}
   else if(b.kind==="frag"||b.kind==="firefrag"){count=b.effect.fragment_count;kind=b.kind==="firefrag"?"fire_child":"fragment";r=b.effect.diameter/2;life=b.effect.lifetime;damage=b.damage*b.effect.damage_scale;pierce=b.effect.pierce??0}
   else if(b.kind==="icicle"){count=b.effect.icicle_count;kind="icicle_child";r=b.effect.diameter/2;life=b.effect.lifetime;damage=b.damage*b.effect.damage_scale;pierce=b.effect.pierce??0}
   if(!(life>0))return;
   for(let i=0;i<count;i++){const icicle=kind==="icicle_child",v=icicle?[0,b.effect.speed]:rot(b.v,2*Math.PI*i/count),origin=icicle?add(b.p,[(i-(count-1)*.5)*14,-96]):b.p,p=add(origin,mul(unit(v),EPS)).map((x,j)=>clamp(x,r,(j?H:W)-r));pending.push(create(p,v,r,damage,life,kind,b.generation+1,b.root,b.hasBounce||causedByBounce,pierce,b.effect));children++}
  }
  function damage(b,t){const d=Math.min(t.hp,b.damage);if(d<=0)return;t.hp-=d;totalDamage+=d;if(b.hasBounce)afterBounceDamage+=d;if(reflected.has(b.id))productive.add(b.id);b.worked=true;hits.add(b.root+"/"+t.id);contacts++;contactTimes.push(ticks);if(t.hp<=0&&stream&&req.replenish)replacement.push({due:ticks+60,template:{x:t.x,y:t.y,w:t.w,h:t.h,hp:t.maxHp??scene.targets[t.id%initialTargetCount].hp}});if(firstHit===null)firstHit={id:b.id,afterBounce:b.hasBounce};}
  function reflect(b,n,kind,corner){
   reflected.add(b.id);b.hasBounce=true;if(firstReflection===null)firstReflection=kind;
   if(kind==="enemy")enemyBounces++;else if(kind==="shield")shieldBounces++;else wallBounces++;
   const bin=Math.floor((Math.atan2(b.v[1],b.v[0])+Math.PI)/(.25*Math.PI))+"/"+Math.floor(clamp(b.p[0]/W,0,.999)*8);bins.add(bin);bounceBins.set(bin,(bounceBins.get(bin)??0)+1);
   b.v=corner?mul(b.v,-1):add(b.v,mul(n,-2*dot(b.v,n)));b.p=add(b.p,mul(n,EPS));
  }
  function move(b,duration){
   if(stream)pathCells.add(Math.floor(clamp(b.p[0]/W,0,.999)*8)+"/"+Math.floor(clamp(b.p[1]/H,0,.999)*8));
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
    if(v[1]<0)boundary((b.r-b.p[1])/v[1],[0,1],"wall");else if(v[1]>0){const t=Math.max(0,(H-b.r-b.p[1])/v[1]),x=b.p[0]+v[0]*t;boundary(t,[0,-1],scene.shield&&(!stream||!req.shieldCycle||ticks/60%req.shieldCycle.cd<req.shieldCycle.duration)&&x>=scene.shield[0]&&x<=scene.shield[1]?"shield":"exit")}
    const minX=Math.min(b.p[0],b.p[0]+v[0])-b.r,maxX=Math.max(b.p[0],b.p[0]+v[0])+b.r,minY=Math.min(b.p[1],b.p[1]+v[1])-b.r,maxY=Math.max(b.p[1],b.p[1]+v[1])+b.r;
    for(const t of targets){if(t.hp<=0||b.contact.has(t.id)||t.x>maxX||t.x+t.w<minX||t.y>maxY||t.y+t.h<minY)continue;const z=sweep(b.p,v,t,b.r);if(z.t<hit.t)hit={...z,kind:"enemy",target:t,corner:false}}
    for(const w of scene.walls??[]){const z=sweep(b.p,v,w,b.r);if(z.t<hit.t)hit={...z,kind:"wall",corner:false}}
    if(!Number.isFinite(hit.t)){b.p=add(b.p,v);b.age+=remaining;break}
    b.p=add(b.p,mul(v,hit.t));const consumed=remaining*hit.t;b.age+=consumed;remaining-=consumed;
    visited.add(Math.floor(clamp(b.p[0]/W,0,.999)*8)+"/"+Math.floor(clamp(b.p[1]/H,0,.999)*8));
    if(hit.kind==="exit"){b.dead=true;exits++;break}
    if(hit.kind==="enemy"){b.contact.add(hit.target.id);damage(b,hit.target);effect(b,b.pierce<=0);if(b.pierce>0){b.pierce--;b.p=add(b.p,mul(unit(b.v),EPS))}else reflect(b,hit.n,"enemy",false)}
    else {effect(b,true);reflect(b,hit.n,hit.kind,hit.corner)}
    const dt=Math.min(remaining,1e-6);remaining-=dt;b.age+=dt;
   }
  }
  while(stream?ticks<horizon:active.length){
   if(++ticks>3600||spawned>10000)throw Error("fixture limit exceeded");
   if(stream){while(replacement.length&&replacement[0].due<=ticks){const {template}=replacement.shift();targets.push({...template,id:targets.length,maxHp:template.hp});replenished++}
   while(launchCursor<req.launches.length&&req.launches[launchCursor].tick<=ticks){const q=req.launches[launchCursor++];requests++;const p=q.origin??origin,r=q.radius??5;if(targets.some(t=>t.hp>0&&overlap(p,r,t)))continue;accepted++;const live=targets.filter(t=>t.hp>0);const v=req.aim(q,live,scene);for(let i=0;i<(q.count??1);i++)active.push(create(p.slice(),rot(v,(i-((q.count??1)-1)/2)*.10),r,q.damage,q.life,q.kind??"basic",0,null,false,q.pierce??0,q.effect??{}))}}
   peak=Math.max(peak,active.length);if(stream)population.push(targets.filter(t=>t.hp>0).reduce((n,t)=>n+t.w*t.h,0)/(W*H));
   for(const b of active){const d=Math.min(DT,Math.max(0,b.life));b.life-=d;if(d>0)move(b,d);if(b.life<=1e-12)b.dead=true}
   const keep=[];for(const b of active){if(b.dead){ended++;activeSeconds+=b.age;if(b.worked){effectiveSeconds+=b.age;lives.push([b.born,ticks+1])}}else keep.push(b)}
   active.length=0;active.push(...keep,...pending);pending.length=0;
  }
  if(stream){for(const b of active){ended++;activeSeconds+=b.age;if(b.worked){effectiveSeconds+=b.age;lives.push([b.born,ticks+1])}}}
  if(spawned!==ended||afterBounceDamage>totalDamage+1e-8||productive.size>reflected.size||effectiveSeconds>activeSeconds+1e-8)throw Error("accounting");
  const diff=Array(ticks+3).fill(0);for(const [a,b] of lives){diff[Math.max(0,a)]++;diff[Math.min(ticks+1,b)]--}let n=0;const density=Array.from({length:ticks},(_,i)=>(n+=diff[i+1]));const totalBounces=[...bounceBins.values()].reduce((a,b)=>a+b,0),entropy=totalBounces>0?-[...bounceBins.values()].reduce((a,b)=>{const p=b/totalBounces;return a+p*Math.log(p)},0)/Math.log(64):null;
  return {stream:stream?{requests,accepted,replenished,density,contactTimes,population,kindStats,pathCoverage:pathCells.size/64,reflectionPathEntropy:entropy}:null,spawned,ended,children,maxGeneration,exits,contacts,damage:totalDamage,reflectedDamage:afterBounceDamage,reflectedBalls:reflected.size,productiveBalls:productive.size,uniqueTargets:hits.size,roots:roots.size,activeSeconds,effectiveSeconds,peak,enemyBounces,wallBounces,shieldBounces,firstHit,firstReflection,contactCells:visited.size,pathBins:bins.size,ticks};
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
 z=simulate({...one,targets:[]},{kind:"icicle",radius:8,damage:10,life:.1,origin:[150,9],velocity:[0,-360],effect:{icicle_count:3,diameter:8,lifetime:1.15,damage_scale:2.4,speed:510,pierce:1}});check(z.children===3&&z.maxGeneration===1&&z.spawned===z.ended,"icicle creates bounded downward children");
 z=simulate(scene,{...frag,kind:"firefrag"});check(z.children===4&&z.maxGeneration===1&&z.spawned===z.ended,"firefrag children nonrecursive");
 const defs=Object.fromEntries(catalog.skills.map(x=>[x.id,x])),tiers=catalog.tiers;
 function value(id,t){const d=defs[id],r=tiers[id]?.[t]??0;if(d.type==="A"&&!r)return 0;if(id==="rate")return d.base/(1+d.growth*r);if(id==="speed")return d.base*(1+d.growth*r);return d.base+d.growth*(d.type==="A"?r-1:r)}
 const fixtures=[];
 for(const [i,f] of catalog.fields.entries())for(const density of ["sparse","staggered","dense"]){
  const targets=[],n=density==="sparse"?6:density==="staggered"?12:24,cols=density==="sparse"?6:8,rows=Math.ceil(n/cols),size=32+16*i;
  for(let j=0;j<n;j++){const col=j%cols,row=Math.floor(j/cols),x=(col+.5+(row%2?.2:0))*f.W/cols-size/2,y=f.H*(.18+.16*row)+((j*17)%31);targets.push({x:clamp(x,0,f.W-size),y,w:size,h:size,hp:30*(i+1)})}
  fixtures.push({season:f.season,W:f.W,H:f.H,targets,density,tier:[0,2,4,7][i]});
 }

 return {simulate,fixtures,value,selftests:tests,sweep};
}
function evaluateBallistic(draft,design,tiers,fields,makeLab,modeList=["expanded"],layoutList=["sparse","staggered","dense"],policies=["fixed","direct","mirror"]){
 const lab=makeLab({skills:draft.skills,tiers,fields}),defs=Object.fromEntries(draft.skills.map(s=>[s.id,s])),mean=a=>a.reduce((s,x)=>s+x,0)/a.length,seasons=fields.map(f=>f.season);
 const angle=(o,p)=>Math.atan2(p[0]-o[0],Math.max(32,o[1]-p[1])),vel=(a,s)=>[Math.sin(a)*s,-Math.cos(a)*s],center=t=>[t.x+t.w*.5,t.y+t.h*.5];
 function aimPolicy(policy,q,targets,scene){
  const origin=q.origin??[scene.W/2,scene.H-32];if(policy==="fixed"||!targets.length)return vel(0,q.speed);
  const nearby=targets.slice().sort((a,b)=>Math.hypot(center(a)[0]-origin[0],center(a)[1]-origin[1])-Math.hypot(center(b)[0]-origin[0],center(b)[1]-origin[1])||a.id-b.id);
  if(policy==="direct")return vel(angle(origin,center(nearby[0])),q.speed);
  // A deterministic one-side-wall mirror planner. Score only present targets,
  // predict collision before the wall and first hit after it, no future spawns.
  const proposals=[];for(const t of nearby.slice(0,6))for(const wallX of [q.radius,scene.W-q.radius]){
   const p=center(t),mirror=[2*wallX-p[0],p[1]],a=angle(origin,mirror),v=vel(a,q.speed),time=(wallX-origin[0])/v[0];if(!(time>0&&time<q.life))continue;
   const wallPos=[wallX,origin[1]+v[1]*time];if(wallPos[1]<=q.radius||wallPos[1]>=scene.H-q.radius)continue;
   const pre=[v[0]*time,v[1]*time];if(targets.some(t=>lab.sweep(origin,pre,t,q.radius).t<1))continue;
   const remain=q.life-time,post=[-v[0]*remain,v[1]*remain],first=targets.map(t=>({id:t.id,time:lab.sweep(wallPos,post,t,q.radius).t})).sort((a,b)=>a.time-b.time)[0];
   if(first&&Number.isFinite(first.time))proposals.push({a,eta:time+first.time*remain});
  }
  proposals.sort((a,b)=>a.eta-b.eta||a.a-b.a);return proposals.length?vel(proposals[0].a,q.speed):vel(angle(origin,center(nearby[0])),q.speed);
 }
 function equipped(tier,mode){const owned=Object.values(defs).filter(d=>d.type==="A"&&tiers[d.id]?.[tier]>0).map(d=>d.id),cap=[0,0,5,8,11,14].filter(n=>owned.length>=n).length;if(mode==="restricted")return ["frag","split","pierce","shield"].filter(id=>owned.includes(id));const order=tier===0?["crit","size"]:tier<=2?["frag","size","fire","crit","shield","ice","bomb"]:tier<=4?["split","frag","pierce","firefrag","size","crit","shield"]:["split","frag","firefrag","icicle","pierce","shield","size","crit"];return order.filter(id=>owned.includes(id)).slice(0,cap)}
 function launches(scene,mode,seconds){const tier=scene.tier,v=id=>lab.value(id,tier),out=[];function add(at,q){out.push({tick:Math.max(1,Math.round(at*60)),...q})}
 const base={speed:v("speed"),life:v("life"),damage:v("attack"),radius:5,kind:"basic"};
 for(let t=v("rate");t<seconds;t+=v("rate"))add(t,{...base,count:v("count")});
 if(tiers.aux[tier]>0){const count=v("aux")+v("auxexpand");for(let t=defs.aux.effect.interval;t<seconds;t+=defs.aux.effect.interval)for(let i=0;i<count;i++)add(t,{...base,damage:base.damage*defs.aux.effect.damage_scale,origin:[scene.W/2+(i%2===0?-1:1)*(80+48*Math.floor(i/2)),scene.H-32],count:1})}
 for(const id of equipped(tier,mode)){if(id==="shield")continue;const d=defs[id],effect=id==="frag"||id==="firefrag"?{fragment_count:v(id),pierce:id==="frag"?v("fragp"):0,diameter:d.effect.diameter,lifetime:d.effect.lifetime,damage_scale:d.effect.damage_scale}:id==="split"?{child_count:v(id),maximum_generation:1+v("resplit"),lifetime_cap:d.effect.lifetime_cap,damage_scale:d.effect.damage_scale}:id==="icicle"?{...d.effect,icicle_count:v(id)}:{};
 const coefficient=id==="crit"?v("critd"):d.effect.direct_scale??1,cd=id==="crit"?v(id):d.cd;if(!(cd>0))throw Error("invalid cooldown");
 for(let t=.2;t<seconds;t+=cd)add(t,{...base,kind:id,radius:id==="size"?v(id)/2:8,count:1,damage:base.damage*coefficient,speed:base.speed*(id==="pierce"?d.effect.speed_scale:1),pierce:id==="pierce"?v(id):0,effect})}
 return out.sort((a,b)=>a.tick-b.tick);
 }
 const observations=[],duration=24,warmup=6;
 for(const original of lab.fixtures.filter(s=>layoutList.includes(s.density))){
  const season=original.season,tier=original.tier,half=lab.value("wideShield",tier),scene={...original,shield:half>0?[original.W*(.5-half),original.W*(.5+half)]:null};
  for(const mode of modeList)for(const policy of policies){
   const q={duration,launches:launches(scene,mode,duration),replenish:true,aim:(q,targets,s)=>aimPolicy(policy,q,targets,s),shieldCycle:equipped(tier,mode).includes("shield")?{cd:defs.shield.cd,duration:defs.shield.effect.duration}:null};
   const s=equipped(tier,mode).includes("shield")?scene:{...scene,shield:null},r=lab.simulate(s,q),series=r.stream.density.slice(warmup*60),area=s.W*s.H/1e6;
   const density=mean(series)/area,contactRate=r.stream.contactTimes.filter(t=>t>=warmup*60).length/(duration-warmup);
   observations.push({season,layout:s.density,tier,mode,policy,duration,warmup,damage:r.damage,contacts:r.contacts,roots:r.roots,reflectedDamage:r.reflectedDamage,reflectedBalls:r.reflectedBalls,productiveBalls:r.productiveBalls,uniqueTargets:r.uniqueTargets,spawned:r.spawned,peak:r.peak,requests:r.stream.requests,accepted:r.stream.accepted,replenished:r.stream.replenished,contactRate,meanDensity:density,pathCoverage:r.stream.pathCoverage,reflectionPathEntropy:r.stream.reflectionPathEntropy,equipped:equipped(tier,mode),kindStats:r.stream.kindStats,enemyOccupancy:mean(r.stream.population.slice(warmup*60)),densitySeriesPerMillion:series.map(x=>x/area)});
  }
 }
 const seasonalByMode=Object.fromEntries(modeList.map(mode=>[mode,seasons.map((season,i)=>{
  const rows=observations.filter(r=>r.season===season),mix=rows.filter(r=>r.mode===mode&&r.policy==="direct"),reflect=rows.filter(r=>r.mode===mode&&r.policy==="mirror"),fixed=rows.filter(r=>r.mode===mode&&r.policy==="fixed"),sum=(a,k)=>a.reduce((n,r)=>n+r[k],0);
  const refShare=sum(mix,"reflectedDamage")/Math.max(1e-9,sum(mix,"damage")),productive=sum(mix,"productiveBalls")/Math.max(1,sum(mix,"reflectedBalls")),targets=sum(mix,"uniqueTargets")/Math.max(1,sum(mix,"roots"));
  return {season,reflectedDamageShare:refShare,productiveReflectionRate:productive,uniqueTargetsPerRoot:targets,activeAimGain:fixed.length?sum(mix,"damage")/Math.max(1e-9,sum(fixed,"damage"))-1:null,reflectionAimGain:reflect.length?sum(reflect,"damage")/Math.max(1e-9,sum(mix,"damage"))-1:null,meanDensity:mean(mix.map(x=>x.meanDensity)),effectiveContactsPerSecond:mean(mix.map(x=>x.contactRate)),spatialCoverage:mean(mix.map(x=>x.pathCoverage)),reflectionPathEntropy:mean(mix.map(x=>x.reflectionPathEntropy??0)),enemyOccupancy:mean(mix.map(x=>x.enemyOccupancy))};
 })]));
 for(const mode of modeList){const seasonal=seasonalByMode[mode],spring=seasonal[0].meanDensity;
 const inBand=(v,b)=>Number.isFinite(v)&&v>=b[0]-1e-9&&v<=b[1]+1e-9;
 for(const [i,r] of seasonal.entries()){
  r.relativeDensity=r.meanDensity/spring;const b=design.hypotheses.relative_effective_density[i];
  const densityRange=[spring*b[0],spring*b[1]];
  const rows=observations.filter(x=>x.season===r.season&&x.mode===mode&&x.policy==="direct");
  r.densityDurationShare=i===0?null:mean(rows.map(x=>x.densitySeriesPerMillion.filter(n=>inBand(n,densityRange)).length/x.densitySeriesPerMillion.length));
  r.targets={reflectedDamageShare:design.hypotheses.reflected_damage_share[i],productiveReflectionRate:design.hypotheses.productive_reflection_rate[i],uniqueTargetsPerRoot:design.hypotheses.unique_targets_per_root[i],relativeDensity:b,densityDurationShare:design.hypotheses.density_duration_share[i],activeAimGain:design.hypotheses.active_aim_gain[i]};
  r.pass=Object.fromEntries(Object.entries(r.targets).map(([k,b])=>{if(!Object.hasOwn(r,k))throw Error("missing metric "+k);return [k,r[k]===null?null:inBand(r[k],b)]}));
 }
 }
 return {schema:1,kind:"SOURCE_EXPANDED_BALLISTIC_STREAM",candidate:draft.candidate,acceptance:false,sourceFixtureChecks:lab.selftests,scenarioRuns:observations.length,seasonalByMode,observations:observations.map(({densitySeriesPerMillion,...x})=>({...x,sampleTicks:densitySeriesPerMillion.length})),limitations:["Stationary replenished targets; not the moving stage roster or actual engine. Expanded mode respects slot capacity and active skill ownership, includes size/crit/frag/split/pierce/firefrag/icicle as equipped. Firefrag periodic burn, other area/timed damage, shield HP depletion and placed walls omitted. Shield only when equipped.","Restricted mode reproduces prior ballistic subset and is not slot-valid in general. Local snapshots do not imply real player behavior; same layouts and 24s warm-up protocol. No numeric stats changed."]};
}

function continuation(draft,design,tiers,fields,orig,old,run){
 const copy=x=>JSON.parse(JSON.stringify(x)),base=Object.fromEntries(orig.map(x=>[x.id,x])), prior=old.best.changes.map(x=>[x.id,x.field,x.after]);
 const candidates=[
 ["v3-control",[]],
 ["prior-best",prior],
 ["split-persistence",[...prior,["split","effect.lifetime_cap",14]]],
 ["split-low-impact",[...prior,["split","effect.lifetime_cap",14],["split","effect.damage_scale",.32]]],
 ["aux-cadence",[...prior,["aux","effect.interval",.625]]],
 ["aux-low-impact",[...prior,["aux","effect.interval",.625],["aux","effect.damage_scale",.55]]],
 ["shield-width",[...prior,["wideShield","growth",.1]]],
 ["combined",[...prior,["split","effect.lifetime_cap",14],["split","effect.damage_scale",.32],["aux","effect.interval",.625],["aux","effect.damage_scale",.55],["wideShield","growth",.1]]]
 ];
 const metricKeys=["reflectedDamageShare","productiveReflectionRate","uniqueTargetsPerRoot","relativeDensity"];
 function config(edits){const d=copy(draft),nodes=Object.fromEntries(d.skills.map(x=>[x.id,x])),last=new Map(edits.map(e=>[e[0]+"/"+e[1],e])),changes=[];for(const [id,field,v] of last.values()){const k=field.split("."),b=k.length===2?base[id][k[0]][k[1]]:base[id][field],obj=k.length===2?nodes[id][k[0]]:nodes[id],key=k.at(-1);if(!Number.isFinite(v)||b<=0||v<b*.25-1e-9||v>b*4+1e-9||field==="cd"&&v<3||id==="wideShield"&&v*nodes[id].max>.5+1e-9)throw Error("guard "+id+"/"+field);if(obj[key]!==v){changes.push({id,field,before:obj[key],after:v,original:b});obj[key]=v;}}return {d,changes};}
 function score(rows){let loss=0,passes=0,n=0;for(const r of rows)for(const k of metricKeys){if(k==="relativeDensity"&&r.season==="spring")continue;const [lo,hi]=r.targets[k],v=r[k];if(!Number.isFinite(v))throw Error("nonfinite "+k);loss+=Math.max(0,(lo-v)/Math.max(.1,lo),(v-hi)/Math.max(.1,hi));passes+=Number(r.pass[k]);n++;}return {loss,passes,n};}
 let total=0;const rows=candidates.map(([id,edits])=>{const c=config(edits),r=run(c.d,design,tiers,fields,["expanded"],["staggered"],["direct"]);total+=r.scenarioRuns;return {id,changes:c.changes,seasonal:r.seasonalByMode.expanded,score:score(r.seasonalByMode.expanded),sourceChecks:r.sourceFixtureChecks};});
 for(const [i,r] of rows[0].seasonal.entries())for(const k of [...metricKeys,"meanDensity"])if(r[k]!==old.rows[0].seasonal[i][k])throw Error("baseline replay "+k);
 for(const [i,r] of rows[1].seasonal.entries())for(const k of [...metricKeys,"meanDensity"])if(r[k]!==old.rows.find(x=>x.id===old.best.id).seasonal[i][k])throw Error("prior replay "+k);
 const best=rows.slice().sort((a,b)=>a.score.loss-b.score.loss||a.changes.length-b.changes.length)[0],c=config(candidates.find(x=>x[0]===best.id)[1]);
 const validate=()=>run(c.d,design,tiers,fields,["expanded"],["sparse","staggered","dense"],["fixed","direct","mirror"]);
 const a=validate(),b=validate();total+=a.scenarioRuns+b.scenarioRuns;
 if(JSON.stringify(a)!==JSON.stringify(b))throw Error("replay mismatch");
 return {schema:1,kind:"BALLISTIC_PERSISTENCE_CADENCE_EXPLORATION",acceptance:false,scenarioRuns:total,baselineReplay:true,priorReplay:true,independentRepeat:true,rows,best:{id:best.id,changes:best.changes,score:best.score,validation:a.seasonalByMode.expanded,validationScore:score(a.seasonalByMode.expanded),observations:a.observations},limitations:["Exploratory 0.25x–4x source bounds, fixed max/graph and 0.5 maximum shield half-width; product candidate allowlist and engine verification not established for new fields.","Same 24s stationary replenished fixtures, no new engine or human observations, no product values promoted. Relative density can change with spring reference; spring absolute target remains unset."]};
}
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..'),read=p=>fs.readFileSync(path.join(root,p),'utf8'),j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const fields=["spring","summer","autumn","winter"].map(season=>{const f=read('data/battlefields/'+season+'.tres');return {season,W:+f.match(/world_size\s*=\s*Vector2i\((\d+),/)[1],H:+f.match(/wall_top\s*=\s*(\d+)/)[1]}});const orig=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));const t=Date.now(),r=continuation(j('balance_lab/fun/integrated_draft_v3_economy.json'),j('balance_lab/fun/design_targets.json'),j('tests/legion_tiers.json'),fields,orig,j('balance_lab/fun/targeted_ballistic_result.json'),(d,g,t,f,m,l,p)=>evaluateBallistic(d,g,t,f,localLab,m,l,p));r.elapsedMs=Date.now()-t;console.log(JSON.stringify(r,null,2));

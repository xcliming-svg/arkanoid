// F01 candidate-only repeat of the existing local fixture suite, without the grid or split sweep.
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
 const candidates=[];let trialCount=0;
 for(const speed of [1])for(const life of [1])for(const attack of [1]){
  const groups=[];
  for(const scene of fixtures){
   const t=scene.tier,speed0=value("speed",t)*speed,life0=value("life",t)*life,damage=value("attack",t)*attack,results=[];
   for(const angle of [-65,-45,-25,-10,0,10,25,45,65]){
    const theta=angle*Math.PI/180,velocity=[Math.sin(theta)*speed0,-Math.cos(theta)*speed0];
    results.push(simulate(scene,{velocity,damage,life:life0,radius:5,count:Math.trunc(value("count",t))}));trialCount++;
   }
   const sum=k=>results.reduce((a,r)=>a+r[k],0),mean=k=>sum(k)/results.length;
   const d=sum("damage"),reflect=sum("reflectedBalls"),root=sum("roots");
   groups.push({season:scene.season,fixture:scene.density,reflectedDamageShare:d?sum("reflectedDamage")/d:null,productiveReflectionRate:reflect?sum("productiveBalls")/reflect:null,uniqueTargetsPerRoot:root?sum("uniqueTargets")/root:null,meanDamage:mean("damage"),meanBallSeconds:mean("activeSeconds"),meanEffectiveBallSeconds:mean("effectiveSeconds"),hitRate:results.filter(x=>x.contacts>0).length/results.length,aimSpread:Math.max(...results.map(x=>x.damage))-Math.min(...results.map(x=>x.damage)),meanContacts:mean("contacts")});
  }
  const mean=(k)=>groups.reduce((a,x)=>a+(x[k]??0),0)/groups.length;
  candidates.push({speed,life,attack,groups,meanReflectedDamageShare:mean("reflectedDamageShare"),meanProductiveRate:mean("productiveReflectionRate"),meanUniqueTargetsPerRoot:mean("uniqueTargetsPerRoot"),meanDamage:mean("meanDamage"),meanHitRate:mean("hitRate"),meanEffectiveBallSeconds:mean("meanEffectiveBallSeconds")});
 }
 const baseline=candidates.find(x=>x.speed===1&&x.life===1&&x.attack===1);
 // Pareto screen, not a fun score. Exclude candidates with less damage/hit rate than original.
 const eligible=candidates.filter(x=>x.meanDamage>=baseline.meanDamage&&x.meanHitRate>=baseline.meanHitRate);
 const axes=["meanReflectedDamageShare","meanProductiveRate","meanUniqueTargetsPerRoot","meanDamage"];
 const pareto=eligible.filter(a=>!eligible.some(b=>b!==a&&axes.every(k=>b[k]>=a[k])&&axes.some(k=>b[k]>a[k])));
 const splitTrials=[];
 for(const t of []){
  if(!(tiers.split[t]>0))continue;
  const scene=fixtures.find(x=>x.tier===t&&x.density==="staggered");if(!scene)continue;
  for(const scale of [.5,.64,.8,1.1])for(const cap of [2.5,3.5,5]){
   const runs=[];for(const angle of [-45,-25,0,25,45]){
    const a=angle*Math.PI/180,v=value("speed",t);runs.push(simulate(scene,{velocity:[v*Math.sin(a),-v*Math.cos(a)],damage:value("attack",t),life:value("life",t),radius:8,kind:"split",effect:{child_count:Math.trunc(value("split",t)),maximum_generation:1+Math.trunc(value("resplit",t)),lifetime_cap:cap,damage_scale:scale}}));trialCount++;
   }
   const mean=k=>runs.reduce((a,x)=>a+x[k],0)/runs.length;
   splitTrials.push({tier:t,scale,cap,meanDamage:mean("damage"),meanChildren:mean("children"),meanEffectiveBallSeconds:mean("effectiveSeconds"),meanPeak:mean("peak"),maximumSpawned:Math.max(...runs.map(x=>x.spawned)),maximumGeneration:Math.max(...runs.map(x=>x.maxGeneration))});
  }
 }
 return {schema:1,kind:"STATIC_LOCAL_PHYSICS_EXPLORATION",acceptance:false,selftests:tests,trialCount,candidates:candidates.length,fixtureCount:fixtures.length,baseline,pareto,splitTrials,all:candidates,AFI:null,limitations:["Static artificial target layouts, no moving enemies/shields/resistances/attacks or actual spawn sequence; explicit shield fixture only.","Subset of GDScript collision math in JS double precision; existing fixture expectations reproduced in JS only, no Godot parity.","Basic, fragment, split and pierce only; no timed effects, active cooldown timeline or actual simultaneous stream density.","Root lineage reflection attribution counts actual previously reflected ball/ancestor at generation; collision-triggered children spawned before reflection do not automatically inherit that reflection. Contact-cell samples are not path coverage.","Equal-angle sampling is a probe, not a human aim policy. Pareto maximization is screening only; no final targets calibrated."]};
}

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');const read=p=>fs.readFileSync(path.join(root,p),'utf8');const j=p=>JSON.parse(read(p).replace(/^\uFEFF/,''));const draft=j('balance_lab/fun/integrated_draft_v2.json'),tiers=j('tests/legion_tiers.json');const skills=read('assets/ui/data/skill_definitions.gd').split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));const fields=["spring","summer","autumn","winter"].map(season=>{const f=read('data/battlefields/'+season+'.tres');return {season,W:+f.match(/world_size\s*=\s*Vector2i\((\d+),/)[1],H:+f.match(/wall_top\s*=\s*(\d+)/)[1]}});const b=localLab({skills,tiers,fields}),r=localLab({skills:draft.skills,tiers,fields});console.log(JSON.stringify({baseline:b.baseline,candidate:r.baseline},null,2));

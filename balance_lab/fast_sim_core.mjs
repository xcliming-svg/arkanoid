// Exploratory simulator only. No acceptance or promotion authority.
export function createFastModel(stages,enemies,skills,tiers,fields) {
 const clamp=(x,a=0,b=1)=>Math.max(a,Math.min(b,x)), mean=a=>a.reduce((s,x)=>s+x,0)/Math.max(1,a.length);
 const copy=x=>JSON.parse(JSON.stringify(x));
 const base={stages:Object.fromEntries(stages.map(x=>[x.id,x])),enemies:Object.fromEntries(enemies.map(x=>[x.id,x])),skills:Object.fromEntries(skills.map(x=>[x.id,x]))};
 const slots=[2,3,4,5,5,6,6,6], hpScale=[1,1.65,2.5,3.5,5], damageScale=[1,1.12,1.25,1.4,1.55], speedScale=[1,.955,.91,.865,.82];
 const allowed={stages:new Set(["hp_scale","damage_scale"]),enemies:new Set(["hp","damage","speed","period"]),skills:new Set(["base","growth","cd","effect.damage_scale","effect.direct_scale","effect.radius","effect.duration","effect.lifetime","effect.slow_base","effect.slow_cap"])};
 const protectedSkills=new Set(["coin","heart","coinfountain","wideShield","wallUnlock","wall","frontstop","blockade"]);
 function config(changes=[]){
  const c=copy(base), seen=new Set();
  for(const x of changes){
   const key=`${x.table}/${x.id}/${x.field}`, obj=c[x.table]?.[x.id], path=x.field.split(".");
   if(seen.has(key)||!obj||!allowed[x.table]?.has(x.field)||protectedSkills.has(String(x.id))||!Number.isFinite(x.after))throw Error("invalid/protected patch: "+key);
   const o=path.length===2?obj[path[0]]:obj, k=path.at(-1), old=o?.[k];
   if(typeof old!=="number"||Math.abs(old-x.before)>1e-7*Math.max(1,Math.abs(old)))throw Error("patch baseline mismatch: "+key);
   const v=x.after;
   if(x.table==="enemies"&&(v<old*.6-1e-9||v>old*1.75+1e-9))throw Error("enemy bound "+key);
   if(x.table==="stages"&&(v<old*.55-1e-9||v>old*1.25+1e-9))throw Error("stage bound "+key);
   if(x.table==="skills"&&((old>0&&(v<=0||v>old*4+1e-9))||(x.id==="def"&&v>.12)||(x.id==="count"&&(!Number.isInteger(v)||v>3))||(x.id==="rate"&&x.field==="base"&&v<.4)||(x.field==="cd"&&v<3)||(x.field.includes("slow_")&&(v<0||v>.8))||(path[0]==="effect"&&!x.field.includes("slow_")&&v<=0)))throw Error("skill bound "+key);
   if(x.table==="skills"&&old<=0&&v!==old&&!(x.id==="def"&&x.field==="base"&&v>=0&&v<=.12))throw Error("unvalidated nonpositive baseline "+key);
   o[k]=v;seen.add(key);
  }
  return c;
 }
 function schedule(stage){
  let out=[], total=0,enhanced=0;
  for(const [si,g] of stage.segments.entries()){
   let n=0, segCount=0;
   for(let at=g.start;at<(g.request_end??g.end);at+=g.interval,n++){
    const troops=g.troops.filter(x=>!x.once||n===0).map(x=>({...x}));
    for(const x of troops){total+=x.count;segCount+=x.count;if(x.enhanced)enhanced+=x.count;}
    out.push({at,formation:g.formation,segment:si,troops});
   }
   if(segCount!==g.expected_count||n!==g.repeat)throw Error("schedule count mismatch ST"+stage.id);
  }
  if(total!==stage.expected_count||enhanced!==stage.expected_enhanced)throw Error("stage count mismatch ST"+stage.id);
  return out;
 }
 const schedules=Object.fromEntries(stages.map(s=>[s.id,schedule(s)]));
 function build(c,stage,tier,policy){
  const r=id=>tiers[id]?.[tier]??0;
  const v=id=>{const d=c.skills[id],n=r(id);if(!d)return 0;if(d.type==="A"&&!n)return 0;if(id==="rate")return d.base/(1+d.growth*n);if(id==="speed")return d.base*(1+d.growth*n);return d.base+d.growth*(d.type==="A"?n-1:n);};
  const order=policy==="P2"?["crit","size","knock","shield","ice","fire","frag","bomb","pierce","split","frost","chainbomb","field","icicle"]:policy==="P3"&&stage>=13?["frontstop","blockade","shield","bomb","field","split","chainbomb","frost","icicle","pierce"]:policy==="P1"&&stage>=9?["split","pierce","bomb","frost","icicle","shield","field","chainbomb","fire","frag","crit"]:stage<=4?["crit","size","knock","frag","fire","shield","ice","bomb"]:stage<=8?["bomb","fire","ice","frag","size","crit","knock","shield","split","pierce"]:stage<=12?["bomb","chainbomb","field","split","pierce","frost","fire","shield","frag","crit"]:["chainbomb","field","bomb","split","icicle","shield","pierce","frost","fire","crit"];
  const equipped=order.filter(id=>r(id)>0).slice(0,slots[tier]);
  // battle_runtime._valid_world_request permits only 1..4 balls per request.
  // Keep historically invalid patches readable, but their main damage is ZERO.
  const mainCount=Math.trunc(v("count")),mainValid=mainCount>=1&&mainCount<=4;
  const mainRequestRate=1/Math.max(.05,v("rate")),auxCount=r("aux")?Math.trunc(v("aux")+v("auxexpand")):0;
  const auxRate=Math.max(0,Math.min(4,auxCount))/c.skills.aux.effect.interval;
  const mainPower=mainValid?v("attack")*mainCount*mainRequestRate:0;
  const auxPower=v("attack")*auxRate*c.skills.aux.effect.damage_scale;
  const basic=mainPower+auxPower;
  let active=0,slow=0;const skillPower={};
  for(const id of equipped){
   const d=c.skills[id],e=d.effect,val=v(id),cd=Math.max(.1,id==="crit"?val:d.cd)*(policy==="P2"?1.25:1);
   let mult=0;
   switch(id){
    case "crit": mult=v("critd");break;
    case "size":mult=1+val/32;break;
    case "knock":mult=e.direct_scale??.65;slow+=val/500/cd;break;
    case "frag":case "firefrag":mult=(e.direct_scale??1)+val*(e.damage_scale??.32)*(1+v("fragp")*.2);break;
    case "split":mult=1+val*(e.damage_scale??.64)*(1+v("resplit")*.5);break;
    case "bomb":mult=1+(e.damage_scale??1.25)*Math.PI*val*val/1600;break;
    case "field":mult=1+(e.damage_scale??.38)*v("burn")*(e.duration/e.tick)*Math.PI*val*val/2400;break;
    case "chainbomb":mult=(e.direct_scale??.75)+(e.damage_scale??.72)*Math.PI*e.radius*e.radius/2000*Math.min(15,v("life")/Math.max(.1,val));break;
    case "icicle":mult=1+val*(e.damage_scale??.6);break;
    case "pierce":mult=1+val;break;
    case "fire":mult=(e.direct_scale??.7)+val/(e.tick??.5)*(e.damage_scale??.19)*v("burn");break;
    case "ice":case "frost":mult=1;slow+=Math.min(e.slow_cap??.8,(e.slow_base??.45)+v("slow"))*(e.duration??val)/cd;break;
    case "frontstop":case "blockade":slow+=val/cd;break;
   }
   const power=v("attack")*mult/cd*(policy==="P2"?.55:1);skillPower[id]=power;active+=power;
  }
  return {basic,active,attack:v("attack"),speed:v("speed"),life:v("life"),slow:clamp(slow,0,.75),hp:v("castleHP"),def:clamp(v("def"),0,.95),repair:v("repair")/3,emergency:r("emergency")?v("emergency"):0,shield:equipped.includes("shield")?v("shield"):0,shieldCd:c.skills.shield.cd*(policy==="P2"?1.25:1),shieldDuration:c.skills.shield.effect.duration,equipped,skillPower,mainCount,mainValid,mainRequestRate,mainPower,auxCount,auxRate,auxPower};
 }
 function requestAudit(c){
  const invalid=[];
  for(let tier=0;tier<8;tier++){
   const d=c.skills.count,r=tiers.count[tier],count=Math.trunc(d.base+d.growth*r);
   if(count<1||count>4)invalid.push({tier,rank:r,count,reason:"main request count outside runtime 1..4"});
  }
  return {valid:invalid.length===0,invalid};
 }
 const ctxKey=q=>`${q.stage}/${q.tier}/${q.policy}`;
 function raw(c,q){
  const s=c.stages[q.stage],field=fields[s.season], b=build(c,s.id,q.tier,q.policy);
  if(!field||!Number.isInteger(q.tier)||q.tier<0||q.tier>7||!["P0","P1","P2","P3"].includes(q.policy))throw Error("unsupported context");
  const ev=schedules[s.id], n=s.expected_count, types=new Map();
  let totalHp=0,totalPressure=0,totalTransit=0,weightedRanged=0,footprint=0;
  const packets=ev.map((event,ix)=>{
   const troops=event.troops.map(t=>{
    const e=c.enemies[t.enemy_id],k=[32,64,96,128,160].indexOf(t.size_px),a=e.action;
    const hp=e.hp*s.hp_scale*hpScale[k]*(t.enhanced?2.1:1)*(1+(a.shield_ratio??0));
    const speed=e.speed*speedScale[k], dmg=e.damage*s.damage_scale*damageScale[k]*(t.enhanced?1.25:1)*(a.volley_scale??1)/e.period;
    const travel=Math.max(0,field.wall-(a.attack_kind==="ranged"?(a.range??0):0))/speed;
    totalHp+=hp*t.count;totalPressure+=dmg*t.count;totalTransit+=travel*t.count;weightedRanged+=a.attack_kind==="ranged"?dmg*t.count:0;footprint+=(t.size_px+4)**2*t.count;
    const key=`${t.enemy_id}/${t.enhanced?1:0}/${t.size_px}`;
    const tp=types.get(key)??{hp:0,damage:0,travel:0,count:0};tp.hp+=hp*t.count;tp.damage+=dmg*t.count;tp.travel+=travel*t.count;tp.count+=t.count;types.set(key,tp);
    return {count:t.count,hp,speed,dmg,travel,size:t.size_px,enhanced:t.enhanced,priority:t.once&&t.enhanced,attack:a.attack_kind!=="support",last:ix===ev.length-1};
   });
   return {at:event.at,formation:event.formation,troops};
  });
  // Fluid cohort approximation: strict FIFO packets (elite priority), fractional masses,
  // 1s time grid, no per-ball geometry. This is not engine acceptance evidence.
  let queue=[],live=[],idx=0,requested=0,entered=0,enh=0,last=0,kills=0,hp=b.hp,minHp=hp,t=0,damage=0,credit=0,shield=0,shieldUntil=0,nextShield=0,nextEmergency=0,peak=0;
  const widthRatio={M:.48,G:.65,W:.95,L:.95,Z:.95,H:.8,X:.8,R:.8};
  const totalDps=(b.basic+b.active)*Math.sqrt(Math.max(.1,b.speed/360))*Math.sqrt(Math.max(.1,b.life/8));
  for(t=0;t<s.duration&&hp>0;t++){
   while(idx<packets.length&&packets[idx].at<=t){
    const p=packets[idx++], ordinary=[],elite=[];
    for(const tr of p.troops){requested+=tr.count;(tr.priority?elite:ordinary).push({...tr,left:tr.count,width:p.formation==="G"?12:4,ratio:widthRatio[p.formation]??.8});}
    if(elite.length){const pos=queue.findIndex(x=>!x.priority);queue.splice(pos<0?queue.length:pos,0,...elite);}
    queue.push(...ordinary);
   }
   // Row flow, crowding and actual HP work are coupled; coefficients are approximate.
   let population=0,area=0;
   for(const g of live){population+=g.left;area+=g.left*(g.size+4)**2;}
   const crowd=clamp(1-area/(field.width*field.wall*.72),.03,1);
   credit=Math.min(2,credit+1);
   while(queue.length&&credit>1e-9){
    const g=queue[0],rowRate=field.width*g.ratio/(g.size+g.width)*g.speed/(g.size+g.width)*crowd;
    const add=Math.min(g.left,credit*Math.max(.01,rowRate),Math.max(0,1600-population));
    if(add<=1e-8)break;
    g.left-=add;credit-=add/Math.max(.01,rowRate);population+=add;entered+=add;if(g.enhanced)enh+=add;if(g.last)last+=add;
    live.push({...g,left:add,at:t,remainingHp:g.hp*add});
    if(g.left<1e-8)queue.shift();else break;
   }
   peak=Math.max(peak,population);
   // Damage distributed by age/pressure with bounded aggregate throughput.
   let budget=totalDps*(.55+Math.min(1,population/100)*.45), incoming=0;
   for(const g of live){
    if(budget<=0)break;
    const spend=Math.min(g.remainingHp,budget),dead=Math.min(g.left,spend/g.hp);
    g.remainingHp-=spend;g.left-=dead;kills+=dead;damage+=spend;budget-=spend;
   }
   live=live.filter(g=>g.left>1e-7);
   for(const g of live)if(g.attack&&t-g.at>=g.travel/(1-b.slow*.5))incoming+=g.dmg*g.left;
   if(t>=shieldUntil)shield=0;
   if(b.shield&&t>=nextShield){shield=b.shield;shieldUntil=t+b.shieldDuration;nextShield=t+b.shieldCd;}
   const hit=incoming*(1-b.def),absorb=Math.min(shield,hit);shield-=absorb;hp-=hit-absorb;
   if(hp>0){hp=Math.min(b.hp,hp+b.repair);if(b.emergency&&hp<=b.hp*.3&&t>=nextEmergency){hp=Math.min(b.hp,hp+b.emergency);nextEmergency=t+15;}}
   minHp=Math.min(minHp,hp);
  }
  const out={progress:clamp(t/s.duration),entry:clamp(entered/n),hp:clamp(hp/b.hp),dps:damage/Math.max(1,t),enhanced:clamp(enh/Math.max(1,s.expected_enhanced)),last:Math.round(last),requested,entered:Math.round(entered),kills:Math.round(kills),peak:Math.round(peak),won:hp>0&&t===s.duration};
  const f=[Math.log1p(b.basic),Math.log1p(b.active),Math.log(b.hp),b.def,Math.log1p(b.repair),Math.log1p(b.shield/b.shieldCd),Math.log1p(b.emergency),Math.log(b.speed),Math.log(b.life),b.slow,Math.log(totalHp/n),Math.log1p(totalPressure/n),Math.log(totalTransit/n),Math.log1p(weightedRanged/n),Math.log(footprint/n),out.progress,out.entry,out.hp,Math.log1p(out.dps)];
  for(const [key,x] of types){/* species details attached separately to distance */}
  return {features:f,types:Object.fromEntries([...types].map(([k,x])=>[k,[Math.log(x.hp/x.count),Math.log1p(x.damage/x.count),Math.log(x.travel/x.count),x.count/n]])),raw:out,equipped:b.equipped};
 }
 const weights=[2,2,2,3,2,2,1,1,1,1,2,2,1.5,1,0.2,.5,.5,.3,.3];
 function distance(a,b){let d=0;for(let i=0;i<weights.length;i++)d+=weights[i]*(a.features[i]-b.features[i])**2;for(const [k,x] of Object.entries(a.types)){const y=b.types[k];if(!y)continue;d+=3*x[3]*((x[0]-y[0])**2+(x[1]-y[1])**2+(x[2]-y[2])**2);}return Math.sqrt(d);}

// Local weighted ridge: allows directional extrapolation; not an exact battle model.
// Equal candidate groups have equal total influence regardless of number of seeds.
function localLinear(x,near){
 const labels=["progress","entry","hp","dps","won"], dim=weights.length+1, groups=new Map();
 for(const z of near)groups.set(z.a.group,(groups.get(z.a.group)??0)+1);
 const mat=Array.from({length:dim},()=>Array(dim+labels.length).fill(0));
 for(const z of near){
  const f=[1,...weights.map((w,i)=>Math.sqrt(w)*(z.a.features[i]-x.features[i]))];
  const wt=1/((.08+z.d*z.d)*groups.get(z.a.group));
  for(let i=0;i<dim;i++){for(let j=0;j<dim;j++)mat[i][j]+=wt*f[i]*f[j];for(let j=0;j<labels.length;j++)mat[i][dim+j]+=wt*f[i]*Number(z.a.actual[labels[j]]);}
 }
 for(let i=1;i<dim;i++)mat[i][i]+=.5;
 for(let i=0;i<dim;i++){
  let p=i;for(let j=i+1;j<dim;j++)if(Math.abs(mat[j][i])>Math.abs(mat[p][i]))p=j;
  [mat[i],mat[p]]=[mat[p],mat[i]];
  const v=mat[i][i];if(Math.abs(v)<1e-12)return null;
  for(let j=i;j<dim+labels.length;j++)mat[i][j]/=v;
  for(let k=0;k<dim;k++)if(k!==i){const z=mat[k][i];for(let j=i;j<dim+labels.length;j++)mat[k][j]-=z*mat[i][j];}
 }
 const r=Object.fromEntries(labels.map((k,i)=>[k,k==="dps"?Math.max(0,mat[0][dim+i]):clamp(mat[0][dim+i])]));
 return Object.values(r).every(Number.isFinite)?r:null;
}

 // Model-space identity is intentionally conservative: equal aggregate inputs
 // are not proof of equal engine behavior. Use only for prediction deduplication.
 function featureKey(x){return JSON.stringify([x.features.map(v=>Number(v.toFixed(7))),Object.entries(x.types).sort((a,b)=>a[0].localeCompare(b[0])).map(([k,v])=>[k,v.map(z=>Number(z.toFixed(7)))])]);}
 const contexts=new Map();
 function add(group,cases,changes=[]){
  const c=config(changes);
  const local=new Map();
  for(const r of cases){
   if(r.status!=="COMPLETED"||r.aim!=="legacy"||r.upgrades!=="none"||r.element!=="mixed"||r.loadout||![r.progress,r.planned_entry_rate,r.hp_end_ratio,r.dps].every(Number.isFinite))continue;
   const key=ctxKey(r);if(!local.has(key))local.set(key,raw(c,r));
   const x=local.get(key);const a={group,seed:r.seed,context:key,config:c,...x,featureKey:featureKey(x),actual:{progress:r.progress,entry:r.planned_entry_rate,hp:r.hp_end_ratio,dps:r.dps,basicDps:Number.isFinite(r.basic_dps)?r.basic_dps:null,won:r.won}};
   if(!contexts.has(key))contexts.set(key,[]);contexts.get(key).push(a);
  }
 }
 function predict(c,q,exclude="",precomputed=null){
  const x=precomputed??raw(c,q), list=(contexts.get(ctxKey(q))??[]).filter(a=>a.group!==exclude);
  // Equal feature vectors across seeds are averaged, never pretend to predict exact random seeds.
  const near=list.map(a=>({a,d:distance(x,a)})).sort((a,b)=>a.d-b.d);
  const exact=near.filter(z=>z.d<1e-9),selected=exact.length?exact:near.slice(0,8);
  let den=0, pred={progress:0,entry:0,hp:0,dps:0,winProbability:0}, spread={progress:0,entry:0};
  if(!selected.length)return {source:"untrained",context:ctxKey(q),raw:x.raw,predicted:null,acceptance:false};
  for(const z of selected){const w=1/(.015+z.d*z.d);den+=w;for(const k of ["progress","entry","hp","dps"])pred[k]+=w*z.a.actual[k];pred.winProbability+=w*Number(z.a.actual.won);}
  for(const k of Object.keys(pred))pred[k]/=den;
  for(const k of ["progress","entry","hp"])pred[k]=clamp(pred[k]);
  for(const z of selected){const w=1/(.015+z.d*z.d)/den;for(const k of ["progress","entry"])spread[k]+=w*(z.a.actual[k]-pred[k])**2;}
  for(const k of Object.keys(spread))spread[k]=Math.sqrt(spread[k]);
  const extrapolated=localLinear(x,near.slice(0,32));
  return {source:"calibrated-neighbors",context:ctxKey(q),raw:x.raw,predicted:pred,extrapolated,neighbors:selected.length,distinctGroups:new Set(selected.map(z=>z.a.group)).size,nearestDistance:near[0].d,spread,outOfDomain:near[0].d>.65||new Set(list.map(a=>a.group)).size<3,seedSpecific:false,acceptance:false};
 }
 function validate(groups=null,strict=false){
  const results=[];
  for(const [key,list] of contexts)for(const a of list){
   if(groups&&!groups.includes(a.group))continue;
   const pool=list.filter(z=>z.group!==a.group&&(!strict||z.featureKey!==a.featureKey)&&(!groups||!groups.includes(z.group))).map(z=>({a:z,d:distance(a,z)})).sort((x,y)=>x.d-y.d);
   const selected=pool.filter(z=>z.d<1e-9);const near=selected.length?selected:pool.slice(0,8);if(!near.length)continue;
   const sum=near.reduce((v,z)=>v+1/(.015+z.d*z.d),0),p={};
   for(const k of ["progress","entry","hp","dps","won"])p[k]=near.reduce((v,z)=>v+Number(z.a.actual[k])/(.015+z.d*z.d),0)/sum;
   results.push({group:a.group,context:key,actual:a.actual,predicted:p,linear:localLinear(a,pool.slice(0,32)),raw:a.raw,nearest:near[0].d});
  }
  function metrics(r){if(!r.length)return {n:0,entryMAE:null,progressMAE:null,hpMAE:null,winAccuracy:null,falseWins:0};return {n:r.length,actualWins:r.filter(x=>x.actual.won).length,actualLosses:r.filter(x=>!x.actual.won).length,entryMAE:mean(r.map(x=>Math.abs(x.predicted.entry-x.actual.entry))),progressMAE:mean(r.map(x=>Math.abs(x.predicted.progress-x.actual.progress))),hpMAE:mean(r.map(x=>Math.abs(x.predicted.hp-x.actual.hp))),winAccuracy:mean(r.map(x=>Number((x.predicted.won>=.5)===x.actual.won))),falseWins:r.filter(x=>x.predicted.won>=.5&&!x.actual.won).length,rawEntryMAE:mean(r.map(x=>Math.abs(x.raw.entry-x.actual.entry))),rawProgressMAE:mean(r.map(x=>Math.abs(x.raw.progress-x.actual.progress)))};}
  const linear=results.filter(x=>x.linear).map(x=>({...x,predicted:x.linear}));
  return {method:groups?"all selected patch groups held out together; historical only":strict?"leave-one-patch-group and equal model-feature inputs out; historical only":"leave-one-patch-group-out; not independent new engine holdout",all:metrics(results),stage13:metrics(results.filter(x=>x.context.startsWith("13/"))),stage16:metrics(results.filter(x=>x.context.startsWith("16/"))),linear:{all:metrics(linear),stage13:metrics(linear.filter(x=>x.context.startsWith("13/"))),stage16:metrics(linear.filter(x=>x.context.startsWith("16/")))},results};
 }
 return {config,schedule,raw,add,predict,validate,contexts,featureKey,build,fields,requestAudit};
}

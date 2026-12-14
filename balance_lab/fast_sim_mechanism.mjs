// Geometry-informed cohort simulator. Approximation only; no engine acceptance.
export function createMechanismModel(model){
 const clamp=(x,a=0,b=1)=>Math.max(a,Math.min(b,x));
 const sizes=[32,64,96,128,160],hpSc=[1,1.65,2.5,3.5,5],dmgSc=[1,1.12,1.25,1.4,1.55],spdSc=[1,.955,.91,.865,.82],seasons=["spring","summer","autumn","winter"],caps=[250,480,900,1600];
 const widths={M:.48,G:.65,W:.95,L:.95,Z:.95,H:.8,X:.8,R:.8};
 const priority=(c,s,t,f)=>{
  const e=c.enemies[t.enemy_id],a=e.action,id=e.id;
  if(f==="X")return ["돌격","회피"].includes(e.role)||[36,48].includes(id)?0:1;
  if(f==="R"&&s.id===15&&id===22)return 0;
  if(["방패","보호막"].includes(e.role)&&a.attack_kind!=="ranged")return 0;
  if(a.attack_kind==="support")return 3;if(a.attack_kind==="ranged")return 2;
  if(["R","Z"].includes(f)&&[4,6,8,12,25,28,31,37,48].includes(id))return 0;
  if(f==="L"&&((s.id===10&&id===31)||(s.id===12&&[37,28].includes(id))))return 0;
  if(f==="H"&&[25,31,37].includes(id))return 0;return 1;
 };
 function band(c,s,t,f){
  const e=c.enemies[t.enemy_id],a=e.action;
  if(f==="Z"&&t.enhanced&&a.attack_kind==="melee"&&!["방패","보호막"].includes(e.role))return 1;
  const r=priority(c,s,t,f);
  if(f==="L")return r===0?0:1;
  if(f==="Z"){if(r===1)return t.enhanced?1:2;if(r>=2)return r+1;}
  return r;
 }
 // Preserve schedule counts, elite priority, formation role segregation and
 // maximum row width. Still approximate x-lanes and moving occupied footprints.
 function prepare(c,q){
  const s=c.stages[q.stage],field=model.fields[s.season],season=seasons.indexOf(s.season)+1,b=model.build(c,s.id,q.tier,q.policy);
  const pack=[];
  const events=model.schedule(s);
  function stat(t){
   const e=c.enemies[t.enemy_id],a=e.action,k=sizes.indexOf(t.size_px),size=t.size_px;
   const hp=e.hp*s.hp_scale*hpSc[k]*(t.enhanced?2.1:1)*(1+(a.shield_ratio??0)+(a.barrier_ratio??0));
   const speed=e.speed*spdSc[k],range=a.attack_kind==="ranged"?Math.min(a.range*Math.sqrt(season),field.height*.65):64;
   const distance=Math.max(size,field.wall-Math.max(64,range)-size*.5);
   return {id:e.id,n:t.count,hp,speed,size,enhanced:t.enhanced,kind:a.attack_kind,range,distance,period:e.period,damage:e.damage*s.damage_scale*dmgSc[k]*(t.enhanced?1.25:1)*(a.volley_scale??1)/e.period,resistance:e.resistance,shield:a.shield_ratio??0,attackAura:a.attack_bonus??0,speedAura:a.speed_bonus??0,reduction:a.damage_reduction??0};
  }
  function rows(event,troops,elite,last){
   const f=event.formation,gap=f==="G"?12:4, sorted=["L","R","H","X","Z"].includes(f);
   const ts=troops.map(t=>({...stat(t),band:band(c,s,t,f),source:t}));
   if(sorted)ts.sort((a,b)=>a.band-b.band);
   const defense=ts.filter(x=>x.band===0),defN=defense.reduce((a,x)=>a+x.n,0),half=Math.ceil(defN/2);
   let width1=0,width2=0,cursor=0;
   for(const tr of defense){const n1=Math.max(0,Math.min(tr.n,half-cursor)),n2=tr.n-n1;width1+=n1*(tr.size+gap);width2+=n2*(tr.size+gap);cursor+=tr.n;}
   let all=[],row=[],used=0,count=0,first=null;
   const flush=()=>{
    if(!row.length)return;
    const pitch=Math.max(...row.map(g=>g.size*(1+(g.shield>0?.125:0))+gap))+(f==="V"?48:f==="X"?16:0);
    const speed=Math.min(...row.map(g=>g.speed));
    all.push({groups:row,count,clearance:pitch/speed,last,at:event.at,elite});
    row=[];used=0;count=0;first=null;
   };
   for(const tr of ts){
    let n=tr.n;
    while(n>0){
     let available=field.width*(widths[f]??.8);
     if(f==="Z"&&tr.band===0)available=Math.min(field.width,Math.max(field.width*.48,Math.max(width1,width2)-gap));
     else if(f==="H"&&tr.band===3)available=field.width*.48;
     else if(f==="X"&&tr.band===1)available=field.width*.48;
     const flank=(f==="H"&&tr.band===1)||(f==="X"&&tr.band===0)||(f==="Z"&&tr.band===1);
     if(flank)available=Math.min(available,field.width-Math.max(...ts.filter(t=>t.band===tr.band).map(t=>t.size))-gap);
     if(row.length&&((sorted&&first.band!==tr.band)||(f==="M"&&first.id!==tr.id))){flush();continue;}
     let take=Math.floor((available-used+(row.length?0:gap))/(tr.size+gap)+1e-9);
     if(f==="Z"&&tr.band===0)take=Math.min(take,half-count);
     if(take<1&&row.length){flush();continue;}
     take=Math.min(n,Math.max(1,take));if(!first)first=tr;
     row.push({...tr,n:take});used+=take*(tr.size+gap);count+=take;n-=take;
     if(n)flush();
    }
   }
   flush();return all;
  }
  for(const [i,e] of events.entries()){
   const elite=e.troops.filter(t=>t.once&&t.enhanced),rest=e.troops.filter(t=>!(t.once&&t.enhanced));
   pack.push({at:e.at,elite:rows(e,elite,true,i===events.length-1),regular:rows(e,rest,false,i===events.length-1)});
  }
  const n=pack.reduce((v,p)=>v+[...p.elite,...p.regular].reduce((x,r)=>x+r.count,0),0);
  const enh=pack.reduce((v,p)=>v+[...p.elite,...p.regular].reduce((x,r)=>x+r.groups.reduce((a,g)=>a+(g.enhanced?g.n:0),0),0),0);
  if(n!==s.expected_count||enh!==s.expected_enhanced)throw Error("row accounting ST"+s.id);
  return {s,field,b,pack,cap:caps[season-1],policy:q.policy,rowCount:pack.reduce((v,p)=>v+p.elite.length+p.regular.length,0)};
 }
 // Separate geometry-informed parameters: row clearance, damage conversion,
 // and delivered threat. Calibrate these against training cases, not test cases.
 const grid=[];
 for(const row of [.75,1.05,1.35])for(const main of [.55,1.1])for(const aux of [1.8,3.2])for(const fire of [.65,1.1])for(const threat of [.65,1.15])grid.push({row,main,aux,fire,threat});
 function run(p,k){
  const {s,field,b,pack,cap,policy}=p;
  let queue=[],live=[],idx=0,now=0,ready=0,admitted=0,enh=0,last=0,kills=0,requested=0,hp=b.hp,minHp=hp,damage=0,shield=0,shieldUntil=0,nextShield=0,nextEmergency=0,peak=0,blocked=0,rawIncoming=0,basicDamage=0,activeDamage=0,shotAcceptance=0;
  // Separate per-skill effectiveness. Factors are heuristic priors, NOT
  // fixed measurements or exact collision counts; global fire is fitted.
  const priors={crit:.7,size:.65,knock:.8,frag:.8,firefrag:.8,split:1.1,bomb:.75,field:.7,chainbomb:.19,icicle:1.1,pierce:.85,fire:.75,ice:.55,frost:.5};
  let activePower=0;for(const [id,v] of Object.entries(b.skillPower))activePower+=v*(priors[id]??0);
  const ballTravel=field.wall/Math.max(1,b.speed),speedBonus=Math.sqrt(b.speed/360),lifeBonus=Math.sqrt(b.life/8);
  for(now=0;now<s.duration&&hp>0;now++){
   while(idx<pack.length&&pack[idx].at<=now){
    const pp=pack[idx++];requested+=[...pp.elite,...pp.regular].reduce((x,r)=>x+r.count,0);
    if(pp.elite.length){const j=queue.findIndex(x=>!x.elite);queue.splice(j<0?queue.length:j,0,...pp.elite);}
    queue.push(...pp.regular);
   }
   let pop=0,area=0,frontArea=0,aura=0,damageAura=0,enemyReduction=0;
   for(const g of live){
    pop+=g.left;area+=g.left*(g.size+4)**2;
    const y=Math.min(g.distance,(now-g.at)*g.speed*(1-b.slow*.45));
    if(g.kind==="melee"&&y>=field.wall-150)frontArea+=g.left*(g.size+4);
    aura+=g.left*g.speedAura;damageAura+=g.left*g.attackAura;enemyReduction+=g.left*g.reduction;
   }
   const crowd=clamp(1-area/(field.width*field.wall*.55),.12,1);
   // Row is admitted as a unit approximation; clearance waits for the slowest
   // member, unlike fractional individual stream in V1. No cap bypass.
   if(queue.length&&ready<now-1)ready=now-1;
   while(queue.length&&ready<=now){
    const r=queue[0];if(pop+r.count>cap){ready=now+1;break;}
    queue.shift();admitted+=r.count;pop+=r.count;
    for(const g of r.groups){if(g.enhanced)enh+=g.n;if(r.last)last+=g.n;live.push({...g,left:g.n,at:now,remainingHp:g.hp*g.n});}
    ready+=Math.max(.05,r.clearance*k.row/crowd);
   }
   if(queue.length)blocked++;
   peak=Math.max(peak,pop);
   // Cannons originate near the wall; dense melee fronts reject launches.
   // Saturating term from front footprint, not unrestricted bottom rebound.
   const accept=clamp(1/(1+frontArea/(field.width*.28)),.08,1);
   const mainAcceptance=b.mainValid?accept:0,auxAcceptance=clamp(.8+.2*accept);
   shotAcceptance+=(b.mainRequestRate*mainAcceptance+b.auxRate*auxAcceptance)/Math.max(1e-8,b.mainRequestRate+b.auxRate);
   const available=live.filter(g=>now-g.at>=Math.max(0.15,Math.min(ballTravel*.7,g.distance/g.speed*.5)));
   const density=clamp(pop/Math.max(1,field.width/16),.05,1);
   let dBasic=(b.mainPower*mainAcceptance*k.main+b.auxPower*auxAcceptance*k.aux)*speedBonus*lifeBonus;
   let dActive=activePower*(.55+.45*accept)*Math.sqrt(density)*speedBonus*lifeBonus*k.fire;
   let budget=(dBasic+dActive)*(1-clamp(enemyReduction/Math.max(1,pop),0,.5));
   // Aim threatens the nearest castle-attacking enemy first. Ranged support
   // can still persist behind rows. Use a linear pass instead of sort per second.
   let incoming=0;
   for(const g of available){
    const travel=g.distance/(g.speed*(1-b.slow*.45)*(1+clamp(aura/Math.max(1,pop),0,.3)));
    if(now-g.at>=travel+g.period*.9){
     const intercepted=g.kind==="ranged"?clamp(.12+.35*accept*density,0,.6):0;
     if(g.kind!=="support")incoming+=g.left*g.damage*(1-intercepted)*(1+clamp(damageAura/Math.max(1,pop),0,.5));
    }
   }
   // Allocate DPS preferentially toward immediate threats and older rows.
   // Expected overkill is explicit, rather than converting every nominal HP
   // to a kill. Keep unspent work available for other groups.
   for(let pass=0;pass<2&&budget>1e-8;pass++)for(const g of available){
    if(g.left<1e-8||budget<=1e-8)continue;
    const threatNow=now-g.at>=g.distance/g.speed*.7;
    if(pass===0&&!threatNow)continue;if(pass===1&&threatNow)continue;
    const overkill=clamp(g.hp/(g.hp+b.attack*.25),.2,1);
    const eff=overkill*(g.resistance==="없음"?1:.85);
    const spent=Math.min(g.remainingHp/eff,budget),actual=spent*eff,dead=Math.min(g.left,actual/g.hp);
    g.remainingHp-=actual;g.left-=dead;budget-=spent;kills+=dead;damage+=actual;
    const fraction=dBasic/Math.max(1e-8,dBasic+dActive);basicDamage+=actual*fraction;activeDamage+=actual*(1-fraction);
   }
   live=live.filter(g=>g.left>1e-7);
   rawIncoming+=incoming*k.threat;
   if(now>=shieldUntil)shield=0;
   if(b.shield&&now>=nextShield){shield=b.shield;shieldUntil=now+b.shieldDuration;nextShield=now+b.shieldCd;}
   const hit=incoming*k.threat*(1-b.def),absorb=Math.min(shield,hit);shield-=absorb;hp-=hit-absorb;
   if(hp>0){
    if((now+1)%3===0)hp=Math.min(b.hp,hp+3*b.repair);
    if(b.emergency&&hp<=b.hp*.3&&now>=nextEmergency){hp=Math.min(b.hp,hp+b.emergency);nextEmergency=now+15;}
   }
   minHp=Math.min(minHp,hp);
  }
  return {progress:clamp(now/s.duration),entry:clamp(admitted/s.expected_count),hp:clamp(hp/b.hp),dps:damage/Math.max(1,now),won:hp>0&&now===s.duration,enhanced:clamp(enh/Math.max(1,s.expected_enhanced)),last,requested,admitted,kills:Math.round(kills),peak,blockedSeconds:blocked,rawIncoming,basicDps:basicDamage/Math.max(1,now),activeDps:activeDamage/Math.max(1,now),launchAcceptance:shotAcceptance/Math.max(1,now),mainCount:b.mainCount,mainValid:b.mainValid,auxCount:b.auxCount,rowCount:p.rowCount,acceptance:false};
 }
 const samples=new Map();
 const focus=["13/5/P0","16/7/P0"];
 // Fit only focus contexts initially. Other contexts intentionally untrained.
 for(const context of focus){
  const list=model.contexts.get(context)??[], [stage,tier,policy]=context.split("/");
  const q={stage:+stage,tier:+tier,policy,seed:501}, cached=new Map(), rows=[];
  for(const a of list){
   if(!cached.has(a.group)){
    const p=prepare(a.config,q);cached.set(a.group,grid.map(k=>run(p,k)));
   }
   rows.push({group:a.group,seed:a.seed,actual:a.actual,predictions:cached.get(a.group)});
  }
  samples.set(context,rows);
 }
 const loss=(p,a)=>2*(p.progress-a.progress)**2+2*(p.entry-a.entry)**2+.5*(p.hp-a.hp)**2+.15*Math.log((p.dps+10)/(a.dps+10))**2+.1*Math.log((p.basicDps+10)/((a.basicDps??p.basicDps)+10))**2+.1*Math.log((p.activeDps+10)/(Math.max(0,a.dps-(a.basicDps??0))+10))**2+.15*Number(p.won!==a.won);
 function fit(rows){
  if(!rows.length)return null;
  const groups=new Map();for(const r of rows)groups.set(r.group,(groups.get(r.group)??0)+1);
  const scored=grid.map((k,i)=>({i,k,loss:rows.reduce((v,r)=>v+loss(r.predictions[i],r.actual)/groups.get(r.group),0)/groups.size})).sort((a,b)=>a.loss-b.loss);
  return {best:scored[0],alternatives:scored.slice(0,3),groups:groups.size,n:rows.length};
 }
 function estimate(p,fit){
  if(!fit)return null;
  const r=run(p,fit.best.k);
  return {...r,parameters:fit.best.k,trainingGroups:fit.groups,trainingLoss:fit.best.loss};
 }
 function metrics(rows){
  const n=rows.length,avg=fn=>n?rows.reduce((a,r)=>a+fn(r),0)/n:null;
  return {n,actualWins:rows.filter(r=>r.actual.won).length,entryMAE:avg(r=>Math.abs(r.prediction.entry-r.actual.entry)),progressMAE:avg(r=>Math.abs(r.prediction.progress-r.actual.progress)),hpMAE:avg(r=>Math.abs(r.prediction.hp-r.actual.hp)),basicDpsMAE:avg(r=>Math.abs(r.prediction.basicDps-(r.actual.basicDps??r.prediction.basicDps))),dpsMAE:avg(r=>Math.abs(r.prediction.dps-r.actual.dps)),winAccuracy:avg(r=>Number(r.prediction.won===r.actual.won)),falseWins:rows.filter(r=>r.prediction.won&&!r.actual.won).length};
 }
 function validate(recent=false){
  const out={};
  for(const [context,list] of samples){
   const rows=[];
   for(const a of list){
    if(recent&&!/^r[5678]-/.test(a.group))continue;
    const train=list.filter(b=>b.group!==a.group&&(!recent||!/^r[5678]-/.test(b.group)));
    const f=fit(train);if(!f)continue;
    rows.push({group:a.group,actual:a.actual,prediction:a.predictions[f.best.i],parameters:f.best.k});
   }
   out[context]={...metrics(rows),results:rows};
  }
  return {method:recent?"joint recent-round exclusion before fitting":"leave-one-patch-group-out before fitting",contexts:out};
 }
 const fits=new Map([...samples].map(([k,v])=>[k,fit(v)]));
 function profile(c,q){
  const p=prepare(c,q),f=fits.get(`${q.stage}/${q.tier}/${q.policy}`);
  if(!f)return null;
  const k=f.best.k,work=new Map();
  let total=0;
  for(const event of p.pack)for(const r of [...event.elite,...event.regular]){
   total+=r.clearance*k.row;
   const slowest=Math.min(...r.groups.map(g=>g.speed)),ids=[...new Set(r.groups.filter(g=>Math.abs(g.speed-slowest)<1e-9).map(g=>g.id))];
   for(const id of ids)work.set(id,(work.get(id)??0)+r.clearance*k.row/ids.length);
  }
  // Idealized entrance schedule: calibrated row duration, no occupancy or cap.
  // NOT a mathematical upper bound on Godot; only an optimistic model scenario.
  let queue=[],idx=0,ready=0,entered=0,last=0;
  for(let t=0;t<p.s.duration;t++){
   while(idx<p.pack.length&&p.pack[idx].at<=t){
    const z=p.pack[idx++];if(z.elite.length){const i=queue.findIndex(r=>!r.elite);queue.splice(i<0?queue.length:i,0,...z.elite);}queue.push(...z.regular);
   }
   if(queue.length&&ready<t-1)ready=t-1;
   while(queue.length&&ready<=t){const r=queue.shift();entered+=r.count;if(r.last)last+=r.count;ready+=r.clearance*k.row;}
  }
  return {rowCount:p.rowCount,calibratedRowScale:k.row,totalEstimatedClearanceSeconds:total,optimisticEntry:entered/p.s.expected_count,optimisticLastPacket:last,slowestRowWork:[...work].map(([id,seconds])=>({id,seconds})).sort((a,b)=>b.seconds-a.seconds),acceptance:false};
 }
 function envelope(c,q){const f=fits.get(`${q.stage}/${q.tier}/${q.policy}`);if(!f)return null;const p=prepare(c,q),rows=f.alternatives.map(x=>({parameters:x.k,trainingLoss:x.loss,result:run(p,x.k)}));return {runs:rows,progressRange:[Math.min(...rows.map(x=>x.result.progress)),Math.max(...rows.map(x=>x.result.progress))],entryRange:[Math.min(...rows.map(x=>x.result.entry)),Math.max(...rows.map(x=>x.result.entry))],allWin:rows.every(x=>x.result.won),acceptance:false};}
 function predict(c,q){const key=`${q.stage}/${q.tier}/${q.policy}`,f=fits.get(key);return f?estimate(prepare(c,q),f):null;}
 return {prepare,run,grid,fit,validate,predict,fits,profile,envelope};
}

// Standalone analytical reproduction. No runtime code, economy or sum-rank.
const nodes=[
  {
    "id": "attack",
    "group": "attack",
    "max": 5,
    "extra": 2,
    "req": {}
  },
  {
    "id": "rate",
    "group": "attack",
    "max": 5,
    "extra": 2,
    "req": {}
  },
  {
    "id": "crit",
    "group": "attack",
    "max": 5,
    "extra": 2,
    "req": {
      "attack": 1
    }
  },
  {
    "id": "size",
    "group": "attack",
    "max": 5,
    "extra": 3,
    "req": {
      "attack": 1
    }
  },
  {
    "id": "speed",
    "group": "attack",
    "max": 5,
    "extra": 2,
    "req": {
      "rate": 1
    }
  },
  {
    "id": "count",
    "group": "attack",
    "max": 3,
    "extra": 2,
    "req": {
      "rate": 1
    }
  },
  {
    "id": "coin",
    "group": "economy",
    "max": 5,
    "extra": 1,
    "req": {}
  },
  {
    "id": "critd",
    "group": "attack",
    "max": 3,
    "extra": 0,
    "req": {
      "crit": 1
    }
  },
  {
    "id": "knock",
    "group": "attack",
    "max": 3,
    "extra": 2,
    "req": {
      "size": 1
    }
  },
  {
    "id": "frag",
    "group": "attack",
    "max": 3,
    "extra": 2,
    "req": {
      "size": 1
    }
  },
  {
    "id": "split",
    "group": "attack",
    "max": 3,
    "extra": 1,
    "req": {
      "size": 1
    }
  },
  {
    "id": "pierce",
    "group": "attack",
    "max": 3,
    "extra": 2,
    "req": {
      "speed": 1
    }
  },
  {
    "id": "life",
    "group": "attack",
    "max": 5,
    "extra": 2,
    "req": {
      "speed": 1
    }
  },
  {
    "id": "bomb",
    "group": "attack",
    "max": 5,
    "extra": 2,
    "req": {
      "size": 1,
      "speed": 1
    }
  },
  {
    "id": "fire",
    "group": "attack",
    "max": 1,
    "extra": 0,
    "req": {
      "size": 1,
      "speed": 1
    }
  },
  {
    "id": "ice",
    "group": "attack",
    "max": 1,
    "extra": 0,
    "req": {
      "size": 1,
      "speed": 1
    }
  },
  {
    "id": "fragp",
    "group": "attack",
    "max": 3,
    "extra": 1,
    "req": {
      "frag": 2,
      "pierce": 1
    }
  },
  {
    "id": "resplit",
    "group": "attack",
    "max": 1,
    "extra": 0,
    "req": {
      "split": 2
    }
  },
  {
    "id": "aux",
    "group": "attack",
    "max": 1,
    "extra": 0,
    "req": {
      "count": 1,
      "life": 1
    }
  },
  {
    "id": "burn",
    "group": "attack",
    "max": 3,
    "extra": 0,
    "req": {
      "fire": 1
    }
  },
  {
    "id": "firefrag",
    "group": "attack",
    "max": 3,
    "extra": 2,
    "req": {
      "fire": 1,
      "frag": 1
    }
  },
  {
    "id": "slow",
    "group": "attack",
    "max": 3,
    "extra": 0,
    "req": {
      "ice": 1
    }
  },
  {
    "id": "icicle",
    "group": "attack",
    "max": 5,
    "extra": 3,
    "req": {
      "frost": 1,
      "frag": 1
    }
  },
  {
    "id": "def",
    "group": "defense",
    "max": 5,
    "extra": 2,
    "req": {}
  },
  {
    "id": "field",
    "group": "attack",
    "max": 5,
    "extra": 3,
    "req": {
      "burn": 2
    }
  },
  {
    "id": "frost",
    "group": "attack",
    "max": 3,
    "extra": 2,
    "req": {
      "slow": 1
    }
  },
  {
    "id": "repair",
    "group": "defense",
    "max": 5,
    "extra": 2,
    "req": {
      "def": 1
    }
  },
  {
    "id": "shield",
    "group": "defense",
    "max": 3,
    "extra": 0,
    "req": {
      "def": 1
    }
  },
  {
    "id": "wallUnlock",
    "group": "defense",
    "max": 1,
    "extra": 0,
    "req": {
      "def": 1
    }
  },
  {
    "id": "wall",
    "group": "defense",
    "max": 5,
    "extra": 2,
    "req": {
      "wallUnlock": 1
    }
  },
  {
    "id": "wallpass",
    "group": "defense",
    "max": 3,
    "extra": 0,
    "req": {
      "wall": 1
    }
  },
  {
    "id": "coinpass",
    "group": "economy",
    "max": 3,
    "extra": 0,
    "req": {
      "wallpass": 1,
      "coin": 1
    }
  },
  {
    "id": "chainbomb",
    "group": "attack",
    "max": 5,
    "extra": 3,
    "req": {
      "bomb": 2
    }
  },
  {
    "id": "auxexpand",
    "group": "attack",
    "max": 1,
    "extra": 0,
    "req": {
      "aux": 1
    }
  },
  {
    "id": "emergency",
    "group": "defense",
    "max": 3,
    "extra": 0,
    "req": {
      "repair": 1
    }
  },
  {
    "id": "heart",
    "group": "economy",
    "max": 5,
    "extra": 2,
    "req": {}
  },
  {
    "id": "wideShield",
    "group": "defense",
    "max": 5,
    "extra": 2,
    "req": {
      "shield": 2
    }
  },
  {
    "id": "coinfountain",
    "group": "economy",
    "max": 5,
    "extra": 0,
    "req": {
      "coinpass": 1
    }
  },
  {
    "id": "wallknock",
    "group": "defense",
    "max": 3,
    "extra": 2,
    "req": {
      "wall": 1,
      "knock": 1
    }
  },
  {
    "id": "wallheal",
    "group": "defense",
    "max": 3,
    "extra": 0,
    "req": {
      "wall": 1,
      "heart": 1
    }
  }
];
const run=function run(nodes){
 const by=Object.fromEntries(nodes.map(n=>[n.id,n])), branches={bomb:["bomb","chainbomb"],fire:["fire","burn","firefrag","field"],ice:["ice","slow","frost","icicle"]};
 const maps=[{area:1,enemies:8,pressure:1.5},{area:1.5,enemies:14,pressure:2.4},{area:2.25,enemies:23,pressure:3.5},{area:3,enemies:36,pressure:5}];
 const scenes=maps.flatMap((m,i)=>[{id:"sparse",density:.5},{id:"normal",density:1},{id:"dense",density:1.7},{id:"boss",density:.35,boss:true}].map(s=>({...m,...s,map:i+1,enemyCount:s.boss?1:Math.max(1,Math.round(m.enemies*s.density))})));
 const initial={attack:.18,rate:.12,size:.10,speed:.10,countScale:0,life:.12,crit:.04,critd:.20,pierce:.35,fragD:.25,fragp:.25,splitBase:.25,splitStep:.10,splitD:.65,splitGen:2,auxRate:.5,auxD:.55,bombD:.45,bombStep:.12,bombRad:1.6,bombInterval:1,chain:.18,burnBase:.20,burnStep:.05,burnTime:2,firefrag:.10,fieldD:.3,fieldArea:2,fieldStep:.15,slowBase:.15,slowStep:.07,frostSlow:.10,frostArea:2,frostStep:.15,slowCap:.5,icicleD:.35,icicleStep:1,def:.05,repair:.006,emergency:.08,emergencyStep:.04,shield:.05,wide:.08,wallBlock:.28,wallHP:.25,wallPass:.15,passReturn:true,wallknock:.12,wallheal:.25,knock:.12,heart:.15,ballCap:160,childCap:240,secondaryCooldown:0};
 const mean=a=>a.reduce((x,y)=>x+y,0)/a.length, rnd=x=>Math.round(x*1000)/1000, dist=(x,[lo,hi])=>Math.max(lo-x,x-hi,0);
 function close(input){const r={...input};function visit(id){for(const [k,v] of Object.entries(by[id].req)){r[k]=Math.max(r[k]||0,v);visit(k)}}for(const id of Object.keys(r))if(r[id]>0)visit(id);return r}
 function depends(id,anc){return Object.keys(by[id].req).some(k=>k===anc||depends(k,anc))}
 function legal(r){return Object.entries(r).every(([k,v])=>by[k]&&Number.isInteger(v)&&v>=0&&v<=by[k].max&&Object.entries(by[k].req).every(([p,n])=>!v||(r[p]||0)>=n))&&Object.values(branches).filter(ids=>ids.some(k=>r[k]>0)).length<=1}
 function evalState(p,base={},bonus={},s){const r=k=>(base[k]||0)+(base[k]>0?(bonus[k]||0):0),has=k=>r(k)>0;
  const density=s.enemies/8/s.area*s.density,crowd=s.boss?0:density;
  const damage=10*(1+p.attack*r("attack")), rate=(1+p.rate*r("rate"))/1.2,n=1+r("count"),life=5*(1+p.life*r("life")),speed=1+p.speed*r("speed"),size=1+p.size*r("size");
  const volleyScale=Math.pow(n,-p.countScale),ballDamage=damage*volleyScale;
  const main0=rate*n*life,contact=.85*(1-Math.exp(-.55*density*speed*size));
  const pass=Math.min(.9,p.wallPass*r("wallpass"));
  const reflect=1+(has("wallUnlock")?.10*(1+p.wallHP*r("wall"))*(p.passReturn?1-pass:1):0)+(has("wideShield")?Math.min(.56,p.wide*r("wideShield"))*.20:0);
  const splitP=has("split")?Math.min(.60,p.splitBase+p.splitStep*(r("split")-1)):0,spawn=splitP*(1-Math.exp(-.35*life*reflect));
  let childFactor=0;for(let g=1;g<=(has("resplit")?p.splitGen:1);g++)childFactor+=(spawn*.55)**g;
  const child0=main0*childFactor,aux0=(has("auxexpand")?4:has("aux")?2:0)*rate*p.auxRate*5;
  const main=Math.min(p.ballCap,main0),aux=Math.min(aux0,Math.max(0,p.ballCap-main)),child=Math.min(child0,Math.max(0,p.ballCap-main-aux)),physical=main+aux+child;
  const hits=(main+child)*contact*reflect,crit=1+Math.min(.85,.05+p.crit*r("crit"))*(.5+p.critd*r("critd")),pierce=1+(s.boss?0:p.pierce*r("pierce")*(1-Math.exp(-crowd)));
  const direct=(main+child*p.splitD)*contact*reflect*ballDamage*crit*pierce+aux*contact*damage*p.auxD;
  const eligibleSecondaryHits=p.secondaryCooldown>0?Math.min(hits,(main+child)/p.secondaryCooldown):hits;
  const fragCount=has("frag")?1+r("frag")+(has("firefrag")?r("firefrag"):0):0,fragEvents=eligibleSecondaryHits*fragCount,fragActive=fragEvents*.65;
  const fragDmg=fragEvents*ballDamage*p.fragD*(s.boss?.10:Math.min(.65,.13*crowd))*(1+(s.boss?0:p.fragp*r("fragp")*(1-Math.exp(-crowd))));
  const bombTicks=has("bomb")?(main+child)/Math.max(.3,p.bombInterval/(1+p.chain*r("chainbomb"))):0,bombReach=1-Math.exp(-.10*density*(p.bombRad*(1+.06*Math.max(0,r("bomb")-1)))**2),bombDmg=bombTicks*bombReach*(1+Math.min(3,crowd*.7))*ballDamage*p.bombD*(1+p.bombStep*Math.max(0,r("bomb")-1));
  const burnTargets=has("fire")?s.enemyCount*(1-Math.exp(-hits*p.burnTime/s.enemyCount)):0,burnDmg=burnTargets*ballDamage*(p.burnBase+p.burnStep*r("burn"));
  const fieldCoverage=has("field")?hits*(1.5+.2*r("field"))*(p.fieldArea+p.fieldStep*r("field"))*.08:0,fieldDmg=has("field")?s.enemyCount*(1-Math.exp(-fieldCoverage/s.enemyCount))*ballDamage*p.fieldD:0;
  const frostCoverage=has("frost")?Math.min(1,hits*(1.5+.2*r("frost"))*(p.frostArea+p.frostStep*r("frost"))*.08/s.enemyCount):0;
  const slow=has("ice")?Math.min(p.slowCap,(p.slowBase+p.slowStep*r("slow"))*(1-Math.exp(-hits*2/s.enemyCount))+p.frostSlow*frostCoverage)*(s.boss?.35:1):0;
  const icicleEvents=has("icicle")?eligibleSecondaryHits*(1+p.icicleStep*r("icicle")):0,icicleActive=icicleEvents*.45,icicleDmg=icicleEvents*ballDamage*p.icicleD*(s.boss?.18:Math.min(.55,.16*crowd));
  const secondary0=fragActive+icicleActive,secondary=Math.min(p.childCap,secondary0),scale=Math.min(1,p.childCap/Math.max(1e-9,secondary0));
  const shock=has("wallknock")?hits*ballDamage*p.wallknock*r("wallknock")*.12*(p.passReturn?1-pass:1):0;
  const dps=direct+(fragDmg+icicleDmg)*scale+bombDmg+burnDmg+fieldDmg+shock;
  const knock=has("knock")?Math.min(.3,p.knock*r("knock")*(1-Math.exp(-hits/s.enemyCount)))*(s.boss?.15:1):0;
  const wall=has("wallUnlock")?Math.min(.75,p.wallBlock*(1+p.wallHP*r("wall")))*(1-.2*Number(p.passReturn)*pass):0,wallRecovery=has("wallheal")?Math.min(.15,p.wallheal*r("wallheal")*.04*(1+p.heart*r("heart"))):0;
  const incoming=s.pressure*(s.boss?1.4:s.density)*(1-slow)*(1-knock)*(1-wall)*(1-wallRecovery)*(1-Math.min(.65,p.def*r("def")))*(1-Math.min(.5,p.shield*r("shield")))*(1-Math.min(.25,p.wide*r("wideShield")*.25));
  const heal=100*p.repair*r("repair")/5+(has("emergency")?100*(p.emergency+p.emergencyStep*(r("emergency")-1))/60:0)+.10*(1+p.heart*r("heart"))*(has("wallheal")?.7:1);
  return {dps,direct,bombDmg,burnDmg,fieldDmg,icicleDmg,fragDmg,shock,slow,knock,incoming,heal,net:Math.max(0,incoming-heal),main,aux,child,physical,secondary,density:physical/s.area,fieldCoverage,frostCoverage,wall,reflect,fragCount,splitP,rate,n,life,speed,size,crit,pierce,bombTicks,suppressed:1-(physical+secondary)/(main0+aux0+child0+secondary0)};
 }
 const specBase={attack:3,rate:3,size:2,speed:2,count:2,life:2,frag:2,split:2,pierce:1};
 const build=(k,lv=2)=>close({...specBase,...(k==="bomb"?{bomb:lv,chainbomb:lv}:k==="fire"?{fire:1,burn:Math.max(2,lv),firefrag:lv,field:lv}:{ice:1,slow:lv,frost:lv,icicle:lv})});
 const ordinary=close({attack:2,rate:2,size:1,speed:1,count:1,life:1,frag:1,split:1});
 function context(id,ctx){const r=close({...ctx,[id]:1});for(const k of Object.keys(r))if(k===id||depends(k,id))delete r[k];return r}
 function gain(p,id,from=0,to=1,metric="dps",filter=()=>true,ctx={}){const r=context(id,ctx),a={...r,[id]:from},b={...r,[id]:to};if(!legal(a)||!legal(b))throw Error("illegal gain "+id);return mean(scenes.filter(filter).map(s=>{const x=evalState(p,a,{},s)[metric],y=evalState(p,b,{},s)[metric];return (y-x)/Math.max(.00001,Math.abs(x))}))}
 function spec(p){return Object.keys(branches).map(k=>mean(scenes.filter(s=>!s.boss).map(s=>evalState(p,build(k),{},s).dps/evalState(p,specBase,{},s).dps)))}
 const rounds=[
 ["공격력",["attack"],[.12,.16,.18,.22],p=>gain(p,"attack"),[.14,.20]],
 ["발사주기",["rate"],[.08,.12,.16,.2],p=>gain(p,"rate"),[.11,.17]],
 ["크기",["size"],[.1,.15,.2,.25],p=>gain(p,"size"),[.08,.16]],
 ["공 속도",["speed"],[.08,.12,.16,.20],p=>gain(p,"speed"),[.07,.15]],
 ["공 개수의 과도한 곱연산",["countScale"],[0,.15,.25,.35,.5],p=>gain(p,"count",1,2),[.25,.40]],
 ["공 수명",["life"],[.08,.10,.14,.18],p=>gain(p,"life"),[.10,.16]],
 ["치명타 확률",["crit"],[.04,.06,.10,.16],p=>gain(p,"crit"),[.035,.07]],
 ["치명타 피해",["critd"],[.2,.3,.4,.5],p=>gain(p,"critd",0,1,"dps",()=>true,{crit:2}),[.035,.08]],
 ["관통",["pierce"],[.25,.4,.55,.7],p=>gain(p,"pierce",0,1,"dps",s=>s.id==="dense"),[.18,.32]],
 ["파편 피해",["fragD"],[.2,.35,.5,.65],p=>gain(p,"frag",0,1,"dps",s=>!s.boss),[.13,.24]],
 ["파편 관통",["fragp"],[.25,.5,.75,1],p=>gain(p,"fragp",0,1,"dps",s=>s.id==="dense",{frag:3}),[.04,.12]],
 ["분열",["splitBase","splitStep"],[[.2,.10],[.35,.08],[.40,.06],[.45,.05]],p=>gain(p,"split",0,1,"physical"),[.15,.28]],
 ["재분열 세대",["splitGen"],[2,3],p=>gain(p,"resplit",0,1,"physical",()=>true,{split:3}),[.035,.16]],
 ["보조포대 발사율",["auxRate"],[.35,.5,.65,.8],p=>gain(p,"aux",0,1,"physical",()=>true,{count:1,life:1}),[.35,.60]],
 ["폭발 특화",["bombD"],[.15,.25,.35,.45],p=>spec(p)[0],[1.35,1.75]],
 ["화염 특화",["burnBase","fieldD"],[[.2,.3],[.35,.6],[.5,.8],[.7,1]],p=>spec(p)[1],[1.35,1.75]],
 ["냉기 특화",["icicleD"],[.25,.35,.5,.65],p=>spec(p)[2],[1.15,1.55]],
 ["가벽 통과와 넉백 충돌",["passReturn"],[true,false],p=>gain(p,"wallpass",0,3,"shock",()=>true,{wallknock:2}),[0,.15]],
 ["방어/회복",["repair","def"],[[.006,.05],[.004,.04],[.003,.04],[.002,.035]],p=>{const r=close({def:5,repair:5,shield:3,wall:5,wallheal:3,emergency:3,wideShield:5});return mean(scenes.filter(s=>s.map===4&&s.id!=="sparse").map(s=>evalState(p,r,{},s).net/evalState(p,{}, {},s).net))},[.12,.35]],
 ["투사체 생성 상한 및 발동 간격",["ballCap","childCap","secondaryCooldown"],[[160,240,0],[160,240,.8],[160,240,1.5],[160,240,2.5],[160,240,3.5],[200,320,1.5],[200,320,2.5]],p=>{const r=close({...build("ice",3),attack:5,rate:5,size:5,speed:5,count:3,life:5,split:3,resplit:1,auxexpand:1,frag:3,icicle:5,pierce:3});const b={rate:2,count:2,life:2,split:1,icicle:3,frag:2};return Math.max(...scenes.map(s=>evalState(p,r,b,s).suppressed))},[0,.025]]
 ];
 let p={...initial},history=[];for(let i=0;i<rounds.length;i++){const [name,keys,options,metric,target]=rounds[i],before=metric(p),old=Object.fromEntries(keys.map(k=>[k,p[k]]));const all=[{params:old,old:true},...options.map(v=>({params:Object.fromEntries(keys.map((k,j)=>[k,keys.length===1?v:v[j]])),old:false}))];for(const c of all){c.value=metric({...p,...c.params});c.penalty=dist(c.value,target)}all.sort((a,b)=>a.penalty-b.penalty||Number(b.old)-Number(a.old)||Math.abs(a.value-mean(target))-Math.abs(b.value-mean(target)));const win=all[0];p={...p,...win.params};history.push({round:i+1,name,before:rnd(before),after:rnd(win.value),target,chosen:win.params,changed:JSON.stringify(old)!==JSON.stringify(win.params),options:all.map(c=>({...c,value:rnd(c.value),penalty:rnd(c.penalty)}))})}
 const audit=[],failures=[];let comparisons=0;for(const n of nodes){const econ=["coin","coinpass","coinfountain"].includes(n.id),tests=[];const k=Object.keys(branches).find(k=>branches[k].includes(n.id));const contexts=[context(n.id,{}),context(n.id,n.group==="attack"?{...ordinary,...(k?build(k):{})}:{def:2,wall:2,repair:1,shield:1})];for(let ci=0;ci<contexts.length;ci++){const ctx=contexts[ci];for(let j=1;j<=n.max+n.extra;j++){const make=v=>({base:{...ctx,[n.id]:Math.min(v,n.max)},bonus:v>n.max?{[n.id]:v-n.max}:{}}),a=make(j-1),b=make(j);if(!legal(a.base)||!legal(b.base))throw Error("invalid "+n.id+" "+JSON.stringify(ctx));const diffs=scenes.map(s=>{const u=evalState(p,a.base,a.bonus,s),v=evalState(p,b.base,b.bonus,s);comparisons++;if(Object.values(v).some(x=>!Number.isFinite(x)))failures.push([n.id,j,s.map,s.id]);return {dps:(v.dps-u.dps)/Math.max(.001,u.dps),density:(v.density-u.density)/Math.max(.001,u.density),incoming:(u.incoming-v.incoming)/Math.max(.001,u.incoming),net:u.net-v.net,slow:v.slow-u.slow,heal:v.heal-u.heal,knock:v.knock-u.knock,secondary:v.secondary-u.secondary,visual:v.n-u.n+v.size-u.size+v.speed-u.speed+v.rate-u.rate+v.fieldCoverage-u.fieldCoverage+v.frostCoverage-u.frostCoverage+v.bombTicks-u.bombTicks}});tests.push({context:ci,step:j<=n.max?"basic":"bonus",level:j<=n.max?j:j-n.max,...Object.fromEntries(Object.keys(diffs[0]).map(k=>[k,rnd(mean(diffs.map(d=>d[k])))])),minDps:rnd(Math.min(...diffs.map(d=>d.dps)))})}}
 audit.push({id:n.id,max:n.max,extra:n.extra,economyExcluded:econ,tests})}
 const fixtures=Object.keys(branches).flatMap(k=>["visual","damage","defense"].map(style=>{const basic=style==="visual"?{attack:1,rate:1,size:1,split:1,frag:1,count:1}:style==="damage"?{attack:3,crit:2,rate:2,size:1}:{attack:1,def:2,wallUnlock:1,repair:1};const b=k==="bomb"?{bomb:1}:k==="fire"?{fire:1}:{ice:1};const middle=close({...basic,...b,rate:Math.max(basic.rate||0,1),size:1,speed:1,count:1,life:1,aux:1,...(style==="defense"?{wall:2,shield:2,wideShield:1}:{frag:2,split:2})});const advanced=close({...middle,...(k==="bomb"?{bomb:3,chainbomb:1}:k==="fire"?{burn:2,firefrag:1,field:1}:{slow:2,frost:1,icicle:1}),attack:3,rate:3,count:2,life:3,split:2,resplit:1,auxexpand:1,...(style==="defense"?{wall:3,wallknock:1,repair:3}:{frag:3,pierce:2})});const late=close({...advanced,attack:5,rate:5,count:3,size:3,speed:3,life:5,split:3,frag:3,...(k==="bomb"?{bomb:5,chainbomb:3}:k==="fire"?{burn:3,firefrag:3,field:3}:{slow:3,frost:3,icicle:3}),...(style==="defense"?{def:5,repair:5,wall:5,wideShield:3,wallknock:3,wallheal:2}:{pierce:3,fragp:2,crit:3,critd:2})});const states=[close(basic),middle,advanced,late];if(states.some(x=>!legal(x)))throw Error("illegal fixture");return {branch:k,style,outcomes:states.map((r,i)=>{const s=scenes.find(x=>x.map===i+1&&x.id==="normal"),v=evalState(p,r,{},s),base=evalState(p,{}, {},s);return {state:r,map:i+1,physical:rnd(v.physical),densityRatio:rnd(v.density/evalState(p,{}, {},scenes[1]).density),secondary:rnd(v.secondary),dps:rnd(v.dps),dpsRatio:rnd(v.dps/base.dps),incoming:rnd(v.incoming),net:rnd(v.net),suppressed:rnd(v.suppressed)}})}}));
 const lowBaseBonus=[];let bonusComparisons=0;for(const n of nodes.filter(n=>n.extra>0)){const ctx=context(n.id,{}),r={...ctx,[n.id]:1};if(!legal(r))throw Error("low base illegal");for(let j=1;j<=n.extra;j++){const diffs=scenes.map(s=>{const a=evalState(p,r,{[n.id]:j-1},s),b=evalState(p,r,{[n.id]:j},s);bonusComparisons++;return {dps:(b.dps-a.dps)/Math.max(.001,a.dps),physical:(b.physical-a.physical)/Math.max(.001,a.physical),secondary:b.secondary-a.secondary,heal:b.heal-a.heal,incoming:a.incoming-b.incoming,visual:b.size-a.size+b.speed-a.speed+b.rate-a.rate+b.n-a.n+b.bombTicks-a.bombTicks+b.fieldCoverage-a.fieldCoverage+b.frostCoverage-a.frostCoverage}});lowBaseBonus.push({id:n.id,base:1,bonus:j,...Object.fromEntries(Object.keys(diffs[0]).map(k=>[k,rnd(mean(diffs.map(d=>d[k])))]))})}}
 const sensitivity=[.7,1,1.3].flatMap(scale=>[.6,1,1.4].map(ds=>{const sample=fixtures.map(f=>{const s={...scenes.find(x=>x.map===4&&x.id==="normal"),area:maps[3].area*scale,density:ds};const v=evalState(p,f.outcomes[3].state,{},s);return v.density/evalState(p,{}, {},scenes[1]).density});return {areaScale:scale,densityScale:ds,min:rnd(Math.min(...sample)),max:rnd(Math.max(...sample))}}));
 const stress=Object.keys(branches).flatMap(k=>scenes.map(s=>{const r=close({...build(k,3),attack:5,rate:5,size:5,speed:5,count:3,life:5,split:3,resplit:1,auxexpand:1,frag:3,pierce:3,...(k==="ice"?{icicle:5}:k==="fire"?{field:5}:{bomb:5,chainbomb:5})});const b={rate:2,count:2,life:2,split:1,frag:2,...(k==="ice"?{icicle:3}:k==="fire"?{field:3}:{chainbomb:3})};return {branch:k,map:s.map,scenario:s.id,suppression:rnd(evalState(p,r,b,s).suppressed)}}));
 return {initial,final:p,history,maps,scenes,audit,lowBaseBonus,fixtures,sensitivity,stress,specialization:{initial:spec(initial).map(rnd),final:spec(p).map(rnd)},validation:{nodes:nodes.length,edges:nodes.reduce((s,n)=>s+Object.keys(n.req).length,0),comparisons,bonusComparisons,failures,rounds:history.length,changedRounds:history.filter(r=>r.changed).length,allFinalFixturesLegal:true},notes:"Analytical expected-value proxy, not gameplay. No total rank, time, currency, map gates, player level, actual collision, FPS. Parameter target bands are provisional; compare only same scenario. Root and prerequisite proposals are design recommendations not simulated acquisition."};
};
console.log(JSON.stringify({nodes,...run(nodes)},null,2));

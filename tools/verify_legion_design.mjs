// Independent source-table oracle. Never regenerate the oracle from runtime JSON.
import {readFileSync} from 'node:fs';
import {resolve, dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
const root=resolve(dirname(fileURLToPath(import.meta.url)),'..');
const read=p=>readFileSync(resolve(root,p),'utf8').replace(/^\uFEFF/,'');
const lines=read('docs/ARKANOID_STAGE_LEGION_DESIGN_V2_1.md').split(/\r?\n/);
const enemies=JSON.parse(read('data/legion/enemies.json'));
const stages=JSON.parse(read('data/legion/stages.json'));
const tiers=JSON.parse(read('tests/legion_tiers.json'));
const errors=[], seenEnemy=new Set(),seenStage=new Set(),seenSegment=new Set(),seenTier=new Set();
const check=(a,b,label)=>{if(JSON.stringify(a)!==JSON.stringify(b))errors.push({label,actual:a,expected:b});};
const mark=(set,k)=>{if(set.has(k))errors.push({duplicate:k});set.add(k);};
const sec=t=>{const [m,s]=t.split(':').map(Number);return m*60+s;};
// User-approved S16 schedule amendment is an independent specification.
const amendment=read('docs/ARKANOID_LEGION_APPROVED_SCHEDULE_V2_1.md');
const amended=new Map();
for(const line of amendment.split(/\r?\n/)){
 const m=line.match(/^\| ([1-5]) \| ([A-Z]) \| (\d+) \| (\d+) \| (\d+) \| (\d+) \| (\d+) \| (\d+) \|$/);
 if(!m)continue;
 const [start,end,interval,requestEnd,repeat,last]=m.slice(3).map(Number);
 mark(new Set(amended.keys()),+m[1]);
 check(start+(repeat-1)*interval,last,'approved last request '+m[1]);
 check(Math.ceil((requestEnd-start)/interval),repeat,'approved repeat '+m[1]);
 check(requestEnd<=end,true,'approved cutoff '+m[1]);
 amended.set(+m[1],{formation:m[2],start,end,interval,requestEnd,repeat,last});
}
check(amended.size,5,'approved S16 timing rows');
const actionSeen=new Set();
// §5.2 explicitly stated action fields, parsed from each source row.
// Three charge variants reuse undecided period/duration values in the
// runtime: keep those fields separately reported, not certified.
function verifyEnemyAction(t,x){
 const id=+t[0],desc=t[7],a=x.action;
 const kind=t[5].includes('탄')||t[5].includes('포격')?'ranged':([27,33,34,39,40,42,46].includes(id)?'support':'melee');
 const expected={attack_kind:kind};
 const put=(key,rx,scale=1)=>{const m=desc.match(rx);if(m)expected[key]=Number(m[1])*scale;};
 put('range',/기준 사거리 (\d+)px/);
 put('shield_ratio',/전방 방패 HP (\d+)%/,0.01);
 put('barrier_ratio',/보호막 HP (\d+)%/,0.01);
 put('charge_period',/(\d+(?:\.\d+)?)초 주기/);
 if([10,43,44,47,49].includes(id))put([10,43].includes(id)?'charge_warning':'warning',/(\d+(?:\.\d+)?)초 예고/);
 put('charge_duration',/(\d+(?:\.\d+)?)초 \d+(?:\.\d+)?배 진격/);
 if([10,13,23,43].includes(id))put('charge_multiplier',/(\d+(?:\.\d+)?)배 (?:진격|접근)/);
 put('rage_threshold',/HP (\d+)% 이하/,0.01);
 put('rage_speed',/이동 (\d+(?:\.\d+)?)배/);
 put('support_period',/(\d+(?:\.\d+)?)초마다/);
 put('radius',/반경 (\d+)px/);
 put('target_limit',/(\d+)명/);
 if(id===26)put('self_heal_ratio',/자기 최대 HP (\d+)%/,0.01);
 if([27,40].includes(id))put('heal_ratio',/HP (\d+)%/,0.01);
 if(id===39)put('grant_barrier',/최대 HP (\d+)%/,0.01);
 put('attack_bonus',/공격 \+(\d+)%/,0.01);
 put('speed_bonus',/이동 \+(\d+)%/,0.01);
 put('damage_reduction',/피해 감소 (\d+)%/,0.01);
 put('shots',/(\d+)발 총 피해/);
 put('volley_scale',/총 피해 (\d+(?:\.\d+)?)배/);
 const candidates={13:['charge_period','charge_warning','charge_duration'],23:['charge_period','charge_warning','charge_duration'],43:['charge_period','charge_duration']}[id]??[];
 for(const [key,value] of Object.entries(expected)){
  if(typeof value==='number'){if(typeof a[key]!=='number'||Math.abs(a[key]-value)>1e-9)errors.push({label:'enemy action '+id+' '+key,actual:a[key],expected:value});}
  else check(a[key],value,'enemy action '+id+' '+key);
 }
 for(const key of Object.keys(a))if(!(key in expected)&&!candidates.includes(key))errors.push({label:'unclassified action field',id,key});
 mark(actionSeen,id);
}
let stage=0, tierTable=false;
for(const line of lines){
 const heading=line.match(/^### S(\d\d) /);if(heading)stage=Number(heading[1]);
 const t=line.split('|').slice(1,-1).map(x=>x.trim());
 if(t[0]==='노드 ID' && t[1]==='T0'){tierTable=true;continue;}
 if(tierTable && t[0]==='지표')tierTable=false;
 if(tierTable&&t.length===9&&/^[A-Za-z][A-Za-z0-9]*$/.test(t[0])&&t.slice(1).every(x=>/^\d+$/.test(x))){
  mark(seenTier,t[0]);check(tiers[t[0]],t.slice(1).map(Number),'tier '+t[0]);
 }
 if(t.length===9&&/^\d\d$/.test(t[0])){
  const x=enemies[Number(t[0])-1];mark(seenEnemy,t[0]);verifyEnemyAction(t,x);
  check([x.id,x.name,x.role,x.resistance,x.hp,x.speed,x.damage,x.attack,x.period,x.behavior,x.first_stage],[+t[0],t[1],t[2],t[3],...t[4].split('/').map(Number),t[5],+t[6],t[7],+t[8]],'enemy '+t[0]);
 }
 if(t.length===10&&/^(봄|여름|가을|겨울)$/.test(t[0])&&/^\d\d$/.test(t[1])){
  const x=stages[+t[1]-1];mark(seenStage,t[1]);
  check([x.name,x.duration,x.hp_scale,x.damage_scale,x.quantity_scale,x.tier,x.expected_count,x.expected_enhanced],[t[2],sec(t[3]),...t[4].split('/').map(Number),+t[5],+t[6].slice(1),+t[7].replaceAll(',',''),+t[8].replaceAll(',','')],'stage '+t[1]);
 }
 if(stage&&t.length===6&&/^[1-5]$/.test(t[0])&&/^\d\d:\d\d–\d\d:\d\d$/.test(t[1])){
  const x=stages[stage-1].segments[+t[0]-1];mark(seenSegment,stage+'/'+t[0]);
  const troops=t[4].split('·').map(v=>{const m=v.trim().match(/^(\d+)@(\d+)([!*~]?)×(\d+)$/);if(!m)throw Error('Unparsed source troop: '+v);return [+m[1],+m[2],['!','~'].includes(m[3]),['!','*'].includes(m[3]),+m[4]];});
  const iv=t[3].match(/(\d+)초\s*\/\s*(\d+)회/);
  const approved=stage===16?amended.get(+t[0]):null;
  const timing=approved?[approved.start,approved.end,approved.formation,approved.interval,approved.repeat]:[...t[1].split('–').map(sec),t[2][0],+iv[1],+iv[2]];
  check(x.request_end??null,approved?.requestEnd??null,'request cutoff '+stage+'/'+t[0]);
  if(approved)check([approved.formation,approved.repeat],[t[2][0],+iv[2]],'amendment preserves formation/repeat '+t[0]);
  check([x.start,x.end,x.formation,x.interval,x.repeat,x.expected_count,x.troops.map(a=>[a.enemy_id,a.size_px,a.once,a.enhanced,a.count])],[...timing,+t[5].replaceAll(',',''),troops],'segment '+stage+'/'+t[0]);
 }
}
check([enemies.length,stages.length,stages.reduce((n,s)=>n+s.segments.length,0),Object.keys(tiers).length],[49,16,80,36],'JSON coverage');
check([seenEnemy.size,seenStage.size,seenSegment.size,seenTier.size,actionSeen.size],[49,16,80,36,49],'source coverage');
// V5 source tables: parse the canonical definition literals and map
// independently from the original plan. No expected values from fixtures.
const v5=read('docs/SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md').split(/\r?\n/);
const def=read('assets/ui/data/skill_definitions.gd');
const constants=Object.fromEntries([...def.matchAll(/^const (BURN_\w+): (?:float|String) = (.+)$/gm)].map(m=>[m[1],JSON.parse(m[2])]));
const nodes=def.split(/\r?\n/).filter(l=>l.trim().startsWith('{"id"')).map(l=>JSON.parse(l.trim().replace(/,\s*$/,'').replace(/preload\("[^"]+"\)/g,'null').replace(/\bBURN_\w+\b/g,k=>JSON.stringify(constants[k]))));
const byId=new Map(nodes.map(n=>[n.id,n]));
const mapText=read('assets/ui/data/skill_map.gd');
const step=Number(mapText.match(/const GRID_STEP := (\d+)/)[1]);
const positions=new Map([...mapText.matchAll(/"([^"]+)": Vector2\((-?\d+), (-?\d+)\)/g)].map(m=>[m[1],[Number(m[2])/step,Number(m[3])/step]]));
const cells=l=>l.split('|').slice(1,-1).map(x=>x.trim());
const tableAfter=predicate=>{
 const i=v5.findIndex(predicate);
 if(i<0)throw Error('Missing V5 source table');
 let j=i+2;const result=[];
 while(j<v5.length&&v5[j].startsWith('|'))result.push(cells(v5[j++]));
 return result;
};
const relationships=tableAfter(l=>l.startsWith('| ID | 이름 | 유형'));
const relSeen=new Set();
const list=s=>s==='없음'?[]:s.split(',').map(x=>x.trim());
for(const t of relationships){
 mark(relSeen,t[0]);const n=byId.get(t[0]);
 if(!n){errors.push({missingV5Node:t[0]});continue;}
 check([n.type,n.req,n.owners,positions.get(t[0])],[t[2],list(t[3]),list(t[4]),[+t[5],+t[6]]],'V5 definition '+t[0]);
}
check([nodes.length,byId.size,positions.size,relSeen.size,nodes.reduce((a,n)=>a+n.req.length,0),nodes.reduce((a,n)=>a+n.owners.length,0)],[39,39,39,39,42,11],'V5 node/relationship coverage');
const numericSeen=new Set();
const firstNumber=x=>{const m=x.replace('−','-').match(/[-+]?\d+(?:\.\d+)?/);if(!m)throw Error('Unparsed V5 numeric '+x);return Number(m[0]);};
for(const [mode,header,count] of [['A','| ID | 기본 효과 Lv.1',18],['P','| ID | 기본값 Lv.0 | 레벨당 변화 | 최대 Lv. | 최대 효과 |',13],['D','| ID | 기본값 Lv.0 | 레벨당 변화 | 최대 Lv. | 최대 효과 |',8]]){
 const section=v5.findIndex(l=>l.startsWith(mode==='A'?'## 8.2':mode==='P'?'## 8.3':'## 8.4'));
 if(section<0)throw Error('Missing V5 numeric section');
 const i=v5.findIndex((l,j)=>j>section&&l.startsWith(header));
 if(i<0)throw Error('Missing V5 numeric header');
 const rows=[];for(let j=i+2;j<v5.length&&v5[j].startsWith('|');j++)rows.push(cells(v5[j]));
 check(rows.length,count,'V5 numeric count '+mode);
 for(const t of rows){
  mark(numericSeen,t[0]);const n=byId.get(t[0]);if(!n){errors.push({missingV5Numeric:t[0]});continue;}
  let base=firstNumber(t[1]),growth=firstNumber(t[2]);
  if(t[1].includes('%'))base/=100;
  if(t[2].includes('%'))growth/=100;
  const expected=[mode,base,growth,+t[3],mode==='A'?+t[4]:0,mode==='A'?firstNumber(t[6]):0];
  const actual=[n.type,n.base,n.growth,n.max,n.extra,n.cd];
  if(actual[0]!==expected[0]||actual.slice(1).some((v,j)=>Math.abs(v-expected[j+1])>1e-9))errors.push({label:'V5 numeric '+t[0],actual,expected});
 }
}
check(numericSeen.size,39,'V5 numeric coverage');
console.log(JSON.stringify({enemyRows:seenEnemy.size,actionRows:actionSeen.size,stageRows:seenStage.size,segmentRows:seenSegment.size,tierRows:seenTier.size,v5NodeRows:relSeen.size,v5NumericRows:numericSeen.size,v5Edges:nodes.reduce((a,n)=>a+n.req.length+n.owners.length,0),errors}));
if(errors.length)process.exitCode=1;else console.log('ARKANOID_LEGION_DESIGN_SOURCE_OK');

// Arkanoid AFI v1: offline planning and scoring; no product writes or process spawning.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
function assert(ok,msg){if(!ok)throw Error(msg)}

function finite(x){return typeof x==="number"&&Number.isFinite(x)}

function close(a,b){return finite(a)&&finite(b)&&Math.abs(a-b)<=1e-6}

function validateDesign(d){
 const weights={reflection:25,barrage:25,growth:20,tension:15,interaction:10,diversity:5};
 const durations=[180,240,300,360,360,480,540,600,600,720,780,900,720,840,900,900];
 assert(d.schema===1&&typeof d.version==="string"&&["UNAPPROVED","APPROVED"].includes(d.calibration),"design identity");
 assert(Array.isArray(d.stages)&&d.stages.length===16,"16 stages required");
 const ids=new Set();
 for(const [i,s] of d.stages.entries()){
  assert(s.id===i+1&&s.duration===durations[i]&&s.season===["spring","summer","autumn","winter"][Math.floor(i/4)],"locked stage "+(i+1));
  assert(Number.isInteger(s.tier)&&s.tier>=0&&s.tier<=7&&Number.isInteger(s.expected_count)&&s.expected_count>0&&Number.isInteger(s.expected_enhanced)&&s.expected_enhanced>=0&&s.expected_enhanced<=s.expected_count,"stage counts");
 }
 assert(d.groups.length===6&&new Set(d.groups.map(g=>g.id)).size===6,"six unique groups");
 for(const g of d.groups){
  assert(weights[g.id]===g.weight,"group weight "+g.id);
  assert(g.metrics.reduce((a,m)=>a+m.points,0)===g.weight,"subweights "+g.id);
  for(const m of g.metrics){
   assert(!ids.has(m.id)&&Number.isInteger(m.points)&&m.points>0&&["stage","campaign"].includes(m.scope)&&typeof m.unit==="string","metric definition "+m.id);ids.add(m.id);
   if(m.targets!==null){
    if(m.scope==="campaign")metricScore(0,m.targets);
    else for(const season of ["spring","summer","autumn","winter"])metricScore(0,m.targets[season]);
   }
   if(d.calibration==="APPROVED")assert(m.targets!==null,"approved design missing target "+m.id);
  }
 }
 assert(ids.size===27,"27 metrics required");return true;
}

function metricScore(x,t){
 assert(finite(x)&&t&&typeof t==="object","invalid raw metric or target");
 if(t.kind==="band"){
  const {min,lower,upper,max}=t;
  assert([min,lower,upper,max].every(finite)&&min<lower&&lower<=upper&&upper<max,"invalid band");
  return x<=min||x>=max?0:x<lower?100*(x-min)/(lower-min):x<=upper?100:100*(max-x)/(max-upper);
 }
 if(t.kind==="higher"||t.kind==="lower"){
  const {bad,good}=t;assert(finite(bad)&&finite(good)&&(t.kind==="higher"?good>bad:good<bad),"invalid monotone target");
  return 100*Math.max(0,Math.min(1,(x-bad)/(good-bad)));
 }
 throw Error("unknown target kind");
}

function planPilot(d){
 validateDesign(d);const p=d.pilot;let cases=[];
 for(const stage of p.stages)for(const seed of p.seeds)for(const aim of p.existing_aim_policies){
  const s=d.stages.find(s=>s.id===stage);assert(s&&Number.isInteger(seed)&&seed>=0&&["legacy","lead","lead-threat","skill-aware"].includes(aim),"invalid pilot");
  cases.push({stage,seed,tier:s.tier,policy:p.policy,aim_policy:aim,upgrade_policy:"none",element_policy:"mixed",loadout:"",group:"afi-existing-aim-pilot"});
 }
 assert(cases.length===36&&new Set(cases.map(c=>JSON.stringify(c))).size===cases.length,"pilot matrix must contain 36 unique cases");return cases;
}

function auditReport(d,r){
 validateDesign(d);assert(r&&Array.isArray(r.rows)&&typeof r.guard==="string"&&typeof r.signature==="string"&&typeof r.engine==="string","historical report identity");
 const totals={planned:r.rows.length,completed:0,wins:0,losses:0,errors:0,pending:0,full_entry:0};const seen=new Set(),byStage={};
 for(const row of r.rows){
  assert(typeof row.case_key==="string"&&!seen.has(row.case_key),"duplicate/missing case key");seen.add(row.case_key);
  const s=d.stages.find(s=>s.id===row.stage);assert(s,"unknown stage");
  if(row.status==="ERROR"){totals.errors++;continue}if(row.status==="PENDING"){totals.pending++;continue}
  assert(row.status==="COMPLETED"&&typeof row.won==="boolean"&&typeof row.full_entry==="boolean","invalid completed row");
  assert(finite(row.seconds)&&row.seconds>=0&&row.seconds<=s.duration+1e-6&&close(row.progress,row.seconds/s.duration),"duration/progress mismatch");
  assert(["requested","entered","missed","not_due","kills"].every(k=>Number.isInteger(row[k])&&row[k]>=0),"invalid counts");
  assert(row.requested===row.entered+row.missed&&row.requested+row.not_due===s.expected_count,"entry accounting");
  assert(close(row.planned_entry_rate,row.entered/s.expected_count),"planned entry ratio");
  if(row.won)assert(close(row.seconds,s.duration)&&row.hp_end_ratio>0,"win contract");
  else assert(close(row.hp_end_ratio,0),"defeat HP contract");
  if(row.full_entry)assert(row.entered===s.expected_count&&row.missed===0&&row.not_due===0,"entry contract");
  totals.completed++;totals[row.won?"wins":"losses"]++;if(row.full_entry)totals.full_entry++;
  const b=byStage[row.stage]??={cases:0,wins:0,full_entry:0,progress_sum:0,entry_sum:0};
  b.cases++;b.wins+=Number(row.won);b.full_entry+=Number(row.full_entry);b.progress_sum+=row.progress;b.entry_sum+=row.planned_entry_rate;
 }
 for(const [k,v] of Object.entries(totals))assert(r[k]===v,"report total mismatch "+k);
 const stageStats=Object.entries(byStage).map(([stage,b])=>({stage:Number(stage),cases:b.cases,wins:b.wins,full_entry:b.full_entry,mean_progress:b.progress_sum/b.cases,mean_planned_entry:b.entry_sum/b.cases}));
 return {schema:1,source_kind:"HISTORICAL_REPORT",signature:r.signature,guard:r.guard,engine:r.engine,scope:r.suite,totals,stageStats,AFI:null,ABI:null,API:null,score_status:"NOT_MEASURED",reason:"Historical aggregate lacks full AFI metrics, calibrated targets and campaign/economy evidence. Summary accounting checked; raw log hashes and current engine parity not revalidated.",missing_metrics:d.groups.flatMap(g=>g.metrics.map(m=>m.id))};
}

function scoreAFI(d,b){
 validateDesign(d);
 assert(b&&b.schema===1&&b.design_version===d.version&&typeof b.protocol_id==="string"&&b.protocol_id.length>0&&typeof b.source_signature==="string"&&b.source_signature.length>0,"measurement identity");
 assert(b.source_kind==="ENGINE_MEASURED","only actual engine evidence may be scored");
 assert(b.metrics&&typeof b.metrics==="object"&&!Array.isArray(b.metrics),"metrics required");
 const expected=new Set(d.groups.flatMap(g=>g.metrics.map(m=>m.id)));
 for(const key of Object.keys(b.metrics))assert(expected.has(key),"unknown metric "+key);
 const missing=[],groups=[];
 let sum=0;
 function read(m){
  if(!m||m.status!=="MEASURED"||m.coverage!=="FULL"||!finite(m.value)||typeof m.evidence_id!=="string"||!m.evidence_id.trim())return null;
  return m.value;
 }
 for(const g of d.groups){
  let earned=0,available=0;const detail=[];
  for(const m of g.metrics){
   const measurement=b.metrics[m.id];let q=null,reason=null;
   if(m.targets===null)reason="TARGET_NOT_CALIBRATED";
   else if(m.scope==="campaign"){
    const value=read(measurement);if(value===null)reason="MISSING_OR_INCOMPLETE_CAMPAIGN_EVIDENCE";else q=metricScore(value,m.targets);
   }else{
    const values=[];for(const stage of d.stages){const v=read(measurement?.stages?.[String(stage.id)]);if(v===null)break;values.push(metricScore(v,m.targets[stage.season]));}
    if(values.length!==16)reason="MISSING_OR_INCOMPLETE_STAGE_EVIDENCE";else q=values.reduce((a,x)=>a+x,0)/16;
   }
   if(q===null){missing.push({metric:m.id,reason});detail.push({metric:m.id,q:null,points:null,reason});}
   else{available+=m.points;earned+=m.points*q/100;detail.push({metric:m.id,q,points:m.points*q/100});}
  }
  groups.push({id:g.id,weight:g.weight,covered_points:available,earned_points:available===g.weight?earned:null,detail});sum+=earned;
 }
 const complete=missing.length===0;
 const eligible=b.gates?.contract==="PASS"&&b.gates?.accounting==="PASS"&&b.gates?.observation==="PASS"&&b.gates?.entry==="PASS"&&b.gates?.performance==="PASS"&&b.gates?.balance==="PASS";
 return {schema:1,design_version:d.version,protocol_id:b.protocol_id,source_signature:b.source_signature,status:b.test_fixture?"TEST_ONLY":!complete?"NOT_MEASURED":d.calibration!=="APPROVED"?"PROVISIONAL":!eligible?"MEASURED_INELIGIBLE":"MEASURED_ELIGIBLE",AFI:complete?sum:null,covered_points:groups.reduce((a,g)=>a+g.covered_points,0),groups,missing,promotion_allowed:false,eligible:!b.test_fixture&&complete&&d.calibration==="APPROVED"&&eligible};
}

function selfTest(d){
 let passed=0;function ok(c,m){assert(c,m);passed++}function rejects(f,m){let failed=false;try{f()}catch{failed=true}ok(failed,m)}
 ok(validateDesign(d),"design");
 const band={kind:"band",min:0,lower:2,upper:4,max:6};
 ok(metricScore(0,band)===0&&metricScore(1,band)===50&&metricScore(3,band)===100&&metricScore(5,band)===50&&metricScore(6,band)===0,"band endpoints");
 ok(metricScore(2,{kind:"higher",bad:0,good:4})===50&&metricScore(2,{kind:"lower",bad:4,good:0})===50,"monotone");
 rejects(()=>metricScore(1,{kind:"band",min:0,lower:0,upper:2,max:3}),"invalid band");
 rejects(()=>metricScore(NaN,band),"NaN rejected");
 ok(planPilot(d).length===36,"36 pilot cases");
 let changed=JSON.parse(JSON.stringify(d));changed.groups[0].weight=24;rejects(()=>validateDesign(changed),"weight lock");
 changed=JSON.parse(JSON.stringify(d));changed.stages[15].duration=901;rejects(()=>validateDesign(changed),"duration lock");
 const b={schema:1,design_version:d.version,protocol_id:"synthetic-test",source_signature:"synthetic-test",source_kind:"ENGINE_MEASURED",test_fixture:true,metrics:{}};
 ok(scoreAFI(d,b).AFI===null,"uncalibrated does not score");
 rejects(()=>scoreAFI(d,{...b,source_kind:"PREDICTED"}),"predictions rejected");
 changed=JSON.parse(JSON.stringify(d));changed.calibration="APPROVED";const targets={kind:"higher",bad:0,good:1},measured={status:"MEASURED",coverage:"FULL",value:1,evidence_id:"synthetic"};
 for(const g of changed.groups)for(const m of g.metrics){
  m.targets=m.scope==="campaign"?targets:Object.fromEntries(["spring","summer","autumn","winter"].map(s=>[s,targets]));
  b.metrics[m.id]=m.scope==="campaign"?{...measured}:{stages:Object.fromEntries(changed.stages.map(s=>[s.id,{...measured}]))};
 }
 ok(close(scoreAFI(changed,b).AFI,100)&&scoreAFI(changed,b).status==="TEST_ONLY","full synthetic score");
 b.metrics.reflected_damage_share.stages["16"].coverage="PARTIAL";ok(scoreAFI(changed,b).AFI===null&&scoreAFI(changed,b).covered_points===93,"missing stage prevents AFI");
 b.metrics.reflected_damage_share.stages["16"].coverage="FULL";b.metrics.investment_efficiency.value=0;ok(close(scoreAFI(changed,b).AFI,97),"weighted contribution");
 ok(!scoreAFI(changed,b).eligible,"fixture cannot promote");
 return {passed,failed:0,scope:"pure-function synthetic tests; no Godot execution"};
}
export {validateDesign,metricScore,planPilot,auditReport,scoreAFI,selfTest};
function main(){
 const [cmd,input]=process.argv.slice(2);
 const here=path.dirname(fileURLToPath(import.meta.url));
 const read=p=>JSON.parse(fs.readFileSync(p,'utf8').replace(/^\uFEFF/,''));
 const d=read(path.join(here,'design_targets.json'));
 let out;
 if(cmd==='selftest')out=selfTest(d);
 else if(cmd==='plan')out=planPilot(d);
 else if(cmd==='audit'&&input)out=auditReport(d,read(input));
 else if(cmd==='score'&&input)out=scoreAFI(d,read(input));
 else throw Error('Usage: node afi_contract.mjs selftest|plan|audit REPORT.json|score MEASUREMENTS.json');
 console.log(JSON.stringify(out,null,2));
}
if(process.argv[1]&&pathToFileURL(path.resolve(process.argv[1])).href===import.meta.url){try{main()}catch(e){console.error(e.message);process.exitCode=1}}

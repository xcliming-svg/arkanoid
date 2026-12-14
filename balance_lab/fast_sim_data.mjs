export async function loadFastDataset(read,root,createModel,limit=0,verifyFiles=null) {
 const join=(...parts)=>parts.join("/"), readJSON=async p=>JSON.parse((await read(p)).replace(/^\uFEFF/,""));
 const [stages,enemies,skillText,tiers,...fieldTexts]=await Promise.all([readJSON(join(root,"data/legion/stages.json")),readJSON(join(root,"data/legion/enemies.json")),read(join(root,"assets/ui/data/skill_definitions.gd")),readJSON(join(root,"tests/legion_tiers.json")),...["spring","summer","autumn","winter"].map(s=>read(join(root,"data/battlefields",s+".tres")))]);
 const parseSkills=skillText=>skillText.split(/\r?\n/).filter(l=>/^\s*\{"id":/.test(l)).map(l=>JSON.parse(l.trim().replace(/,\s*"artwork":.*$/,"}").replace(/\bBURN_TICK_INTERVAL\b/g,"0.5").replace(/\bBURN_TICK_DAMAGE_SCALE\b/g,"0.19").replace(/\bBURN_REFRESH_RULE\b/g,'"nonstacking"')));
 const skills=parseSkills(skillText);
 if(skills.length!==39||Object.keys(tiers).length!==36||enemies.length!==49||stages.length!==16)throw Error("unexpected catalog count");
 const fields=Object.fromEntries(["spring","summer","autumn","winter"].map((s,i)=>[s,{width:Number(fieldTexts[i].match(/world_size\s*=\s*Vector2i\((\d+),/)[1]),height:Number(fieldTexts[i].match(/world_size\s*=\s*Vector2i\(\d+,\s*(\d+)\)/)[1]),wall:Number(fieldTexts[i].match(/wall_top\s*=\s*(\d+)/)[1])}]));
 const model=createModel(stages,enemies,skills,tiers,fields);
 const work=join(root,"build/legion/balance_lab/tuning-v2.1-continuation");
 const baseGuard="68D77518F71A3B24A46BB4A6A36C66AD62DE63317759AD336825712AA62CCDF1";
 const baseSignature="E9678810F0D966FC947F1A5A3C3C6BAE6C8E284396857C6755BFD506B773A783";
 const baseline=await readJSON(join(root,"build/legion/balance_lab/runs",baseGuard,"representative.report.json"));
 if(baseline.guard!==baseGuard||baseline.signature!==baseSignature||baseline.completed!==120||baseline.errors!==0)throw Error("baseline report identity");
 const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
 // Numeric decimal serialization of a patch may differ by one ULP from GDScript.
 // Compare full structured skill definitions, permitting only numerical roundoff.
 function sameSkill(a,b){
  if(typeof a==="number"&&typeof b==="number")return Number.isFinite(a)&&Number.isFinite(b)&&Math.abs(a-b)<=1e-12*Math.max(1,Math.abs(a),Math.abs(b));
  if(a===b)return true;
  if(!a||!b||typeof a!=="object"||typeof b!=="object"||Array.isArray(a)!==Array.isArray(b))return false;
  const ak=Object.keys(a),bk=Object.keys(b);return ak.length===bk.length&&ak.every(k=>Object.hasOwn(b,k)&&sameSkill(a[k],b[k]));
 }
 if(!same(stages,baseline.stage_snapshot)||!same(enemies,baseline.enemy_snapshot))throw Error("source differs from historical baseline; refuse training");
 const critical=["assets/ui/data/skill_definitions.gd","tests/legion_tiers.json","scripts/legion/legion_catalog.gd","scripts/legion/spawn_schedule.gd","scripts/legion/spawn_director.gd","scripts/legion/battle_runtime.gd","scripts/legion/enemy_field.gd","scripts/legion/enemy_state.gd","scripts/session/phase6_model.gd","tests/legion_campaign_runner.gd","data/legion/stages.json","data/legion/enemies.json",...["spring","summer","autumn","winter"].map(x=>"data/battlefields/"+x+".tres")];
 if(verifyFiles)await verifyFiles(root,baseline.fingerprint,critical);
 model.add("baseline",baseline.rows,[]);
 const rank=await readJSON(join(work,"ranking.json")), hist=await readJSON(join(work,"round-history.json"));
 const entries=[...rank],missingFocus=[];
 for(const r of hist.filter(x=>x.round>=5)){try{entries.push(...await readJSON(join(work,`adaptive-${r.round}-focus-scores.json`)));}catch(e){missingFocus.push({round:r.round,error:String(e)});}}
 const unique=new Map();
 for(const r of entries)if(r.patch&&r.report&&!unique.has(r.name))unique.set(r.name,r);
 let items=[...unique.values()];
 if(limit>0){const chosen=new Map();for(const r of [...hist.map(x=>x.best),...rank.slice(0,5),...items.filter(x=>/^r[567]-/.test(x.name)).slice(0,8)])if(r?.patch)chosen.set(r.name,r);items=[...chosen.values()].slice(0,limit);}
 const seen=new Set(),accepted=[],rejected=[];
 for(let i=0;i<items.length;i+=6){
  const batch=await Promise.all(items.slice(i,i+6).map(async r=>{try{return {r,p:await readJSON(r.patch),report:await readJSON(r.report)};}catch(e){return {r,error:String(e)};}}));
  for(const x of batch){
   try{
    if(x.error)throw Error(x.error);
    const {r,p,report}=x;
    if(p.baseline_signature!==baseSignature||p.baseline_guard!==baseGuard||report.completed!==report.planned||report.errors!==0||report.pending!==0||report.rows.length!==report.completed||report.engine!==baseline.engine||report.fingerprint?.guard!==report.guard||report.fingerprint?.signature!==report.signature)throw Error("unverified or different baseline");
    const key=JSON.stringify(p.changes.map(c=>[c.table,String(c.id),c.field,c.after]).sort((a,b)=>JSON.stringify(a).localeCompare(JSON.stringify(b))));
    if(seen.has(key))continue;
    const c=model.config(p.changes);
    for(const table of ["stages","enemies"]){
     const snap=report[table==="stages"?"stage_snapshot":"enemy_snapshot"];
     if(!snap||snap.length!==Object.keys(c[table]).length)throw Error("snapshot missing");
     for(const row of snap){for(const field of (table==="stages"?["hp_scale","damage_scale","duration","expected_count","expected_enhanced"]:["hp","damage","speed","period"])){if(Math.abs(row[field]-c[table][row.id][field])>1e-7*Math.max(1,Math.abs(row[field])))throw Error("snapshot mismatch");}}
    }
    if(verifyFiles){
     if(!r.dest)throw Error("candidate directory missing");
     await verifyFiles(r.dest,report.fingerprint,critical);
     const candidateSkills=parseSkills(await read(join(r.dest,"assets/ui/data/skill_definitions.gd")));
     if(candidateSkills.length!==skills.length)throw Error("candidate skill catalog mismatch");
     for(const sk of candidateSkills){const expected=c.skills[sk.id];if(!expected||!sameSkill(sk,expected))throw Error("candidate skill snapshot differs "+sk.id);}
    }
    model.add(r.name,report.rows,p.changes);seen.add(key);accepted.push({name:r.name,patch:r.patch,report:r.report,changes:p.changes,cases:report.rows.length});
   }catch(e){rejected.push({name:x.r.name,error:String(e)});}
  }
 }
 return {model,stages,rank,accepted,rejected,baseGuard,baseSignature,baselineRows:baseline.rows.length,missingFocus,sourceHashChecked:!!verifyFiles};
}

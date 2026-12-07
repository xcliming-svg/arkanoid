// Resumable foreground acceptance. Never commits, pushes, overwrites evidence or starts a background task.
// Invoke this identical command repeatedly until RQ_FINISH_COMPLETE or RQ_FINISH_FAILED.
import {existsSync,readFileSync,writeFileSync,renameSync,mkdirSync,readdirSync,cpSync,statSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
import {createHash} from 'node:crypto';
const project=fileURLToPath(new URL('../../',import.meta.url));
const godot=process.argv[2];
if(!godot||process.argv.length!==3||!existsSync(godot))throw Error('Pass approved Godot console executable');
const base=join(project,'build/ui_rendering_quality'),before=join(base,'before'),stage='after_retry1',after=join(base,stage),batch=join(after,'finish_batch'),matrix=join(after,'matrix');
const stateFile=join(batch,'state.json'),fixture=join(matrix,'web_fixture_project'),exp=join(matrix,'web_fixture_export');
const read=p=>JSON.parse(readFileSync(p,'utf8'));
function git(args){const r=spawnSync('git',args,{cwd:project,encoding:'utf8',timeout:10000});if(r.error||r.status!==0)throw Error('Git guard failed '+args.join(' '));return r.stdout.trim();}
if(git(['rev-parse','HEAD'])!=='0fba4c88469ac7692bb61f237dfb1d4d346338e7')throw Error('Baseline HEAD changed');
git(['diff','--cached','--quiet']);git(['diff','--check']);
const productHash=createHash('sha256');
function hashTree(path){const full=join(project,path);if(statSync(full).isDirectory()){for(const n of readdirSync(full).sort())hashTree(join(path,n));}else{productHash.update(path);productHash.update(readFileSync(full));}}
for(const p of ['assets','scripts','scenes','project.godot','export_presets.cfg'])hashTree(p);
const fingerprint=productHash.digest('hex');
mkdirSync(batch,{recursive:true});
mkdirSync(join(after,'measurements'),{recursive:true});
const state=existsSync(stateFile)?read(stateFile):{schema:1,product:fingerprint,results:{}};
if(state.product!==fingerprint)throw Error('Product changed since batch started; preserve evidence and review');
function save(){const tmp=stateFile+'.tmp';writeFileSync(tmp,JSON.stringify(state,null,2));renameSync(tmp,stateFile);}
const jobs=[];
const job=(name,cost,exe,args,marker,opts={})=>jobs.push({name,cost,exe,args,marker,...opts});
const node=process.execPath;
const n=(name,cost,script,args,marker,opts={})=>job(name,cost,node,['tools/ui/'+script,...args],marker,opts);
const g=(name,cost,args,marker,opts={})=>job(name,cost,godot,args,marker,opts);
const sizes=['853x480','1024x576','1280x720','1920x1080','2048x1152','1024x768'];
// Re-run actual final-revision acceptance after the imported center gap fix.
const qaEnv={ARKANOID_UI_QA_LOOP:'rendering_after_retry1'};
for(const [name,args,marker] of [
 ['source_generated',['tools/ui/generate_guiassets.mjs','--check'],/GUIASSETS_GENERATOR_OK/],
 ['source_independent',['tools/ui/generate_guiassets.mjs','--check-source'],/GUIASSETS_GENERATOR_OK/],
 ['tokens',['tools/ui/generate_tokens.mjs','--check'],/ARKANOID_PHASE6_TOKENS_OK/]
])job(name,6,node,args,marker);
g('product_import',15,['--headless','--path','.','--import'],/Godot Engine/);
g('product_startup',5,['--headless','--path','.','--quit-after','10'],/ARKANOID_SETUP_READY/,{deps:['product_import']});
g('product_model',10,['--headless','--path','.','--script','res://tests/ui/phase6_model_runner.gd'],/ARKANOID_PHASE6_MODEL_OK/,{deps:['product_import']});
g('product_foundation',10,['--headless','--path','.','--script','res://tests/foundation_runner.gd'],/ARKANOID_FOUNDATION_OK/,{deps:['product_import']});
g('product_native',40,['--path','.','--script','res://tests/ui/phase6_native_runner.gd'],/ARKANOID_PHASE6_NATIVE_OK/,{deps:['product_import'],env:qaEnv,outputs:[join(after,'native')]});
n('product_hud',6,'rendering_pixel_probe.mjs',[stage],/RENDERING_PROBE_OK/,{deps:['product_native'],outputs:[join(after,'measurements/native_probe.json')]});
g('product_legacy',15,['--path','.','--script','res://tests/native_ui_runner.gd'],/ARKANOID_NATIVE_UI_OK/,{deps:['product_import'],env:qaEnv,outputs:[join(after,'legacy_native')]});
const productExport=join(after,'export'),pack=join(productExport,'index.pck'),packCheck=join(after,'pack_check');
jobs.push({name:'product_export_dir',cost:1,action:()=>{if(existsSync(productExport))throw Error('Existing export');mkdirSync(productExport,{recursive:true});}});
g('product_export',15,['--headless','--path','.','--export-release','Web',join(productExport,'index.html')],/Godot Engine/,{deps:['product_import','product_export_dir'],validate:()=>{for(const f of ['index.html','index.wasm','index.pck'])if(statSync(join(productExport,f)).size<=0)throw Error('Empty export');}});
g('pack_startup',5,['--headless','--main-pack',pack,'--quit-after','10'],/ARKANOID_SETUP_READY/,{deps:['product_export']});
jobs.push({name:'pack_fixture',cost:1,action:()=>{if(existsSync(packCheck))throw Error('Existing pack check');mkdirSync(packCheck);cpSync(join(project,'tools/check_pack.gd'),join(packCheck,'check_pack.gd'));writeFileSync(join(packCheck,'project.godot'),'config_version=5\n',{flag:'wx'});},deps:['product_export']});
g('pack_isolation',5,['--headless','--path',packCheck,'--script','res://check_pack.gd','--',pack],/ARKANOID_PACK_ISOLATION_OK/,{deps:['pack_fixture']});
job('product_web',85,node,['tools/web_qa.mjs'],/ARKANOID_WEB_QA_OK/,{deps:['product_export','product_native'],env:{ARKANOID_UI_WEB_BUILD:'ui_rendering_quality/'+stage+'/export',ARKANOID_UI_GEOMETRY:join(after,'native/assertions.json')},outputs:[join(after,'web')]});
const na=native('applied',18,15);
n('native_nominal',8,'rendering_quality_candidate_probe.mjs',['native','applied',stage],/RQ_CANDIDATE_PROBE_DONE rows=30 failures=\d+/,{deps:[na],outputs:[join(matrix,'native/applied/split_frame_pixel_results.json')],allowedExit:[0,1],validate:()=>{const x=read(join(matrix,'native/applied/split_frame_pixel_results.json'));if(x.checks.length!==30||x.checks.some(r=>r.affected!==0))throw Error('Native interior');}});
n('native_raster',8,'rendering_quality_raster_probe.mjs',['native',stage],/RQ_RASTER_PROBE_DONE rows=30 failures=0/,{deps:['native_nominal'],outputs:[join(matrix,'native/applied/raster_geometry_results.json')]});
n('native_assets',8,'rendering_quality_asset_probe.mjs',[stage,'native','applied'],/RQ_ASSET_PROBE_OK rows=312/,{deps:[na],outputs:[join(matrix,'native/applied/asset_pixel_results.json')]});
n('native_preservation',8,'rendering_quality_preservation_probe.mjs',['native',stage],/RQ_PRESERVATION_DONE rows=312 failures=0/,{deps:[na],outputs:[join(matrix,'native/applied/preservation_results.json')]});
jobs.push({name:'fixture_copy',cost:8,action:()=>{
 if(existsSync(fixture)||existsSync(exp))throw Error('Existing fixture evidence');
 mkdirSync(fixture,{recursive:true});mkdirSync(exp,{recursive:true});
 for(const d of ['assets','scripts','scenes','tests'])cpSync(join(project,d),join(fixture,d),{recursive:true,errorOnExist:true,force:false});
 for(const f of ['project.godot','export_presets.cfg'])cpSync(join(before,'matrix/web_fixture_project_retry2',f),join(fixture,f),{errorOnExist:true,force:false});
},deps:[]});
g('fixture_import',15,['--headless','--path',fixture,'--import'],/Godot Engine/,{deps:['fixture_copy']});
g('fixture_export',12,['--headless','--path',fixture,'--export-release','Web',join(exp,'index.html')],/Godot Engine/,{deps:['fixture_import'],validate:()=>{for(const f of ['index.html','index.wasm','index.pck'])if(statSync(join(exp,f)).size<=0)throw Error('Empty fixture export '+f);}});
function web(stage,group,res,sizeCount){
 const key=stage+'_web_'+group+(res?'_'+res:'');
 const d=join(base,stage,'matrix/web',group+(res?'_'+res:''));
 const count=sizeCount;
 n(key,group==='roles'?70:group==='product'?85:group==='tree_input'?45:45,'rendering_quality_matrix_web.mjs',[stage,group,...(res?[res]:[])],new RegExp('RQ_WEB_MATRIX_OK '+group+' captures='+count+' states_not_run='+(group==='roles'?'[0-9]+':'0')+'(?:\\s|$)'),{
  deps:stage==='before'?[]:['fixture_export'],outputs:[d],
  env:{ARKANOID_RQ_FIXTURE_EXPORT:stage==='before'?'web_fixture_export_retry2':'web_fixture_export',ARKANOID_RQ_RUN_TAG:''},
  validate:()=>{
   const files=readdirSync(d),c=read(join(d,'console.json'));
   if(c.captures!==count||c.failures!==0||c.errors.length||files.filter(x=>x.endsWith('.png')).length!==count||files.filter(x=>x.endsWith('.metrics.json')).length!==count)throw Error('Incomplete browser evidence '+key);
   for(const s of c.statesNotRun??[])if(group!=='roles'||!/_roles_(HSlider|VScrollBar)_pressed$/.test(s.capture))throw Error('Unexpected NOT_RUN '+s.capture);
   for(const f of files.filter(x=>x.endsWith('.png')))if(!existsSync(join(d,f.replace(/\.png$/,'.metrics.json'))))throw Error('Missing metadata '+f);
  }
 });return key;
}
const applied=web(stage,'applied',null,18);
n('web_nominal',8,'rendering_quality_candidate_probe.mjs',['web','applied',stage],/RQ_CANDIDATE_PROBE_DONE rows=30 failures=\d+/,{deps:[applied],outputs:[join(matrix,'web/applied/split_frame_pixel_results.json')],allowedExit:[0,1],validate:()=>{
 const x=read(join(matrix,'web/applied/split_frame_pixel_results.json'));
 if(x.checks.length!==30||x.checks.some(r=>r.affected!==0))throw Error('Strict Web interior failed');
}});
n('web_raster',8,'rendering_quality_raster_probe.mjs',['web',stage],/RQ_RASTER_PROBE_DONE rows=30 failures=0/,{deps:['web_nominal'],outputs:[join(matrix,'web/applied/raster_geometry_results.json')]});
n('web_asset_pixels',12,'rendering_quality_asset_probe.mjs',[stage,'web','applied'],/RQ_ASSET_PROBE_OK rows=312/,{deps:[applied],outputs:[join(matrix,'web/applied/asset_pixel_results.json')]});
n('web_preservation',8,'rendering_quality_preservation_probe.mjs',['web',stage],/RQ_PRESERVATION_DONE rows=312 failures=0/,{deps:[applied],outputs:[join(matrix,'web/applied/preservation_results.json')]});
function native(group,count,cost){
 const d=join(matrix,'native',group),name='after_native_'+group;
 g(name,cost,['--path','.','--script','res://tests/ui/rendering_quality_matrix_runner.gd','--',stage,group],new RegExp('RQ_MATRIX_OK group='+group+' captures='+count+'(?:\\s|$)'),{deps:['product_import'],outputs:[d],validate:body=>{
  const f=readdirSync(d);if(f.filter(x=>x.endsWith('.png')).length!==count||f.filter(x=>x.endsWith('.metrics.json')).length!==count||/RQ_MATRIX_STATE_FAIL/.test(body))throw Error('Incomplete Native matrix '+group);
  for(const line of body.split(/\r?\n/).filter(s=>s.includes('RQ_MATRIX_STATE_NOT_RUN')))if(group!=='roles'||!/_roles_(HSlider|VScrollBar)_pressed\b/.test(line))throw Error('Unexpected Native NOT_RUN');
 }});return name;
}
native('product',60,40);native('tree_input',96,50);
const nr=native('roles',204,75);
n('native_ranges',8,'rendering_quality_range_state_probe.mjs',['native','roles',stage],/RQ_RANGE_STATE_DONE rows=12 failures=0/,{deps:[nr],outputs:[join(matrix,'native/roles/range_state_results.json')]});
const wp=web(stage,'product',null,60);
n('web_hud',8,'rendering_quality_hud_web_probe.mjs',[stage],/RQ_WEB_HUD_DONE rows=12 failures=0/,{deps:[wp],outputs:[join(after,'measurements/web_hud_matrix.json')]});
for(const size of sizes)web(stage,'tree_input',size,16);
for(const stage of ['after_retry1']){
 const deps=sizes.map(size=>web(stage,'roles',size,34));
 n(stage+'_web_ranges',10,'rendering_quality_range_state_probe.mjs',['web','roles',stage],/RQ_RANGE_STATE_DONE rows=12 failures=0/,{deps,outputs:[join(base,stage,'matrix/web/range_state_results.json')]});
}
const names=new Set(jobs.map(j=>j.name));if(names.size!==jobs.length)throw Error('Duplicate task');
for(const j of jobs)for(const dep of j.deps??[])if(!names.has(dep))throw Error('Unknown dependency '+dep);
for(const [name,r] of Object.entries(state.results))if(!names.has(name)||!['PASS','FAIL','RUNNING'].includes(r.status))throw Error('Unexpected receipt '+name);
const started=Date.now();
for(const j of jobs){
 if(state.results[j.name])continue;
 if((j.deps??[]).some(d=>state.results[d]?.status!=='PASS'))continue;
 if(Date.now()-started+j.cost*1000>95000)break;
 const log=join(batch,j.name+'.log');
 if(existsSync(log)||(j.outputs??[]).some(existsSync))throw Error('Existing unrecorded evidence '+j.name);
 state.results[j.name]={status:'RUNNING',started:new Date().toISOString()};save();
 console.log('RQ_BATCH_RUN '+j.name);
 const tick=Date.now();
 try{
  let body='',exit=0;
  if(j.action){j.action();body='Fixture copy successful';}
  else{
   const remaining=105000-(Date.now()-started);
   const r=spawnSync(j.exe,j.args,{cwd:project,env:{...process.env,...j.env},encoding:'utf8',maxBuffer:16*1024*1024,timeout:Math.max(1000,remaining),windowsHide:true});
   body=(r.stdout??'')+'\n'+(r.stderr??'');exit=r.status;
   writeFileSync(log,body,{flag:'wx'});
   if(r.error)throw Error(String(r.error));
   if(!(j.allowedExit??[0]).includes(exit)||!j.marker.test(body)||/SCRIPT ERROR:|^ERROR:|instances were leaked/m.test(body))throw Error('Exit/marker/error gate: '+exit);
  }
  if(j.action)writeFileSync(log,body,{flag:'wx'});
  if(j.validate)j.validate(body);
  state.results[j.name]={status:'PASS',exit,ms:Date.now()-tick,log};
  console.log('RQ_BATCH_PASS '+j.name);
 }catch(e){
  state.results[j.name]={status:'FAIL',ms:Date.now()-tick,log,error:String(e)};
  console.log('RQ_BATCH_FAIL '+j.name+' '+e.message);
 }
 save();
}
const counts={total:jobs.length,pass:0,fail:0,running:0,pending:0};
for(const j of jobs){const s=state.results[j.name]?.status;if(s==='PASS')counts.pass++;else if(s==='FAIL')counts.fail++;else if(s==='RUNNING')counts.running++;else counts.pending++;}
const runnable=jobs.filter(j=>!state.results[j.name]&&(j.deps??[]).every(d=>state.results[d]?.status==='PASS'));
console.log('RQ_FINISH_SUMMARY '+JSON.stringify(counts));
if(counts.pass===counts.total)console.log('RQ_FINISH_COMPLETE');
else if(runnable.length)console.log('RQ_FINISH_MORE next='+runnable[0].name);
else{console.log('RQ_FINISH_FAILED '+JSON.stringify(Object.entries(state.results).filter(([k,v])=>v.status!=='PASS').map(([k,v])=>({name:k,status:v.status,error:v.error}))));process.exitCode=1;}

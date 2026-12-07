// Asset atlas diagnosis. Fixed full source-defined center and edge regions; no post-hoc mask shrinking.
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {decodePng} from '../../docs/ui-design-system/guiassets_audit.mjs';
const project=fileURLToPath(new URL('../../',import.meta.url));
const [stage,platform,group='assets']=process.argv.slice(2);
if(!['assets','candidate','applied'].includes(group))throw Error('Invalid group');
if(!['before','after','after_retry1'].includes(stage)||!['native','web'].includes(platform))throw Error('Expected before|after native|web');
const matrixDir=join(project,'build/ui_rendering_quality',stage,'matrix',platform);
const dir=join(matrixDir,group);
const splitWeb=platform==='web'&&!existsSync(dir);
const out=join(splitWeb?matrixDir:dir,'asset_pixel_results.json');
if(existsSync(out))throw Error('Existing pixel evidence');
const sizes=['853x480','1024x576','1280x720','1920x1080','2048x1152','1024x768'];
const manifest=JSON.parse(readFileSync(join(project,'docs/ui-design-system/GUIASSETS_GENERATED.json'),'utf8'));
const source=new Map(Object.entries(manifest.outputs).map(([id,spec])=>[id,decodePng(readFileSync(join(project,spec.resourcePath.replace(/^res:\/\//,''))))]));
function pixel(im,x,y){if(x<0||y<0||x>=im.w||y>=im.h)throw Error('Pixel out of bounds');return Array.from(im.rgba.subarray((y*im.w+x)*4,(y*im.w+x)*4+4));}
const rgb=(rgba,bg)=>rgba.slice(0,3).map((c,i)=>Math.round((c*rgba[3]+bg[i]*(255-rgba[3]))/255));
const nearestAxis=(p,dst,src,lo,hi)=>{
 if(p<lo)return Math.floor(p);
 if(p>=dst-hi)return Math.min(src-1,Math.floor(src-(dst-p)));
 const mid=dst-lo-hi;
 if(mid<=0)throw Error('Collapsed center');
 return Math.min(src-hi-1,lo+Math.floor((p-lo)*(src-lo-hi)/mid));
};
function stats(){return {count:0,affected:0,affectedBeyondAlphaRounding:0,maxDelta:[0,0,0],bounds:null,palette:{}};}
function record(s,x,y,actual,expected,allow){
 s.count++;
 const key=actual.join(',');s.palette[key]=(s.palette[key]??0)+1;
 let bad=false,beyond=false;
 for(let i=0;i<3;i++){const d=Math.abs(actual[i]-expected[i]);s.maxDelta[i]=Math.max(s.maxDelta[i],d);bad ||= d!==0;beyond ||= d>allow;}
 if(bad){s.affected++;s.bounds=s.bounds?[Math.min(s.bounds[0],x),Math.min(s.bounds[1],y),Math.max(s.bounds[2],x+1),Math.max(s.bounds[3],y+1)]:[x,y,x+1,y+1];}
 if(beyond)s.affectedBeyondAlphaRounding++;
}
const captures=sizes.flatMap(size=>['dark','light'].flatMap(background=>(group==='applied'?['applied']:group==='candidate'?['split_candidate']:['baseline','nearest']).map(variant=>({
  dir:splitWeb?join(matrixDir,group+'_'+size):dir,
  name:size+'_assets_'+background+'_'+variant,
  fixture:'assets:'+background+':'+variant,
  requested:size
}))));
if(source.size!==26)throw Error('Expected 26 source textures, got '+source.size);
const rows=[];
for(const capture of captures){
 const metaPath=join(capture.dir,capture.name+'.metrics.json');
 const pngPath=join(capture.dir,capture.name+'.png');
 if(!existsSync(metaPath)||!existsSync(pngPath))throw Error('Missing asset atlas evidence '+capture.name);
 const meta=JSON.parse(readFileSync(metaPath,'utf8'));
 const bytes=readFileSync(pngPath),im=decodePng(bytes);
 const ids=new Set(meta.fixtures.map(f=>f.id));
 if(meta.capture!==capture.name||meta.case!==capture.fixture||meta.requested.join('x')!==capture.requested||
    im.w!==meta.image[0]||im.h!==meta.image[1]||meta.fixtures.length!==source.size||
    ids.size!==source.size||[...ids].some(id=>!source.has(id)))throw Error('Incomplete or inconsistent atlas '+capture.name);
 let [sx,sy,tx,ty]=meta.stretch;
 if(platform==='web'){
  if(meta.browser.device_pixel_ratio!==1)throw Error('Unexpected DPR');
  // Godot viewport origin is content-local; full browser PNG includes centered bars.
  tx+=Math.floor((im.w-Math.round(1024*sx))/2);
  ty+=Math.floor((im.h-Math.round(576*sy))/2);
 }
 for(const f of meta.fixtures){
  if(f.source!==f.theme_texture)throw Error('Theme/source mismatch '+f.id);
  const src=source.get(f.id),[lx,ly,lw,lh]=f.rect, x=lx*sx+tx,y=ly*sy+ty,w=lw*sx,h=lh*sy;
  const bg=Array.from(Buffer.from(f.background_rgba,'hex'));
  const margins=f.margins??[0,0,0,0],[l,t,r,b]=margins;
  const centerColors=new Set();
  if(f.kind==='stylebox')for(let v=t;v<src.h-b;v++)for(let u=l;u<src.w-r;u++)centerColors.add(pixel(src,u,v).join(','));
  const center=centerColors.size===1?Array.from(centerColors).map(s=>s.split(',').map(Number))[0]:null;
  const regions={center:stats(),top:stats(),bottom:stats(),left:stats(),right:stats(),corner:stats(),icon:stats(),outside:stats()};
  const uniformCenter=stats();
  for(let py=Math.max(0,Math.floor(y)-2);py<Math.min(im.h,Math.ceil(y+h)+2);py++)for(let px=Math.max(0,Math.floor(x)-2);px<Math.min(im.w,Math.ceil(x+w)+2);px++){
   const dx=(px+.5-x)/sx,dy=(py+.5-y)/sy,actual=pixel(im,px,py);
   if(dx<0||dy<0||dx>=lw||dy>=lh){record(regions.outside,px,py,actual,bg,0);continue;}
   let u,v,kind;
   if(f.kind==='icon'){u=Math.min(src.w-1,Math.floor(dx*src.w/lw));v=Math.min(src.h-1,Math.floor(dy*src.h/lh));kind='icon';}
   else{
    u=nearestAxis(dx,lw,src.w,l,r);v=nearestAxis(dy,lh,src.h,t,b);
    const hx=dx<l?'left':dx>=lw-r?'right':'center',hy=dy<t?'top':dy>=lh-b?'bottom':'center';
    kind=hx!=='center'&&hy!=='center'?'corner':hx!=='center'?hx:hy;
   }
   const texel=pixel(src,u,v);record(regions[kind],px,py,actual,rgb(texel,bg),texel[3]>0&&texel[3]<255?1:0);
   if(kind==='center'&&center&&center[3]===255)record(uniformCenter,px,py,actual,center,0);
  }
  rows.push({capture:meta.capture,id:f.id,source:f.source,sourceSize:[src.w,src.h],kind:f.kind,margins,axisModes:f.axis_modes,drawCenter:f.draw_center,physicalBounds:[x,y,w,h],background:bg,sourceCenterColors:[...centerColors],uniformOpaqueCenter:uniformCenter,regions,sha256:createHash('sha256').update(bytes).digest('hex')});
 }
}
writeFileSync(out,JSON.stringify({stage,platform,method:'Full geometry-based center mask; exact RGB for opaque center. Nearest oracle edge/alpha diagnostic, partial alpha rounding comparator 1 only (not acceptance waiver). Linear edge transitions and physical alignment require separate profile review; Web offset estimated from screenshot dimensions and Godot stretch.',rows},null,2),{flag:'wx'});
for(const id of source.keys()){
 const r=rows.filter(x=>x.id===id),fail=r.filter(x=>x.uniformOpaqueCenter.affected>0);
 console.log('RQ_ASSET '+id+' rows='+r.length+' uniform_center_failed='+fail.length+' affected='+r.reduce((a,v)=>a+v.uniformOpaqueCenter.affected,0));
}
console.log('RQ_ASSET_PROBE_OK rows='+rows.length);
if(group==='applied'&&rows.some(r=>r.uniformOpaqueCenter.affected>0))process.exitCode=1;

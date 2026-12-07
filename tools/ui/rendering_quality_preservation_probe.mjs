// Compare actual unchanged source regions on identical before/after captures.
// Exact RGBA preservation on icons, unsplit frames, split frame borders and exterior.
// Only split opaque centers intentionally differ; independently require source RGB there.
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {decodePng} from '../../docs/ui-design-system/guiassets_audit.mjs';
const project=fileURLToPath(new URL('../../',import.meta.url));
const root=join(project,'build/ui_rendering_quality');
const [platform,stage='after']=process.argv.slice(2);
if(!['after','after_retry1'].includes(stage))throw Error('Invalid stage');
if(!['native','web'].includes(platform))throw Error('Expected native|web');
const before=join(root,'before/matrix',platform,'assets'),after=join(root,stage,'matrix',platform,'applied');
const out=join(after,'preservation_results.json');
if(existsSync(out))throw Error('Existing evidence');
const read=p=>JSON.parse(readFileSync(p,'utf8'));
const manifest=read(join(project,'docs/ui-design-system/GUIASSETS_GENERATED.json'));
const source=new Map(Object.entries(manifest.outputs).map(([id,s])=>[id,decodePng(readFileSync(join(project,s.resourcePath.replace(/^res:\/\//,''))))]));
const sizes=['853x480','1024x576','1280x720','1920x1080','2048x1152','1024x768'];
const px=(im,x,y)=>Array.from(im.rgba.subarray((y*im.w+x)*4,(y*im.w+x)*4+4));
const eq=(a,b)=>a.length===b.length&&a.every((v,i)=>v===b[i]);
function capture(dir,name){
 const m=read(join(dir,name+'.metrics.json')),im=decodePng(readFileSync(join(dir,name+'.png')));
 if(m.image[0]!==im.w||m.image[1]!==im.h||m.capture!==name)throw Error('Invalid capture '+name);
 let [sx,sy,tx,ty]=m.stretch;
 if(platform==='web'){
  if(m.browser.device_pixel_ratio!==1||!eq(m.browser.canvas_backing,[im.w,im.h]))throw Error('Invalid Web dimensions');
  tx+=Math.floor((im.w-Math.round(1024*sx))/2);ty+=Math.floor((im.h-Math.round(576*sy))/2);
 }
 return {m,im,tr:[sx,sy,tx,ty]};
}
const rows=[];
for(const size of sizes)for(const bg of ['dark','light']){
 const b=capture(before,size+'_assets_'+bg+'_baseline'),a=capture(after,size+'_assets_'+bg+'_applied');
 if(!eq(b.tr,a.tr)||b.im.w!==a.im.w||b.im.h!==a.im.h||b.m.fixtures.length!==26||a.m.fixtures.length!==26)throw Error('Non-comparable captures');
 const [sx,sy,tx,ty]=a.tr;
 for(const f of a.m.fixtures){
  const old=b.m.fixtures.find(v=>v.id===f.id),src=source.get(f.id);
  if(!old||!src||f.source!==old.source||f.theme_texture!==old.theme_texture||!eq(f.rect,old.rect)||f.kind!==old.kind||!eq(f.margins??[],old.margins??[])||!eq(f.content_margins??[],old.content_margins??[])||!eq(f.axis_modes??[],old.axis_modes??[]))throw Error('Source/geometry drift '+f.id);
  const [lx,ly,lw,lh]=f.rect,[l,t,r,bot]=f.margins??[0,0,0,0],x=lx*sx+tx,y=ly*sy+ty,w=lw*sx,h=lh*sy;
  const split=f.split_candidate===true;
  const fill=split?px(src,l,t):null;
  if(split){
   if(fill[3]!==255)throw Error('Split non-opaque source '+f.id);
   for(let sy0=t;sy0<src.h-bot;sy0++)for(let sx0=l;sx0<src.w-r;sx0++)if(!eq(px(src,sx0,sy0),fill))throw Error('Split non-uniform source '+f.id);
  }
  const stats={unchanged:0,center:0,changedUnintended:0,centerFailed:0,maxDelta:[0,0,0,0],badBounds:null};
  for(let py=Math.max(0,Math.floor(y)-2);py<Math.min(a.im.h,Math.ceil(y+h)+2);py++)for(let xx=Math.max(0,Math.floor(x)-2);xx<Math.min(a.im.w,Math.ceil(x+w)+2);xx++){
   const u=(xx+.5-x)/sx,v=(py+.5-y)/sy,isCenter=split&&u>=l&&u<lw-r&&v>=t&&v<lh-bot;
   const actual=px(a.im,xx,py),expected=isCenter?fill:px(b.im,xx,py);
   if(isCenter)stats.center++;else stats.unchanged++;
   if(!eq(actual,expected)){
    if(isCenter)stats.centerFailed++;else stats.changedUnintended++;
    for(let c=0;c<4;c++)stats.maxDelta[c]=Math.max(stats.maxDelta[c],Math.abs(actual[c]-expected[c]));
    stats.badBounds=stats.badBounds?[Math.min(stats.badBounds[0],xx),Math.min(stats.badBounds[1],py),Math.max(stats.badBounds[2],xx+1),Math.max(stats.badBounds[3],py+1)]:[xx,py,xx+1,py+1];
   }
  }
  rows.push({capture:a.m.capture,id:f.id,split,source:f.source,rect:f.rect,stats,passed:stats.changedUnintended===0&&stats.centerFailed===0});
 }
}
const failed=rows.filter(r=>!r.passed);
writeFileSync(out,JSON.stringify({platform,method:'Fixed geometry, exact RGBA before/after outside intended opaque split center; center exact source; dark/light comparisons preserve original alpha and ring shading. No extra tolerance.',rows,failed},null,2),{flag:'wx'});
for(const row of failed)console.log('RQ_PRESERVE_FAIL '+JSON.stringify(row));
console.log('RQ_PRESERVATION_DONE rows='+rows.length+' failures='+failed.length);
process.exitCode=failed.length?1:0;

// Independent failure localization; does not replace the strict original reports.
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {decodePng} from '../../docs/ui-design-system/guiassets_audit.mjs';
const project=fileURLToPath(new URL('../../',import.meta.url));
const base=join(project,'build/ui_rendering_quality');
const output=join(base,'after/finish_batch/boundary_diagnosis.json');
if(existsSync(output))throw Error('Existing diagnosis');
const read=p=>JSON.parse(readFileSync(p,'utf8'));
const pix=(im,x,y)=>Buffer.from(im.rgba.subarray((y*im.w+x)*4,(y*im.w+x)*4+4)).toString('hex');
const decode=(d,n)=>decodePng(readFileSync(join(d,n+'.png')));
const manifest=read(join(project,'docs/ui-design-system/GUIASSETS_GENERATED.json'));
const source=id=>decodePng(readFileSync(join(project,manifest.outputs[id].resourcePath.replace(/^res:\/\//,''))));
const result={preservation:[],raster:[]};
for(const platform of ['native','web']){
 const before=join(base,'before/matrix',platform,'assets'),after=join(base,'after/matrix',platform,'applied');
 const report=read(join(after,'preservation_results.json'));
 for(const row of report.failed){
  const m=read(join(after,row.capture+'.metrics.json')),f=m.fixtures.find(f=>f.id===row.id),a=decode(after,row.capture),b=decode(before,row.capture.replace('_applied','_baseline'));
  let [sx,sy,tx,ty]=m.stretch;
  if(platform==='web'){tx+=Math.floor((a.w-Math.round(1024*sx))/2);ty+=Math.floor((a.h-Math.round(576*sy))/2);}
  const [lx,ly,lw,lh]=f.rect,[l,t,r,bot]=f.margins,x=lx*sx+tx,y=ly*sy+ty,w=lw*sx,h=lh*sy;
  const src=source(f.id),fill=pix(src,l,t);
  let count=0,exactTies=0,newColor=0,maxDistance=0;const examples=[];
  for(let py=Math.max(0,Math.floor(y)-2);py<Math.min(a.h,Math.ceil(y+h)+2);py++)for(let px=Math.max(0,Math.floor(x)-2);px<Math.min(a.w,Math.ceil(x+w)+2);px++){
   const u=(px+.5-x)/sx,v=(py+.5-y)/sy,isCenter=f.split_candidate===true&&u>=l&&u<lw-r&&v>=t&&v<lh-bot;
   const actual=pix(a,px,py),original=pix(b,px,py),expected=isCenter?fill:original;
   if(actual===expected)continue;
   count++;
   const cx=px+.5,cy=py+.5,x0=x+l*sx,x1=x+(lw-r)*sx,y0=y+t*sy,y1=y+(lh-bot)*sy;
   // Exact finite segment distance, not a widened strip.
   const distance=Math.min(Math.hypot(cx-x0,Math.max(y0-cy,0,cy-y1)),Math.hypot(cx-x1,Math.max(y0-cy,0,cy-y1)),Math.hypot(cy-y0,Math.max(x0-cx,0,cx-x1)),Math.hypot(cy-y1,Math.max(x0-cx,0,cx-x1)));
   maxDistance=Math.max(maxDistance,distance);
   if(distance<1e-5)exactTies++;
   if(actual!==original&&actual!==fill)newColor++;
   if(examples.length<4)examples.push({px,py,actual,original,fill,isCenter,distance});
  }
  result.preservation.push({platform,capture:row.capture,id:row.id,count,originalCount:row.stats.changedUnintended+row.stats.centerFailed,exactTies,newColor,maxDistance,examples});
 }
}
const d=join(base,'after/matrix/web/applied'),rr=read(join(d,'raster_geometry_results.json')),nominal=read(join(d,'split_frame_pixel_results.json'));
for(const row of rr.rows.filter(r=>!r.passed)){
 const f=nominal.rows.find(r=>r.capture===row.capture).fixtures.find(f=>f.id===row.id),im=decode(d,row.capture);
 const [x,y,w,h]=row.snapBounds,[lx,ly,lw,lh]=f.rect,sx=w/lw,sy=h/lh,[dark,light,rim,fill]=f.source_palette;
 function expected(u,v){if(u<0||v<0||u>=lw||v>=lh)return '151923ff';const e=Math.floor(Math.min(u,v,lw-u,lh-v));if(e>=4)return fill;const upper=v<e+1||u<e+1;return e===1?(upper?light:rim):e===2&&upper?rim:dark;}
 function axis(v){const n=Math.round(v);return Math.abs(v-n)<1e-5?[n-1e-6,n+1e-6]:[v];}
 let count=0,maxDistance=0;const distances={},examples=[];
 for(let py=row.badBounds[1];py<row.badBounds[3];py++)for(let px=row.badBounds[0];px<row.badBounds[2];px++){
  const u=(px+.5-x)/sx,v=(py+.5-y)/sy,actual=pix(im,px,py);
  const allowed=new Set(axis(u).flatMap(a=>axis(v).map(b=>expected(a,b))));if(allowed.has(actual))continue;
  count++;const nearest=Math.min(...[u,lw-u].flatMap(q=>[0,1,2,3,4].map(k=>Math.abs(q-k)*sx)),...[v,lh-v].flatMap(q=>[0,1,2,3,4].map(k=>Math.abs(q-k)*sy)));
  maxDistance=Math.max(maxDistance,nearest);distances[nearest.toFixed(6)]=(distances[nearest.toFixed(6)]??0)+1;
  if(examples.length<12)examples.push({px,py,actual,expected:[...allowed],u,v,distance:nearest});
 }
 result.raster.push({capture:row.capture,id:row.id,count,originalCount:row.failed,maxDistance,distances,examples});
}
writeFileSync(output,JSON.stringify(result,null,2),{flag:'wx'});
for(const platform of ['native','web']){
 const rows=result.preservation.filter(r=>r.platform===platform);
 console.log('RQ_BOUNDARY_PRESERVE '+JSON.stringify({platform,rows:rows.length,count:rows.reduce((a,r)=>a+r.count,0),exactTies:rows.reduce((a,r)=>a+r.exactTies,0),newColor:rows.reduce((a,r)=>a+r.newColor,0),maxDistance:Math.max(...rows.map(r=>r.maxDistance)),consistent:rows.every(r=>r.originalCount===r.count)}));
}
for(const r of result.raster)console.log('RQ_BOUNDARY_RASTER '+JSON.stringify(r));
console.log('RQ_BOUNDARY_DIAGNOSIS_OK');

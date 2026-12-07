// Controlled lab measurement, strict per-channel interior equality.
import { readFileSync,writeFileSync,existsSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import { decodePng,metrics } from '../../docs/ui-design-system/guiassets_audit.mjs';
const project=fileURLToPath(new URL('../../',import.meta.url));
const root=join(project,'build/ui_rendering_quality');
const lab=join(root,'experiments/native');
const out=join(lab,'pixel_results.json');
if(existsSync(out))throw Error('Refusing to overwrite experiment evidence');
const read=p=>JSON.parse(readFileSync(p,'utf8'));
const png=p=>decodePng(readFileSync(p));
const hex=s=>Array.from(Buffer.from(s,'hex'));
const pixel=(im,x,y)=>{if(x<0||y<0||x>=im.w||y>=im.h)throw Error('Pixel out of bounds '+x+','+y);return Array.from(im.rgba.subarray((y*im.w+x)*4,(y*im.w+x)*4+4));};
function region(im,rect,expected){
 const [x0,y0,x1,y1]=rect;
 if(x1<=x0||y1<=y0)throw Error('Empty region');
 const palette={}, maxDelta=[0,0,0], bounds=[x1,y1,x0,y0];let affected=0;
 for(let y=y0;y<y1;y++)for(let x=x0;x<x1;x++){
  const v=pixel(im,x,y), k=v.join(',');palette[k]=(palette[k]??0)+1;
  let bad=false;for(let c=0;c<3;c++){const d=Math.abs(v[c]-expected[c]);maxDelta[c]=Math.max(maxDelta[c],d);bad ||= d!==0;}
  if(bad){affected++;bounds[0]=Math.min(bounds[0],x);bounds[1]=Math.min(bounds[1],y);bounds[2]=Math.max(bounds[2],x+1);bounds[3]=Math.max(bounds[3],y+1);}
 }
 return {rect,expectedRgb:expected.slice(0,3),toleranceRgb:[0,0,0],count:(x1-x0)*(y1-y0),affected,maxDelta,bounds:affected?bounds:null,palette};
}
function sample(im,rect,transform,expected,margin=4){
 const [sx,sy,tx,ty]=transform,[lx,ly,lw,lh]=rect;
 const x=lx*sx+tx,y=ly*sy+ty,w=lw*sx,h=lh*sy;
 const inner=[Math.ceil(x+margin*sx),Math.ceil(y+margin*sy),Math.floor(x+w-margin*sx),Math.floor(y+h-margin*sy)];
 const xm=Math.floor(x+w/2),ym=Math.floor(y+h/2),vertical=[],horizontal=[],corners={};
 for(let py=Math.max(0,Math.floor(y)-2);py<Math.min(im.h,Math.ceil(y+h)+2);py++)vertical.push({x:xm,y:py,local:(py+.5-y)/sy,rgba:pixel(im,xm,py)});
 for(let px=Math.max(0,Math.floor(x)-2);px<Math.min(im.w,Math.ceil(x+w)+2);px++)horizontal.push({x:px,y:ym,local:(px+.5-x)/sx,rgba:pixel(im,px,ym)});
 for(const [name,cx,cy] of [['tl',x,y],['tr',x+w,y],['bl',x,y+h],['br',x+w,y+h]]){
  const a=[];for(let py=Math.max(0,Math.floor(cy)-6);py<Math.min(im.h,Math.ceil(cy)+6);py++)for(let px=Math.max(0,Math.floor(cx)-6);px<Math.min(im.w,Math.ceil(cx)+6);px++)a.push({x:px,y:py,rgba:pixel(im,px,py)});
  corners[name]=a;
 }
 return {physicalBounds:[x,y,w,h],interior:region(im,inner,expected),vertical,horizontal,corners};
}
const report=read(join(lab,'cases.json'));
if(report.failures!==0||report.rows.length!==42)throw Error('Incomplete native lab matrix');
const sources=['status','slot_normal','slot_hover','slot_pressed','slot_hover_pressed','slot_disabled'].map(id=>{const im=png(join(lab,'source_'+id+'.png'));return {id,...metrics(im),rgba:Array.from(im.rgba)};});
const alphaSource=png(join(project,'assets/ui/approved/guiassets/button_pressed.png'));
const srcCenter=pixel(alphaSource,6,6);
const rows=report.rows.map(r=>{
 const file=join(lab,r.capture+'.png'),bytes=readFileSync(file),im=decodePng(bytes);
 if(im.w!==r.image[0]||im.h!==r.image[1])throw Error('Lab dimensions mismatch');
 const fixtures=r.fixtures.map(f=>{
  if(f.expected_rgba)return {...f,...sample(im,f.rect,r.stretch,hex(f.expected_rgba))};
  const [sx,sy,tx,ty]=r.stretch,[x,y,w,h]=f.rect, px=Math.floor((x+w/2)*sx+tx),py=Math.floor((y+h/2)*sy+ty),bg=hex(f.background_rgba);
  const expected=srcCenter.slice(0,3).map((c,i)=>Math.round((c*srcCenter[3]+bg[i]*(255-srcCenter[3]))/255));
  const actual=pixel(im,px,py);
  return {...f,sourceCenterRgba:srcCenter,expectedCenterRgb:expected,actualCenterRgba:actual,centerAbsDelta:expected.map((v,i)=>Math.abs(v-actual[i])),...sample(im,f.rect,r.stretch,expected,4)};
 });
 return {...r,sha256:createHash('sha256').update(bytes).digest('hex'),fixtures};
});
const webDir=join(root,'before/web/web_qa_PWVyBg');
const webRows=[[853,480],[1024,576],[1280,720],[1920,1080],[2048,1152],[1024,768]].map(([w,h])=>{
 const capture=w===1024&&h===576?'web_battle':'web_phase6_battle_'+w+'x'+h;
 const meta=read(join(webDir,capture+'.metrics.json')),im=png(join(webDir,capture+'.png'));
 if(im.w!==meta.png[0]||im.h!==meta.png[1]||meta.device_pixel_ratio!==1)throw Error('Unsupported baseline Web metrics');
 // HUD rectangle is from measured Native layout. Actual Web control transform not yet instrumented.
 // Estimate render target dimensions from keep aspect; results are diagnostic, not matched fixture acceptance.
 const scale=Math.min(im.w/1024,im.h/576),rw=Math.floor(1024*scale+1e-6),rh=Math.floor(576*scale+1e-6);
 const sx=rw/1024,sy=rh/576,tx=Math.floor((im.w-rw)/2),ty=Math.floor((im.h-rh)/2);
 const x=742*sx+tx,y=485*sy+ty,W=244*sx,H=84*sy;
 const rect=[Math.ceil(x+W/3-.5),Math.ceil(y+4*sy),Math.ceil(x+2*W/3-.5),Math.floor(y+H-4*sy)];
 return {capture,meta,geometry:'Native HUD rect projected into estimated Web keep-aspect area; not actual Web Control transform',transform:[sx,sy,tx,ty],interior:region(im,rect,[43,47,54])};
});
writeFileSync(out,JSON.stringify({method:'Strict RGB zero tolerance, fixed geometric 4px interior mask for all variants including margin_5; full profiles and corner neighborhoods; no product mutation',sources,rows,webRows},null,2),{flag:'wx'});
for(const r of rows)console.log('LAB '+r.capture+' '+JSON.stringify(r.fixtures.filter(f=>f.expected_rgba).map(f=>({id:f.id,affected:f.interior.affected,count:f.interior.count,delta:f.interior.maxDelta}))));
for(const r of webRows)console.log('WEB_HUD '+r.capture+' '+JSON.stringify({count:r.interior.count,affected:r.interior.affected,maxDelta:r.interior.maxDelta}));
console.log('RENDERING_LAB_PROBE_OK rows='+rows.length+' web_rows='+webRows.length);

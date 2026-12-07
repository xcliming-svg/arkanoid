// Web version of the pre-existing Native lab mask, same fixture, unchanged RGB tolerance.
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {decodePng} from '../../docs/ui-design-system/guiassets_audit.mjs';
const project=fileURLToPath(new URL('../../',import.meta.url));
const lab=join(project,'build/ui_rendering_quality/before/matrix/web/lab');
const out=join(lab,'pixel_results.json');
if(existsSync(out))throw Error('Existing evidence');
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

const alphaSource=decodePng(readFileSync(join(project,'assets/ui/approved/guiassets/button_pressed.png')));
const srcCenter=pixel(alphaSource,6,6);
const sizes=['853x480','1024x576','1280x720','1920x1080','2048x1152','1024x768'];
const variants=['baseline','filter_nearest','filter_linear','margin_5','expanded_center','separate_center','align_physical'];
const rows=[];
for(const size of sizes)for(const variant of variants){
 const capture=size+'_lab_'+variant;
 const r=JSON.parse(readFileSync(join(lab,capture+'.metrics.json'),'utf8'));
 const bytes=readFileSync(join(lab,capture+'.png')),im=decodePng(bytes);
 if(r.case!=='lab:'+variant||r.requested.join('x')!==size||r.capture!==capture||r.image[0]!==im.w||r.image[1]!==im.h||r.browser.device_pixel_ratio!==1||r.fixtures.length!==7)throw Error('Inconsistent Web fixture '+capture);
 const [sx,sy,ox,oy]=r.stretch;
 const css=r.browser.canvas_css;
 if(r.browser.canvas_backing[0]!==im.w||r.browser.canvas_backing[1]!==im.h||css[0]!==0||css[1]!==0||css[2]!==im.w||css[3]!==im.h)throw Error('Unexpected canvas geometry '+capture);
 const transform=[sx,sy,ox+Math.floor((im.w-Math.round(1024*sx))/2),oy+Math.floor((im.h-Math.round(576*sy))/2)];
 const fixtures=r.fixtures.map(f=>{
  if(f.expected_rgba)return {...f,...sample(im,f.rect,transform,hex(f.expected_rgba))};
  const [a,b,tx,ty]=transform,[x,y,w,h]=f.rect,px=Math.floor((x+w/2)*a+tx),py=Math.floor((y+h/2)*b+ty),bg=hex(f.background_rgba);
  const expected=srcCenter.slice(0,3).map((c,i)=>Math.round((c*srcCenter[3]+bg[i]*(255-srcCenter[3]))/255));
  const actual=pixel(im,px,py);
  return {...f,sourceCenterRgba:srcCenter,expectedCenterRgb:expected,actualCenterRgba:actual,centerAbsDelta:expected.map((v,i)=>Math.abs(v-actual[i])),...sample(im,f.rect,transform,expected,4)};
 });
 rows.push({...r,variant,transform,sha256:createHash('sha256').update(bytes).digest('hex'),fixtures});
}
writeFileSync(out,JSON.stringify({method:'Same fixed 4px Native mask, zero RGB tolerance; actual Godot stretch and DPR1, centered letterbox from measured backing dimensions; alpha diagnostic only',rows},null,2),{flag:'wx'});
for(const r of rows){const f=r.fixtures.filter(x=>x.expected_rgba);console.log('WEB_LAB '+r.capture+' '+JSON.stringify({affected:f.reduce((a,v)=>a+v.interior.affected,0),count:f.reduce((a,v)=>a+v.interior.count,0),failed:f.filter(v=>v.interior.affected).length,delta:[0,1,2].map(i=>Math.max(...f.map(v=>v.interior.maxDelta[i])))}));}
console.log('RQ_WEB_LAB_PROBE_OK rows='+rows.length);

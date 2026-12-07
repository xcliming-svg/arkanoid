// Same predeclared 4px geometry and RGB=0 tolerance as PS004/007.
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {decodePng} from '../../docs/ui-design-system/guiassets_audit.mjs';
const project=fileURLToPath(new URL('../../',import.meta.url));
const [platform,group='candidate',stage=group==='applied'?'after':'before']=process.argv.slice(2);
if(!['before','after','after_retry1'].includes(stage)||(group==='applied'&&stage==='before'))throw Error('Invalid stage');
if(!['candidate','applied'].includes(group))throw Error('Invalid group');
if(!['native','web'].includes(platform))throw Error('Expected native or web');
const matrix=join(project,'build/ui_rendering_quality',stage,'matrix',platform);
const dir=join(matrix,group);
const out=join(existsSync(dir)?dir:matrix,'split_frame_pixel_results.json');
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

const rows=[];
for(const size of ['853x480','1024x576','1280x720','1920x1080','2048x1152','1024x768']){
 const variant=group==='applied'?'applied':'split_candidate';
 const capture=size+'_lab_'+variant;
 const base=existsSync(dir)?dir:join(matrix,group+'_'+size);
 const r=JSON.parse(readFileSync(join(base,capture+'.metrics.json'),'utf8'));
 const bytes=readFileSync(join(base,capture+'.png')),im=decodePng(bytes);
 if(r.case!=='lab:'+variant||r.capture!==capture||r.requested.join('x')!==size||r.image[0]!==im.w||r.image[1]!==im.h)throw Error('Invalid candidate '+capture);
 const [sx,sy,ox,oy]=r.stretch;
 if(platform==='web'&&(r.browser.device_pixel_ratio!==1||r.browser.canvas_backing[0]!==im.w||r.browser.canvas_backing[1]!==im.h))throw Error('Unexpected Web geometry');
 const transform=platform==='web'?[sx,sy,ox+Math.floor((im.w-Math.round(1024*sx))/2),oy+Math.floor((im.h-Math.round(576*sy))/2)]:r.stretch;
 const fixtures=r.fixtures.filter(f=>f.expected_rgba).map(f=>{
  if(f.split_candidate!==true||f.draw_center!==false)throw Error('Actual candidate not applied: '+f.id);
  const sampled=sample(im,f.rect,transform,hex(f.expected_rgba));
  if(group==='applied'){
   if(!Array.isArray(f.source_palette)||!f.source_palette.length)throw Error('Missing source palette');
   const palette=new Set(f.source_palette);
   const [x,y,w,h]=sampled.physicalBounds;
   let count=0,affected=0;
   const unexpected={};
   // Sample all pixel centers strictly inside the outer frame. Include source-colored
   // border pixels; exact outer-edge raster ties are separately preserved in profiles.
   for(let py=Math.max(0,Math.ceil(y-.5));py<Math.min(im.h,Math.ceil(y+h-.5));py++)for(let px=Math.max(0,Math.ceil(x-.5));px<Math.min(im.w,Math.ceil(x+w-.5));px++){
    if(px+.5<=x||px+.5>=x+w||py+.5<=y||py+.5>=y+h)continue;
    const rgba=pixel(im,px,py), key=rgba.map(v=>v.toString(16).padStart(2,'0')).join('');
    count++;
    if(!palette.has(key)){affected++;unexpected[key]=(unexpected[key]??0)+1;}
   }
   sampled.sourcePalette={count,affected,unexpected};
  }
  return {...f,...sampled};
 });
 if(fixtures.length!==5)throw Error('Incomplete candidate sample');
 rows.push({capture,transform,sha256:createHash('sha256').update(bytes).digest('hex'),fixtures});
}
const checks=rows.flatMap(r=>r.fixtures.map(f=>({capture:r.capture,id:f.id,affected:f.interior.affected,delta:f.interior.maxDelta,paletteAffected:f.sourcePalette?.affected??null,passed:f.interior.affected===0&&(!f.sourcePalette||f.sourcePalette.affected===0)})));
const failed=checks.filter(c=>!c.passed);
writeFileSync(out,JSON.stringify({platform,method:'Actual split StyleBox, original fixed 4px mask, RGB 0 tolerance, full profiles/corners',rows,checks,failed},null,2),{flag:'wx'});
for(const r of checks)console.log('RQ_CANDIDATE '+JSON.stringify(r));
console.log('RQ_CANDIDATE_PROBE_DONE rows='+checks.length+' failures='+failed.length);
process.exitCode=failed.length?1:0;

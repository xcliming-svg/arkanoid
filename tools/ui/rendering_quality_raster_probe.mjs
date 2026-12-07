// Independent geometry audit of PS-014 captures. Original failed report is immutable.
// Godot Control snaps local transform translation to floor(x+0.5) when GUI snap is enabled.
// See Control::_update_canvas_item_transform and Control.get_global_rect documentation.
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {decodePng} from '../../docs/ui-design-system/guiassets_audit.mjs';
const project=fileURLToPath(new URL('../../',import.meta.url));
const platform=process.argv[2]??'native';
if(!['native','web'].includes(platform))throw Error('Expected native|web');
const stage=process.argv[3]??'after';
if(!['after','after_retry1'].includes(stage))throw Error('Invalid stage');
const dir=join(project,'build/ui_rendering_quality',stage,'matrix',platform,'applied');
const out=join(dir,'raster_geometry_results.json');
if(existsSync(out))throw Error('Existing evidence');
const report=JSON.parse(readFileSync(join(dir,'split_frame_pixel_results.json'),'utf8'));
if(report.checks.length!==30||(stage==='after'&&platform==='native'&&(report.failed.length!==6||report.failed.reduce((a,r)=>a+r.paletteAffected,0)!==351)))throw Error('Unexpected PS014 evidence');
const background='151923ff';
const rows=[];
for(const row of report.rows){
 const m=JSON.parse(readFileSync(join(dir,row.capture+'.metrics.json'),'utf8'));
 const im=decodePng(readFileSync(join(dir,row.capture+'.png')));
 const [sx,sy,tx,ty]=row.transform;
 const bits=platform==='web'&&stage==='after_retry1'?m.browser.gl_subpixel_bits:null;
 if(platform==='web'&&stage==='after_retry1'&&(!Number.isInteger(bits)||bits<4||bits>24))throw Error('Actual WebGL subpixel precision missing');
 if(platform==='web'&&(m.browser.device_pixel_ratio!==1||m.image[0]!==im.w||m.image[1]!==im.h))throw Error('Unexpected Web capture geometry');
 for(const f of row.fixtures){
  const [lx,ly,lw,lh]=f.rect;
  if(f.source_palette.length!==4||f.source_palette[3]!==f.expected_rgba||f.margins.some(v=>v!==4))throw Error('Unexpected procedural source');
  const [dark,light,rim,fill]=f.source_palette;
  const x=Math.floor(lx+.5)*sx+tx,y=Math.floor(ly+.5)*sy+ty,w=lw*sx,h=lh*sy;
  const [rawX,rawY,rawW,rawH]=f.physicalBounds;
  const bounds=[Math.floor(Math.min(x,rawX))-2,Math.floor(Math.min(y,rawY))-2,Math.ceil(Math.max(x+w,rawX+rawW))+2,Math.ceil(Math.max(y+h,rawY+rawH))+2];
  function expected(u,v){
   if(u<0||v<0||u>=lw||v>=lh)return background;
   const e=Math.floor(Math.min(u,v,lw-u,lh-v));
   if(e>=4)return fill;
   const upper=v<e+1||u<e+1;
   return e===1?(upper?light:rim):e===2&&upper?rim:dark;
  }
  // A mathematically exact half-pixel tie may be owned by either neighboring
  // raster primitive; test both adjacent source regions only at float-roundoff ties.
  // No RGB tolerance or excluded edge pixels. Check two physical pixels beyond both rects.
  function axis(v,origin,scale,length,physical){
   const n=Math.round(v), values=Math.abs(v-n)<1e-5?[n-1e-6,n+1e-6]:[v];
   // Quantize the geometric edge at the actual rasterizer precision, not an RGB tolerance.
   // Only when quantized edge equals the exact pixel sample may either adjacent primitive own it.
   if(bits!==null){const grid=2**bits;for(const edge of [0,1,2,3,4,length-4,length-3,length-2,length-1,length]){
    if(Math.round((origin+edge*scale)*grid)/grid===physical)values.push(edge-1e-6,edge+1e-6);
   }}
   return values;
  }
  const badColors={},badBounds=[Infinity,Infinity,-Infinity,-Infinity];
  let checked=0,failed=0,unexpectedPalette=0,coverageFailed=0;
  for(let py=bounds[1];py<bounds[3];py++)for(let px=bounds[0];px<bounds[2];px++){
   if(px<0||py<0||px>=im.w||py>=im.h)throw Error('Out of range');
   const actual=Buffer.from(im.rgba.subarray((py*im.w+px)*4,(py*im.w+px)*4+4)).toString('hex');
   const u=(px+.5-x)/sx,v=(py+.5-y)/sy;
   const allowed=new Set(axis(u,x,sx,lw,px+.5).flatMap(a=>axis(v,y,sy,lh,py+.5).map(b=>expected(a,b))));
   checked++;
   if(!f.source_palette.includes(actual)&&actual!==background)unexpectedPalette++;
   if(!allowed.has(actual)){
    failed++;if(actual===background||allowed.has(background))coverageFailed++;
    const k=actual+' expected '+[...allowed].join('/');badColors[k]=(badColors[k]??0)+1;
    badBounds[0]=Math.min(badBounds[0],px);badBounds[1]=Math.min(badBounds[1],py);badBounds[2]=Math.max(badBounds[2],px+1);badBounds[3]=Math.max(badBounds[3],py+1);
   }
  }
  rows.push({capture:row.capture,id:f.id,glSubpixelBits:bits,rawBounds:f.physicalBounds,snapBounds:[x,y,w,h],originalPaletteFailures:f.sourcePalette.affected,originalInteriorFailures:f.interior.affected,checked,failed,unexpectedPalette,coverageFailed,badColors,badBounds:failed?badBounds:null,passed:failed===0&&f.interior.affected===0});
 }
}
writeFileSync(out,JSON.stringify({method:'Independently derive actual Control draw transform from documented local snap; original reported bounds and RGB mask retained. Full source-ring and exterior exact-color checks, adjacent source regions only for exact mathematical boundary ties (1e-5 logical float roundoff), and for retry1 Web boundaries quantized to measured WebGL SUBPIXEL_BITS grid only when the sample lies exactly on that edge.',rows},null,2),{flag:'wx'});
for(const row of rows)console.log('RQ_RASTER '+JSON.stringify(row));
const failures=rows.filter(r=>!r.passed).length;
console.log('RQ_RASTER_PROBE_DONE rows='+rows.length+' failures='+failures);
process.exitCode=failures?1:0;

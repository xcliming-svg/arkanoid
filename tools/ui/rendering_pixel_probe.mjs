// Capture baseline differences and enforce the same HUD mask for after images.
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { resolve, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import { decodePng, metrics } from '../../docs/ui-design-system/guiassets_audit.mjs';

const project = fileURLToPath(new URL('../../', import.meta.url));
const stage = process.argv[2];
if (!['before','after','after_retry1'].includes(stage) || process.argv.length !== 3) throw Error('Usage: node tools/ui/rendering_pixel_probe.mjs before|after');
const dir = resolve(project, 'build/ui_rendering_quality', stage);
const output = join(dir,'measurements','native_probe.json');
if (existsSync(output)) throw Error('Refusing to overwrite measurement evidence');
const readJson = p => JSON.parse(readFileSync(p,'utf8'));
const sha = b => createHash('sha256').update(b).digest('hex');
const manifest = readJson(join(project,'docs/ui-design-system/GUIASSETS_GENERATED.json'));
const assets = Object.entries(manifest.outputs).map(([id, spec]) => {
  const path = resolve(project, spec.resourcePath.replace(/^res:\/\//,''));
  const bytes = readFileSync(path), decoded = decodePng(bytes), actual = metrics(decoded);
  const importText = readFileSync(path + '.import','utf8');
  const settings = Object.fromEntries(importText.split(/\r?\n/).filter(x=>/^(compress\/mode|mipmaps\/generate|process\/fix_alpha_border|process\/premult_alpha|process\/size_limit|process\/channel_remap\/[^=]+)=/.test(x)).map(x=>[x.slice(0,x.indexOf('=')),x.slice(x.indexOf('=')+1)]));
  const pngSha256 = sha(bytes);
  return {id, path:spec.resourcePath, expectedPngSha256:spec.pngSha256, expectedRgbaSha256:spec.rgbaSha256,
    pngSha256, ...actual, settings, manifestMatch:pngSha256===spec.pngSha256 && actual.rgbaSha256===spec.rgbaSha256 && actual.w===spec.w && actual.h===spec.h};
});
if (assets.length!==26 || assets.some(a=>!a.manifestMatch)) throw Error('Product source manifest mismatch');
const dimensions = [[853,480],[1024,576],[1280,720],[1920,1080],[2048,1152],[1024,768]];
const rgb = [43,47,54];
function pixel(im,x,y) {
  if (!Number.isInteger(x)||!Number.isInteger(y)||x<0||y<0||x>=im.w||y>=im.h) throw Error('Sample outside screenshot');
  return Array.from(im.rgba.subarray((y*im.w+x)*4,(y*im.w+x)*4+4));
}
function region(im, rect, expected) {
  const [x0,y0,x1,y1]=rect;
  if (x1<=x0||y1<=y0) throw Error('Empty measurement region');
  const palette={}, max=[0,0,0], min=[255,255,255], largest=[0,0,0], alpha={}, bounds=[x1,y1,x0,y0];
  let affected=0;
  for(let y=y0;y<y1;y++) for(let x=x0;x<x1;x++){
    const rgba=pixel(im,x,y), k=rgba.join(',');
    palette[k]=(palette[k]??0)+1;alpha[rgba[3]]=(alpha[rgba[3]]??0)+1;
    let diff=false;
    for(let c=0;c<3;c++){min[c]=Math.min(min[c],rgba[c]);largest[c]=Math.max(largest[c],rgba[c]);const d=Math.abs(rgba[c]-expected[c]);max[c]=Math.max(max[c],d);diff ||= d!==0;}
    if(diff){affected++;bounds[0]=Math.min(bounds[0],x);bounds[1]=Math.min(bounds[1],y);bounds[2]=Math.max(bounds[2],x+1);bounds[3]=Math.max(bounds[3],y+1);}
  }
  return {rect, expectedRgb:expected, toleranceRgb:[0,0,0], count:(x1-x0)*(y1-y0),affected,affectedBounds:affected?bounds:null,channelMin:min,channelMax:largest,maxAbsDelta:max,alpha,palette};
}
// Fixed pre-measurement mask: central third of HUD status panel (blank between labels and right-aligned values).
// Source frame margin 4 logical px. Interior starts one physical half-pixel beyond its geometric edge.
// All interior pixels in the strip are counted; edge profile includes every row and both exterior pixels.
// This is a diagnostic subset, not an exhaustive acceptance mask; no post-hoc masking or tolerance adjustment.
const rows=dimensions.map(([w,h])=>{
  const capture='acceptance_battle_'+w+'x'+h;
  const meta=readJson(join(dir,'native',capture+'.metrics.json'));
  const bytes=readFileSync(join(dir,'native',capture+'.png')), im=decodePng(bytes);
  if(im.w!==meta.image[0]||im.h!==meta.image[1]) throw Error('PNG dimensions mismatch '+capture);
  const candidates=meta.controls.filter(c=>c.role==='Phase6Status');
  if(candidates.length!==1) throw Error('Expected one status panel '+capture);
  const c=candidates[0];
  const [[sx,b],[d,sy]]=meta.stretch_basis, [tx,ty]=meta.stretch_origin;
  if(b!==0||d!==0||JSON.stringify(c.canvas_basis)!=='[[1,0],[0,1]]') throw Error('Unexpected transform '+capture);
  const [ox,oy]=c.canvas_origin,[cw,ch]=c.size;
  const x=ox*sx+tx,y=oy*sy+ty,W=cw*sx,H=ch*sy;
  const x0=Math.ceil(x+W/3-.5),x1=Math.ceil(x+2*W/3-.5);
  const y0=Math.ceil(y+4*sy),y1=Math.floor(y+H-4*sy);
  const xm=Math.floor(x+W/2), profile=[];
  for(let py=Math.max(0,Math.floor(y)-2);py<Math.min(im.h,Math.ceil(y+H)+2);py++) profile.push({x:xm,y:py,rgba:pixel(im,xm,py),localY:(py+.5-y)/sy});
  return {capture,sha256:sha(bytes),fixture:meta.fixture,window:meta.window,image:meta.image,stretch:meta.stretch_basis,control:c,physicalBounds:[x,y,W,H],interior:region(im,[x0,y0,x1,y1],rgb),verticalProfile:profile};
});
writeFileSync(output,JSON.stringify({stage,method:'Fixed HUD status central strip; strict RGB zero tolerance; screenshot alpha not source alpha',assets,rows},null,2),{flag:'wx'});
for(const r of rows) console.log('HUD_INTERIOR '+r.capture+' '+JSON.stringify({pixels:r.interior.count,affected:r.interior.affected,maxAbsDelta:r.interior.maxAbsDelta,bounds:r.interior.affectedBounds}));
const failedRows = rows.filter(row => row.interior.affected !== 0);
if (stage !== 'before' && failedRows.length !== 0) {
  console.error('RENDERING_PROBE_FAIL HUD interior: '+failedRows.map(row => row.capture).join(', '));
  process.exitCode = 1;
} else {
  console.log('RENDERING_PROBE_OK assets='+assets.length+' native_rows='+rows.length+
    (stage === 'before' ? ' (baseline diagnostic)' : ' (Native HUD only)'));
}

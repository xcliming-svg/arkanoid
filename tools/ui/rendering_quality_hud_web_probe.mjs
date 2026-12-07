// Actual browser Control metadata, same fixed central-third HUD strip and RGB0 mask as Native.
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {decodePng} from '../../docs/ui-design-system/guiassets_audit.mjs';
const root=fileURLToPath(new URL('../../build/ui_rendering_quality/',import.meta.url));
const revision=process.argv[2]??'after';
if(!['after','after_retry1'].includes(revision))throw Error('Invalid stage');
const out=join(root,revision,'measurements/web_hud_matrix.json');
if(existsSync(out))throw Error('Existing evidence');
const rows=[];
for(const stage of ['before',revision])for(const size of ['853x480','1024x576','1280x720','1920x1080','2048x1152','1024x768']){
 const group=join(root,stage,'matrix/web/product'),dir=existsSync(group)?group:group+'_'+size;
 const name=size+'_battle_2',m=JSON.parse(readFileSync(join(dir,name+'.metrics.json'),'utf8')),im=decodePng(readFileSync(join(dir,name+'.png')));
 const controls=m.controls.filter(c=>c.role==='Phase6Status');
 if(controls.length!==1||m.case!=='battle:2'||m.extra.fixture!==2||m.browser.device_pixel_ratio!==1||m.image[0]!==im.w||m.image[1]!==im.h)throw Error('Invalid HUD capture '+name);
 const [sx,sy,tx,ty]=m.stretch,c=controls[0],[ox,oy]=c.canvas_origin,[cw,ch]=c.size;
 if(JSON.stringify(c.canvas_basis)!=='[[1,0],[0,1]]')throw Error('Unexpected HUD transform');
 const x=ox*sx+tx+Math.floor((im.w-Math.round(1024*sx))/2),y=oy*sy+ty+Math.floor((im.h-Math.round(576*sy))/2),W=cw*sx,H=ch*sy;
 const x0=Math.ceil(x+W/3-.5),x1=Math.ceil(x+2*W/3-.5),y0=Math.ceil(y+4*sy),y1=Math.floor(y+H-4*sy),xm=Math.floor(x+W/2);
 const pixel=(px,py)=>{if(px<0||py<0||px>=im.w||py>=im.h)throw Error('HUD outside image');return Array.from(im.rgba.subarray((py*im.w+px)*4,(py*im.w+px)*4+4));};
 let affected=0,maxDelta=[0,0,0];const expected=[43,47,54],vertical=[];
 for(let py=y0;py<y1;py++)for(let px=x0;px<x1;px++){const v=pixel(px,py);if(expected.some((e,i)=>e!==v[i]))affected++;for(let i=0;i<3;i++)maxDelta[i]=Math.max(maxDelta[i],Math.abs(expected[i]-v[i]));}
 for(let py=Math.max(0,Math.floor(y)-2);py<Math.min(im.h,Math.ceil(y+H)+2);py++)vertical.push({x:xm,y:py,rgba:pixel(xm,py)});
 rows.push({stage,size,rect:[x0,y0,x1,y1],count:(x1-x0)*(y1-y0),affected,maxDelta,vertical,passed:affected===0});
}
const failed=rows.filter(r=>r.stage===revision&&!r.passed);
writeFileSync(out,JSON.stringify({method:'Original HUD mask and strict RGB0; actual Web product matrix Control geometry',rows,failed},null,2),{flag:'wx'});
for(const r of rows)console.log('RQ_WEB_HUD '+JSON.stringify({...r,vertical:undefined}));
console.log('RQ_WEB_HUD_DONE rows='+rows.length+' failures='+failed.length);
process.exitCode=failed.length?1:0;

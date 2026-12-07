// State discrimination only, not a tolerance for rendering quality.
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {decodePng} from '../../docs/ui-design-system/guiassets_audit.mjs';
const project=fileURLToPath(new URL('../../',import.meta.url));
const [platform,group='roles_retry2',stage='before']=process.argv.slice(2);
if(!['before','after','after_retry1'].includes(stage))throw Error('Invalid stage');
if(!['native','web'].includes(platform)||!/^roles(?:_retry[1-9][0-9]*)?$/.test(group))throw Error('Expected native|web roles[_retryN]');
const matrix=join(project,'build/ui_rendering_quality',stage,'matrix',platform);
const dir=join(matrix,group);
const split=platform==='web'&&!existsSync(dir);
const tag=group.slice('roles'.length);
const out=join(split?matrix:dir,'range_state_results'+(split?tag:'')+'.json');
if(existsSync(out))throw Error('Existing range evidence');
const read=p=>JSON.parse(readFileSync(p,'utf8'));
const rows=[];
for(const size of ['853x480','1024x576','1280x720','1920x1080','2048x1152','1024x768'])for(const role of ['HSlider','VScrollBar']){
 const base=split?join(matrix,'roles_'+size+tag):dir;
 const capture=size+'_roles_'+role+'_pressed';
 const meta=read(join(base,capture+'.metrics.json'));
 const im=decodePng(readFileSync(join(base,capture+'.png')));
 const c=meta.controls.find(x=>x.path===meta.extra.target_path);
 const drag=meta.extra.range_drag;
 if(!c||!drag||meta.extra.target!==role||meta.image[0]!==im.w||meta.image[1]!==im.h)throw Error('Incomplete Range metadata '+capture);
 const [sx,sy,ox,oy]=meta.stretch;
 const tx=ox+(platform==='web'?Math.floor((im.w-Math.round(1024*sx))/2):0);
 const ty=oy+(platform==='web'?Math.floor((im.h-Math.round(576*sy))/2):0);
 const [x,y,w,h]=c.rect;
 const x0=Math.ceil(x*sx+tx-.5),x1=Math.ceil((x+w)*sx+tx-.5);
 const y0=Math.ceil(y*sy+ty-.5),y1=Math.ceil((y+h)*sy+ty-.5);
 // Source palettes: active slider area and scroll thumb have min RGB channel >= 153;
 // inactive track/area < 100; hover scroll has at most an isolated bright corner.
 // Count contiguous bright scanlines in the long direction. 120 discriminates states,
 // not exact pixel equality. Half the nominal filled/dragged length is required.
 const horizontal=role==='HSlider';
 const scanStart=horizontal?x0:y0,scanEnd=horizontal?x1:y1;
 const crossStart=horizontal?y0:x0,crossEnd=horizontal?y1:x1;
 let run=0,longest=0,brightPixels=0;
 for(let n=scanStart;n<scanEnd;n++){
  let hit=false;
  for(let m=crossStart;m<crossEnd;m++){
   const px=horizontal?n:m,py=horizontal?m:n;
   if(px<0||py<0||px>=im.w||py>=im.h)throw Error('Range crop out of bounds');
   const i=(py*im.w+px)*4;
   if(Math.min(im.rgba[i],im.rgba[i+1],im.rgba[i+2])>=120){hit=true;brightPixels++;}
  }
  run=hit?run+1:0;longest=Math.max(longest,run);
 }
 const expectedLength=horizontal?w*sx*c.value/100:h*sy*.35;
 const minimumRun=Math.ceil(expectedLength/2);
 const passed=drag.drag_value_changed===true&&longest>=minimumRun;
 rows.push({capture,role,rect:[x0,y0,x1,y1],drag,longest,minimumRun,brightPixels,passed,stateSkin:horizontal?'shared hover/focus highlight (distinct pressed skin N/A)':'pressed thumb',note:'State identity only; strict pixel quality assessed separately'});
}
writeFileSync(out,JSON.stringify({platform,method:'Range drag value changed + source-derived bright contiguous signature; threshold 120, half nominal length; not RGB acceptance',rows},null,2),{flag:'wx'});
for(const row of rows)console.log('RQ_RANGE_STATE '+JSON.stringify(row));
const failed=rows.filter(x=>!x.passed).length;
console.log('RQ_RANGE_STATE_DONE rows='+rows.length+' failures='+failed);
process.exitCode=failed?1:0;

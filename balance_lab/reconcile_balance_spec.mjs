// Reconcile only explicitly selected numeric changes, never regenerate the oracle from runtime.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import {isDeepStrictEqual} from 'node:util';
const [base,dest,patchFile]=process.argv.slice(2);
if(!base||!dest||!patchFile)throw Error('Usage: reconcile_balance_spec.mjs BASE ISOLATED_CANDIDATE PATCH');
const root=path.resolve(base), target=path.resolve(dest);
const allowed=path.join(root,'build','legion','balance_lab','candidates')+path.sep;
if(!target.toLowerCase().startsWith(allowed.toLowerCase()))throw Error('Only isolated candidate may be reconciled');
const read=(r,f)=>fs.readFileSync(path.join(r,f),'utf8').replace(/^\uFEFF/,'');
const json=(r,f)=>JSON.parse(read(r,f));
const patch=JSON.parse(fs.readFileSync(patchFile,'utf8').replace(/^\uFEFF/,''));
const assert=(b,m)=>{if(!b)throw Error(m);};
const close=(a,b)=>typeof a==='number'&&Math.abs(a-b)<1e-8;
const paths={enemies:'data/legion/enemies.json',stages:'data/legion/stages.json',skills:'assets/ui/data/skill_definitions.gd'};
const design='docs/ARKANOID_STAGE_LEGION_DESIGN_V2_1.md',plan='docs/SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md';
const amendment='docs/ARKANOID_LEGION_BALANCE_AMENDMENT_V2_1.json';
const changes=patch.changes;
assert(Array.isArray(changes)&&changes.length>0,'Empty patch');
const skillRow=(text,id)=>{const rows=text.split(/\r?\n/).filter(l=>l.includes('{"id":"'+id+'"'));assert(rows.length===1,'Skill row not unique '+id);return rows[0];};
const numberRx=/-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?/;
function skillField(line,field){
 const name=field.split('.').at(-1);
 const re=new RegExp('"'+name+'":('+numberRx.source+')','g');
 const m=[...line.matchAll(re)];
 assert(m.length===1,'Skill scalar not unique '+field);
 if(field.startsWith('effect.'))assert(m[0].index>line.indexOf('"effect":{'),'Not an effect scalar');
 return {value:Number(m[0][1]),index:m[0].index+m[0][0].indexOf(':')+1,raw:m[0][1]};
}
const seen=new Set();
const expected={enemies:json(root,paths.enemies),stages:json(root,paths.stages)};
let expectedSkills=read(root,paths.skills);
for(const c of changes){
 const k=[c.table,c.id,c.field].join('/');
 assert(!seen.has(k)&&Number.isFinite(c.before)&&Number.isFinite(c.after),'Invalid patch '+k);seen.add(k);
 if(c.table==='skills'){
  const line=skillRow(expectedSkills,c.id), f=skillField(line,c.field);
  assert(close(f.value,c.before),'Skill before mismatch '+k);
  const updated=line.slice(0,f.index)+String(c.after)+line.slice(f.index+f.raw.length);
  expectedSkills=expectedSkills.replace(line,()=>updated);
 }else{
  assert(c.table==='enemies'&&['hp','damage','speed','period'].includes(c.field)||c.table==='stages'&&['hp_scale','damage_scale'].includes(c.field),'Unexpected table field '+k);
  const row=expected[c.table].find(r=>r.id===Number(c.id));assert(row&&close(row[c.field],c.before),'Data before mismatch '+k);row[c.field]=c.after;
 }
}
for(const t of ['enemies','stages'])assert(isDeepStrictEqual(expected[t],json(target,paths[t])),'Unexpected candidate '+t+' data change');
const actualSkills=read(target,paths.skills);
assert(expectedSkills.replace(/\r\n/g,'\n')===actualSkills.replace(/\r\n/g,'\n'),'Unexpected candidate skill definition change');
const cells=l=>l.split('|').slice(1,-1).map(v=>v.trim());
const render=c=>'| '+c.join(' | ')+' |';
const first=s=>Number(s.replace('−','-').match(numberRx)?.[0]);
const fmt=v=>String(Number(v.toFixed(8)));
const patchNum=(cell,b,a)=>{
 const old=cell.match(numberRx);assert(old&&close(Number(old[0]),b),'Source numeric before mismatch: '+cell);
 return cell.slice(0,old.index)+fmt(a)+cell.slice(old.index+old[0].length);
};
let d=read(root,design).split(/\r?\n/),v=read(root,plan).split(/\r?\n/);
for(const c of changes.filter(c=>c.table!=='skills')){
 const id=String(c.id).padStart(2,'0');
 const matches=d.map((line,i)=>({i,t:cells(line)})).filter(({t})=>c.table==='enemies'?t.length===9&&t[0]===id&&t[4].split('/').length===3:t.length===10&&/^(봄|여름|가을|겨울)$/.test(t[0])&&t[1]===id);
 assert(matches.length===1,'Design row not unique '+c.table+'/'+id);
 const {i,t}=matches[0];
 if(c.table==='enemies'&&c.field==='period'){t[6]=patchNum(t[6],c.before,c.after);}
 else{
  const fields=c.table==='enemies'?['hp','speed','damage']:['hp_scale','damage_scale','quantity_scale'];
  const a=t[4].split('/'),j=fields.indexOf(c.field);
  assert(j>=0&&close(Number(a[j]),c.before),'Design row before mismatch');a[j]=fmt(c.after);t[4]=a.join('/');
 }
 d[i]=render(t);
}
const changedSkillIds=new Set(changes.filter(c=>c.table==='skills'&&!c.field.startsWith('effect.')).map(c=>c.id));
const section=()=>{let mode='';return v.map((line,i)=>{
 if(/^## 8\.2/.test(line))mode='A';else if(/^## 8\.3/.test(line))mode='P';else if(/^## 8\.4/.test(line))mode='D';else if(/^## /.test(line))mode='';
 return {i,mode,t:cells(line)};
});};
for(const id of changedSkillIds){
 const row=section().filter(({t,mode})=>t[0]===id&&((mode==='A'&&t.length===7)||(mode!=='A'&&mode&&t.length===5)));
 assert(row.length===1,'V5 numeric source row not unique '+id);
 const {i,mode,t}=row[0];
 for(const c of changes.filter(c=>c.table==='skills'&&c.id===id&&!c.field.startsWith('effect.'))){
  const j={base:1,growth:2,cd:6}[c.field];assert(j!==undefined&&j<t.length,'Unsupported source cell');
  const ratio=t[j].includes('%')?100:1;
  t[j]=patchNum(t[j],c.before*ratio,c.after*ratio);
 }
 const baseVal=first(t[1])/(t[1].includes('%')?100:1),growth=first(t[2])/(t[2].includes('%')?100:1);
 const max=Number(t[3])+(mode==='A'?Number(t[4])-1:0),j=mode==='A'?5:4;
 let cap=baseVal+growth*max;
 if(id==='rate')cap=baseVal/(1+growth*max);
 if(id==='speed')cap=baseVal*(1+growth*max);
 const scale=t[j].includes('%')?100:1;
 const m=t[j].match(numberRx);assert(m,'Unparsed maximum '+id);
 t[j]=t[j].slice(0,m.index)+fmt(cap*scale)+t[j].slice(m.index+m[0].length);
 v[i]=render(t);
}
const digest=crypto.createHash('sha256').update(fs.readFileSync(patchFile)).digest('hex').toUpperCase();
const doc={schema:1,source:'selected numeric candidate manifest; original schedule, IDs, rules and acceptance oracle unchanged',patch_sha256:digest,baseline_signature:patch.baseline_signature,baseline_guard:patch.baseline_guard,changes};
const note='\n\n### V2.1 balance amendment\n\nSelected numeric amendment: ARKANOID_LEGION_BALANCE_AMENDMENT_V2_1.json (SHA-256 of candidate manifest '+digest+'). This changes only the listed numeric parameters. Approved schedules, admission policy and acceptance thresholds remain unchanged.\n';
fs.writeFileSync(path.join(target,design),d.join('\n')+note);
fs.writeFileSync(path.join(target,plan),v.join('\n')+note);
fs.writeFileSync(path.join(target,amendment),JSON.stringify(doc,null,2)+'\n');
console.log('LEGION_BALANCE_SPEC_RECONCILED '+digest);

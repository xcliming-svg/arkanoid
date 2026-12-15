// Restore only the six approved game-use sprites from a protected CI secret.
// No source pack, raw asset archive, or base64 payload belongs in public Git.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root=resolve(fileURLToPath(new URL('..',import.meta.url)));
const dir=join(root,'local','drop_economy');
const approved={
  'normal.png':[7,7,'5C84689AD07B2F5EA92C46F0C123A461C6045666D5ADA7A32C5169F1D3DF5232'],
  'fire.png':[7,7,'C91EF017BEE4254CDCB4E295A9B34A86FE3B4C0864028E0E731B9C6E9B24486B'],
  'ice.png':[7,7,'AD81B01C5352198EF10EAEC2ECBA84E5718A33D2DAB77B9EB1663C43B48BF480'],
  'explosion.png':[7,7,'C91EF017BEE4254CDCB4E295A9B34A86FE3B4C0864028E0E731B9C6E9B24486B'],
  'coin.png':[9,9,'ED36F0E13CFDA02CE93F7ABF62E16F6D2F88580170E6560000F48563068379F7'],
  'heart.png':[9,8,'D8AC54C9929B482619C8C53F8032DF01985F99E0CFB916680E9FEB24C797D14D'],
};
function verify(name,bytes){
  const [w,h,hash]=approved[name];
  const actual=createHash('sha256').update(bytes).digest('hex').toUpperCase();
  if(bytes.length<24||bytes.length>65536||bytes.subarray(0,8).toString('hex')!=='89504e470d0a1a0a'||bytes.toString('ascii',12,16)!=='IHDR'||bytes.readUInt32BE(16)!==w||bytes.readUInt32BE(20)!==h||actual!==hash)
    throw Error('Unapproved drop texture: '+name);
  return bytes;
}
const mode=process.argv[2];
if(mode==='--encode'){
  const payload={};
  for(const name of Object.keys(approved)) payload[name]=verify(name,readFileSync(join(dir,name))).toString('base64');
  // Output is intended for a secret-setting command's stdin, not a log.
  process.stdout.write(JSON.stringify(payload));
}else if(mode==='--restore'){
  const raw=process.env.ARKANOID_DROP_TEXTURES;
  if(!raw||raw.length>48000) throw Error('Missing or invalid protected drop-texture payload');
  let data;
  try{data=JSON.parse(raw);}catch{throw Error('Invalid drop-texture payload JSON');}
  if(!data||typeof data!=='object'||Array.isArray(data)||Object.keys(data).length!==Object.keys(approved).length||Object.keys(data).some(k=>!Object.hasOwn(approved,k)))
    throw Error('Unexpected drop-texture payload keys');
  const decoded={};
  for(const name of Object.keys(approved)){
    if(typeof data[name]!=='string'||!/^[A-Za-z0-9+/]+={0,2}$/.test(data[name])) throw Error('Invalid base64 texture: '+name);
    const bytes=Buffer.from(data[name],'base64');
    if(bytes.toString('base64')!==data[name]) throw Error('Noncanonical base64 texture: '+name);
    decoded[name]=verify(name,bytes);
    const dest=join(dir,name);
    if(existsSync(dest)) verify(name,readFileSync(dest));
  }
  mkdirSync(dir,{recursive:true});
  for(const name of Object.keys(approved)){
    const dest=join(dir,name);
    if(!existsSync(dest)) writeFileSync(dest,decoded[name],{flag:'wx'});
    console.log('DROP_TEXTURE_READY '+name+' '+approved[name][0]+'x'+approved[name][1]);
  }
  console.log('ARKANOID_DROP_TEXTURES_READY 6/6');
}else{
  throw Error('Usage: node tools/restore_drop_assets.mjs --encode|--restore');
}

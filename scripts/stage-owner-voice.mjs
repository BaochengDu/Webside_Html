// Build-only: public model weights. Never accept or package an owner's reference audio.
import {createHash} from 'node:crypto';
import {createReadStream} from 'node:fs';
import {mkdir,mkdtemp,readFile,rm,stat,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import Bzip from 'seek-bzip';
import tar from 'tar-stream';
const run=promisify(execFile);
const dirName='sherpa-onnx-zipvoice-distill-int8-zh-en-emilia';
const github='https://github.com/k2-fsa/sherpa-onnx/releases/download/';
const model=[github+'tts-models/'+dirName+'.tar.bz2',109162785,'77219c8b40f4ee8d73a7f902305ff6c1128ef9b54461c41b4ca6ed890b6c2803'];
const vocoder=[github+'vocoder-models/vocos_24khz.onnx',54157409,'bcb3b970e384161c4d634f0bb9e999ff1c471b34c9bc0b1049a5014065ed3cc0'];
const files=new Set(['decoder.int8.onnx','encoder.int8.onnx','tokens.txt','lexicon.txt']);
async function download([url,bytes,expected],file){
 await run('curl',['--proto','=https','--proto-redir','=https','--fail','--silent','--show-error',
  '--location','--connect-timeout','15','--max-time','120','--retry','1','--max-filesize',String(bytes),'--output',file,url]);
 if((await stat(file)).size!==bytes)throw Error('voice asset size');
 const hash=createHash('sha256');
 for await(const part of createReadStream(file))hash.update(part);
 if(hash.digest('hex')!==expected)throw Error('voice asset hash');
}
async function unpack(buffer,dir){
 const extract=tar.extract(),seen=new Set();
 await new Promise((resolve,reject)=>{
  extract.on('error',reject);extract.on('finish',resolve);
  extract.on('entry',(h,s,next)=>{
   const name=h.name.startsWith(dirName+'/')?h.name.slice(dirName.length+1):'';
   if(!files.has(name)){s.on('end',next);s.resume();return;}
   if(h.type!=='file'||seen.has(name)||h.size<=0||h.size>140000000){s.destroy();extract.destroy(Error('invalid voice archive'));return;}
   seen.add(name);
   writeFile(join(dir,name),s).then(()=>next(),e=>extract.destroy(e));
  });
  try{extract.end(Bzip.decode(buffer));}catch(e){reject(e);}
 });
 if(seen.size!==files.size)throw Error('missing voice weights');
}
const dir='api/_private/owner-voice-assets';
const temp=await mkdtemp(join(tmpdir(),'bowen-voice-build-'));
try{
 const archive=join(temp,'zipvoice.tbz'),voc=join(temp,'vocos.onnx');
 await Promise.all([download(model,archive),download(vocoder,voc)]);
 await mkdir(dir,{recursive:true});
 await unpack(await readFile(archive),dir);
 await writeFile(join(dir,'vocoder.onnx'),await readFile(voc));
 await writeFile(join(dir,'build.ready'),'zipvoice-int8-1\n');
 console.log('Verified and staged ZipVoice weights and vocoder (no user voice files).');
}finally{await rm(temp,{recursive:true,force:true}).catch(()=>{});}

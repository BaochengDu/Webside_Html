import {createHash} from 'node:crypto';
import {mkdtemp,writeFile,rm} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import Bzip from 'seek-bzip';
import tar from 'tar-stream';
import sherpa from 'sherpa-onnx-node';
const dirName='sherpa-onnx-zipvoice-distill-int8-zh-en-emilia';
const github='https://github.com/k2-fsa/sherpa-onnx/releases/download/';
const manifest=[
 [github+'tts-models/'+dirName+'.tar.bz2',109162785,'77219c8b40f4ee8d73a7f902305ff6c1128ef9b54461c41b4ca6ed890b6c2803'],
 [github+'vocoder-models/vocos_24khz.onnx',54157409,'bcb3b970e384161c4d634f0bb9e999ff1c471b34c9bc0b1049a5014065ed3cc0']
];
const files=new Set(['decoder.int8.onnx','encoder.int8.onnx','tokens.txt','lexicon.txt']);
const bad=()=>Object.assign(new Error('Unavailable voice model assets'),{code:'VOICE_ASSET'});
async function download([url,size,sum],net){
 const r=await net(url,{signal:AbortSignal.timeout(35000)});
 if(!r.ok||!r.body)throw bad();
 const buf=Buffer.allocUnsafe(size);let offset=0;
 const sha=createHash('sha256');
 for await(const chunk of r.body){
  if(offset+chunk.length>size)throw bad();
  sha.update(chunk);buf.set(chunk,offset);offset+=chunk.length;
 }
 if(offset!==size||sha.digest('hex')!==sum)throw bad();
 return buf;
}
async function unpack(buffer,dir){
 const extract=tar.extract();
 const seen=new Set();
 await new Promise((resolve,reject)=>{
  extract.on('error',reject);extract.on('finish',resolve);
  extract.on('entry',(header,stream,next)=>{
   const name=header.name.startsWith(dirName+'/')?header.name.slice(dirName.length+1):'';
   if(!files.has(name)){stream.on('end',next);stream.resume();return;}
   if(header.type!=='file'||seen.has(name)||header.size<=0||header.size>140_000_000){extract.destroy(bad());return;}
   seen.add(name);
   writeFile(join(dir,name),stream,{mode:0o600}).then(()=>next(),e=>extract.destroy(e));
  });
  try{extract.end(Bzip.decode(buffer));}catch(e){reject(e);}
 });
 if(seen.size!==files.size)throw bad();
}
export async function openTts({net=fetch}={}){
 const dir=await mkdtemp(join(tmpdir(),'tongchat-zv-'));
 try{
  const [archive,vocoder]=await Promise.all(manifest.map(p=>download(p,net)));
  await Promise.all([unpack(archive,dir),writeFile(join(dir,'vocoder.onnx'),vocoder,{mode:0o600})]);
  const file=n=>join(dir,n);
  return new sherpa.OfflineTts({model:{zipvoice:{encoder:file('encoder.int8.onnx'),decoder:file('decoder.int8.onnx'),tokens:file('tokens.txt'),lexicon:file('lexicon.txt'),vocoder:file('vocoder.onnx')},provider:'cpu',numThreads:1,debug:false},maxNumSentences:1});
 }finally{await rm(dir,{recursive:true,force:true}).catch(()=>{});}
}
export function decodeReference(wav){
 if(wav.toString('ascii',0,4)!=='RIFF'||wav.toString('ascii',8,12)!=='WAVE')throw Error('wav');
 let p=12,fmt=false;
 while(p+8<=wav.length){
  const type=wav.toString('ascii',p,p+4),length=wav.readUInt32LE(p+4);p+=8;
  if(p+length>wav.length)throw Error('wav length');
  if(type==='fmt '){
   if(length<16||wav.readUInt16LE(p)!==1||wav.readUInt16LE(p+2)!==1||
    wav.readUInt32LE(p+4)!==24000||wav.readUInt16LE(p+14)!==16)throw Error('wav format');
   fmt=true;
  }
  if(type==='data'&&fmt&&length%2===0){
   const a=new Float32Array(length/2);
   for(let i=0;i<a.length;i++)a[i]=wav.readInt16LE(p+i*2)/32768;
   return a;
  }
  p+=length+(length%2);
 }
 throw Error('wav data');
}
const textRef='哎，我刚下班，路上还挺堵的。你今天怎么样？我本来想回去打一把游戏，结果一到家就想躺着。算了，先吃点东西，有空晚点再聊。';
export function renderWav(samples,rate){
 if(rate!==24000||!samples?.length||samples.length>rate*30)throw Error('invalid speech');
 // Smooth to listening bandwidth, attenuate quiet gaps, then downsample to 16 kHz for the test.
 const smooth=new Float32Array(samples.length);let lp=0,env=0;
 for(let i=0;i<samples.length;i++){
  const x=samples[i];if(!Number.isFinite(x))throw Error('bad sample');
  lp+=.55*(x-lp);
  env+=(Math.abs(lp)>env ? .008 : .0007)*(Math.abs(lp)-env);
  smooth[i]=lp*(.35+.65*Math.min(1,env/.008));
 }
 const n=Math.floor(smooth.length*2/3),b=Buffer.alloc(44+n*2);
 b.write('RIFF',0);b.writeUInt32LE(b.length-8,4);b.write('WAVEfmt ',8);
 b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(1,22);
 b.writeUInt32LE(16000,24);b.writeUInt32LE(32000,28);b.writeUInt16LE(2,32);b.writeUInt16LE(16,34);
 b.write('data',36);b.writeUInt32LE(n*2,40);
 let peak=0;for(const x of smooth)peak=Math.max(peak,Math.abs(x));
 if(peak<.012)throw Error('silent speech');
 const gain=Math.min(1.6,.85/peak);
 for(let i=0;i<n;i++){const p=Math.floor(i*1.5);const x=i%2?(smooth[p]+smooth[p+1])/2:smooth[p];b.writeInt16LE(Math.round(x*gain*32767),44+i*2);}
 return b;
}
let cached;
export async function synthesize(text,reference,{load=openTts}={}){
 const samples=decodeReference(reference);
 cached??=load().catch(e=>{cached=undefined;throw e;});
 const tts=await cached;
 const a=await tts.generateAsync({text,generationConfig:{referenceAudio:samples,referenceSampleRate:24000,referenceText:textRef,numSteps:4,extra:{min_char_in_sentence:'28'}}});
 return renderWav(a.samples,a.sampleRate);
}

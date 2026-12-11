import {readFile} from 'node:fs/promises';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import sherpa from 'sherpa-onnx-node';

export async function openTts(){
 const choices=[fileURLToPath(new URL('./owner-voice-assets/',import.meta.url)),join(process.cwd(),'api','_private','owner-voice-assets')];
 for(const dir of new Set(choices)){
  const ready=await readFile(join(dir,'build.ready'),'utf8').catch(()=>null);
  if(ready?.trim()!=='zipvoice-int8-1')continue;
  const file=n=>join(dir,n);
  return new sherpa.OfflineTts({model:{zipvoice:{encoder:file('encoder.int8.onnx'),decoder:file('decoder.int8.onnx'),tokens:file('tokens.txt'),lexicon:file('lexicon.txt'),vocoder:file('vocoder.onnx')},provider:'cpu',numThreads:1,debug:false},maxNumSentences:1});
 }
 throw Object.assign(new Error('Voice model has not been bundled'),{code:'VOICE_ASSET'});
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

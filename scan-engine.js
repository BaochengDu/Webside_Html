export const fallback = () => [[.035,.035],[.965,.035],[.965,.965],[.035,.965]];
const cross = (a,b,c) => (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);
const area = p => Math.abs(p.reduce((a,b,i)=>{const c=p[(i+1)%p.length];return a+b[0]*c[1]-b[1]*c[0]},0))/2;
export const valid = p => area(p)>.003 && p.every((a,i)=>cross(a,p[(i+1)%4],p[(i+2)%4])>.0003);
function hull(points){
  points.sort((a,b)=>a[0]-b[0]||a[1]-b[1]);
  const part = ps => {const a=[];for(const p of ps){while(a.length>1&&cross(a.at(-2),a.at(-1),p)<=0)a.pop();a.push(p)}return a.slice(0,-1)};
  return [...part(points),...part(points.reverse())];
}
export function findEdges({data,width:w,height:h}){
  const n=w*h, gray=new Uint8Array(n), hist=new Int32Array(256);
  for(let i=0;i<n;i++){let j=i*4;hist[gray[i]=Math.round(.299*data[j]+.587*data[j+1]+.114*data[j+2])]++}
  let total=hist.reduce((v,c,i)=>v+c*i,0), a=0,b=0,best=0,t=0;
  for(let i=0;i<256;i++){a+=hist[i];b+=hist[i]*i;if(!a||a===n)continue;const d=b/a-(total-b)/(n-a),score=a*(n-a)*d*d;if(score>best){best=score;t=i}}
  if(best/(n*n)<90)return null;
  let choice=null, rank=0;
  for(const light of [true,false]){
    const seen=new Uint8Array(n), queue=new Int32Array(n);
    const matches=i=>light?gray[i]>t:gray[i]<=t;
    for(let i=0;i<n;i++){
      if(seen[i]||!matches(i))continue;
      let end=1,rim=0;queue[0]=i;seen[i]=1;const edge=[];
      for(let j=0;j<end;j++){
        const k=queue[j], x=k%w,y=(k/w)|0;
        if(!x||!y||x===w-1||y===h-1)rim++;
        let border=false;
        for(const z of [x?k-1:-1,x<w-1?k+1:-1,y?k-w:-1,y<h-1?k+w:-1]){
          if(z<0||!matches(z)){border=true;continue}
          if(!seen[z]){seen[z]=1;queue[end++]=z}
        }
        if(border)edge.push([x/w,y/h]);
      }
      if(end<n*.055||rim>Math.min(w,h)*.6||edge.length<4)continue;
      const p=hull(edge), orig=area(p);
      if(orig<.065||orig>.96||end/n/orig<.60)continue;
      while(p.length>4){
        let index=0,loss=Infinity;
        p.forEach((v,j)=>{let l=cross(p[(j+p.length-1)%p.length],v,p[(j+1)%p.length]);if(l<loss){loss=l;index=j}});
        p.splice(index,1);
      }
      if(p.length!==4||!valid(p)||area(p)/orig<.78)continue;
      const score=area(p)*(light?1.12:1)*(end/n/orig);
      if(score>rank){rank=score;const j=p.reduce((m,v,k)=>v[0]+v[1]<p[m][0]+p[m][1]?k:m,0);choice=p.slice(j).concat(p.slice(0,j))}
    }
  }
  return choice;
}
const lim=(n,lo,hi)=>Math.max(lo,Math.min(hi,n));
// Flat scan palette. Only existing chromatic pixels retain color; the light
// paper and neutral ink use the same local contrast as the black/white mode.
const scanInks=[
  [197,24,44],[207,89,26],[181,138,21],[108,143,30],
  [32,126,57],[16,126,94],[17,124,139],[31,105,168],
  [49,76,165],[98,62,152],[145,46,137],[181,44,97],
];
function scanInk(r,g,b,gray,background){
  const high=Math.max(r,g,b), low=Math.min(r,g,b), spread=high-low;
  if(spread<Math.max(21,high*.15) || (gray>background-8 && spread<44))return null;
  const hue=high===r?(g-b)/spread:high===g?2+(b-r)/spread:4+(r-g)/spread;
  return scanInks[(Math.round(hue*2)+12)%12];
}
export function rectify(src,p,mode,cap=2400){
  const sw=src.width,sh=src.height,d=src.data;
  const q=p.map(([x,y])=>[x*(sw-1),y*(sh-1)]);
  const len=([x,y],[a,b])=>Math.hypot(x-a,y-b);
  const dw=(len(q[0],q[1])+len(q[2],q[3]))/2,dh=(len(q[0],q[3])+len(q[1],q[2]))/2,k=Math.min(1,cap/Math.max(dw,dh));
  const w=Math.max(2,Math.round(dw*k)),h=Math.max(2,Math.round(dh*k)),out=new Uint8ClampedArray(w*h*4);
  const [[x0,y0],[x1,y1],[x2,y2],[x3,y3]]=q;
  const dx1=x1-x2,dx2=x3-x2,sx=x0-x1+x2-x3,dy1=y1-y2,dy2=y3-y2,sy=y0-y1+y2-y3,det=dx1*dy2-dx2*dy1;
  const g=(sx*dy2-dx2*sy)/det,f=(dx1*sy-sx*dy1)/det;
  const a=x1-x0+g*x1,b=x3-x0+f*x3,c=y1-y0+g*y1,e=y3-y0+f*y3;
  const flat=mode==='bw'||mode==='ink';
  const lum=new Uint8Array(flat?w*h:0);
  for(let j=0;j<h;j++){const v=j/(h-1);for(let i=0;i<w;i++){
    const u=i/(w-1),r=1+g*u+f*v,x=lim((a*u+b*v+x0)/r,0,sw-1),y=lim((c*u+e*v+y0)/r,0,sh-1);
    const m=Math.floor(x),n=Math.floor(y),fx=x-m,fy=y-n,at=(n*sw+m)*4,rx=m<sw-1?4:0,by=n<sh-1?sw*4:0,o=(j*w+i)*4;
    for(let z=0;z<3;z++){const s=at+z;out[o+z]=(1-fy)*((1-fx)*d[s]+fx*d[s+rx])+fy*((1-fx)*d[s+by]+fx*d[s+by+rx])}
    out[o+3]=255;
    if(flat||mode==='gray'){const gray=Math.round(.299*out[o]+.587*out[o+1]+.114*out[o+2]);if(flat)lum[j*w+i]=gray;else out[o]=out[o+1]=out[o+2]=gray;}
  }}
  if(flat){
    const stride=w+1, sum=new Uint32Array(stride*(h+1)), radius=Math.max(6,Math.round(Math.min(w,h)*.035));
    for(let y=1;y<=h;y++){let s=0;for(let x=1;x<=w;x++){s+=lum[(y-1)*w+x-1];sum[y*stride+x]=s+sum[(y-1)*stride+x]}}
    for(let y=0;y<h;y++){const y0=Math.max(0,y-radius),y1=Math.min(h,y+radius+1);for(let x=0;x<w;x++){
      const x0=Math.max(0,x-radius),x1=Math.min(w,x+radius+1),mean=(sum[y1*stride+x1]-sum[y0*stride+x1]-sum[y1*stride+x0]+sum[y0*stride+x0])/((x1-x0)*(y1-y0));
      const i=y*w+x,o=i*4,gray=lum[i];
      const level=gray<Math.min(132,mean-6)||gray<mean-Math.max(9,mean*.11)?0:255;
      const ink=mode==='ink'?scanInk(out[o],out[o+1],out[o+2],gray,mean):null;
      if(ink){out[o]=ink[0];out[o+1]=ink[1];out[o+2]=ink[2];}
      else out[o]=out[o+1]=out[o+2]=level;
    }}
  }
  return new ImageData(out,w,h);
}
// Minimal image-only PDF. JPEG data stays in memory; no library or network required.
export function makePdf(pages){
  const parts=[], positions=[0], enc=new TextEncoder();let size=0;
  const add=chunk=>{if(typeof chunk==='string')chunk=enc.encode(chunk);size+=chunk.byteLength;parts.push(chunk)};
  const obj=(id,str)=>{positions[id]=size;add(id+' 0 obj\n'+str+'\nendobj\n')};
  const stream=(id,dict,bytes)=>{positions[id]=size;add(id+' 0 obj\n<< '+dict+' /Length '+bytes.byteLength+' >>\nstream\n');add(bytes);add('\nendstream\nendobj\n')};
  add('%PDF-1.4\n');add(new Uint8Array([37,226,227,207,211,10]));
  obj(1,'<< /Type /Catalog /Pages 2 0 R >>');
  obj(2,'<< /Type /Pages /Count '+pages.length+' /Kids ['+pages.map((_,i)=>(3+3*i)+' 0 R').join(' ')+'] >>');
  pages.forEach(({width,height,bytes},i)=>{
    const id=3+3*i,w=width>=height?842:595,h=width>=height?595:842;
    const k=Math.min((w-32)/width,(h-32)/height),iw=(width*k).toFixed(3),ih=(height*k).toFixed(3);
    const x=((w-iw)/2).toFixed(3),y=((h-ih)/2).toFixed(3);
    obj(id,'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 '+w+' '+h+'] /Resources << /XObject << /Im '+(id+1)+' 0 R >> >> /Contents '+(id+2)+' 0 R >>');
    stream(id+1,'/Type /XObject /Subtype /Image /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Width '+width+' /Height '+height,bytes);
    stream(id+2,'',enc.encode('q '+iw+' 0 0 '+ih+' '+x+' '+y+' cm /Im Do Q\n'));
  });
  const start=size;
  add('xref\n0 '+positions.length+'\n0000000000 65535 f \n');
  for(const p of positions.slice(1)) add(String(p).padStart(10,'0')+' 00000 n \n');
  add('trailer\n<< /Size '+positions.length+' /Root 1 0 R >>\nstartxref\n'+start+'\n%%EOF\n');
  return new Blob(parts,{type:'application/pdf'});
}

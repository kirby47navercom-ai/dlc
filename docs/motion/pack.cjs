// Pack a chosen sequence of ComfyUI PNGs. No interpolation or scaling.
// Node.js + ffmpeg. Arguments: ComfyUI output/dlc-detective, empty destination,
// motion manifest, optional list of clip names.
const fs=require('node:fs');
const path=require('node:path');
const {execFileSync}=require('node:child_process');
const [src,out,config,...only]=process.argv.slice(2);
if(!config) throw Error("node pack.cjs INPUT OUTPUT clips.json [idle run ...]");
const plan=JSON.parse(fs.readFileSync(config,'utf8'));
const side=576, foot=532, frameBytes=side*side*4;
const ff=(args,input)=>execFileSync('ffmpeg',['-v','error','-nostdin',...args],{input,maxBuffer:96000000});
const sub=name=>path.join(out,name);
for(const dir of ['ink','sheets','clips','video']) fs.mkdirSync(sub(dir),{recursive:true});

const clamp=v=>Math.max(0,Math.min(1,v));
function matte(frame, walking){
  // Mark white background components, including the gaps between hair strands.
  // Enclosed eye highlights and the white neck frill are part of the original ink.
  const mask=new Uint8Array(side*side), queue=new Int32Array(side*side);
  for(let i=0;i<mask.length;i++)
    if(Math.min(frame[4*i],frame[4*i+1],frame[4*i+2])>=227) mask[i]=1;
  for(let n=0;n<mask.length;n++){
    if(mask[n]!==1) continue;
    let length=1, x0=side,x1=0,y0=side,y1=0;
    mask[n]=2; queue[0]=n;
    for(let j=0;j<length;j++){
      const p=queue[j],x=p%side,y=Math.floor(p/side);
      x0=Math.min(x0,x);x1=Math.max(x1,x);y0=Math.min(y0,y);y1=Math.max(y1,y);
      for(const adj of [p-1,p+1,p-side,p+side]){
        if(mask[adj]===1){mask[adj]=2;queue[length++]=adj;}
      }
    }
    const detail = walking
      ? (x0>=307 && x1<457 && y0>138 && y1<263) || (x0>=333 && x1<409 && y0>247 && y1<331)
      : x0>=55 && x1<520 && y0>38 && y1<348 && length < 290 && x1-x0<30 && y1-y0<33;
    if(length<12 || detail) for(let j=0;j<length;j++) mask[queue[j]]=0;
  }
  const nearWhite=n=>mask[n-1] || mask[n+1] || mask[n-side] || mask[n+side]
    || mask[n-side+1] || mask[n+side+1] || mask[n-side-1] || mask[n+side-1];
  let bottom=0, top=side, left=side, right=0;
  for(let y=0,i=0;y<side;y++) for(let x=0;x<side;x++,i+=4){
    let a=1;
    if(mask[i/4]) a=0;
    else if(nearWhite(i/4)){
      a=clamp((255-Math.min(frame[i],frame[i+1],frame[i+2]))/225);
      for(let c=0;c<3;c++) frame[i+c]=Math.round(255*clamp(1-(255-frame[i+c])/(255*a)));
    }
    frame[i+3]=Math.round(255*a);
    if(!a) frame.fill(0,i,i+3);
    if(frame[i+3]>=120){
      bottom=Math.max(bottom,y+1); top=Math.min(top,y);
      left=Math.min(left,x);right=Math.max(right,x+1);
    }
  }
  if(bottom<250 || bottom>side-4 || top<4 || left<4 || right>side-4)
    throw Error("Check framing: "+JSON.stringify({left,top,right,bottom}));
  return {left,top,right,bottom,height:bottom-top};
};

const offsets=[];
for(let y=-3;y<=3;y++) for(let x=-3;x<=3;x++){
  const alpha=clamp(3.15-Math.hypot(x,y));
  if(alpha>0) offsets.push([(y*side+x)*4,alpha]);
}
function outline(p){
  const ink=Buffer.from(p);
  for(let i=4*side*4;i<frameBytes-4*side*4;i+=4){
    if(ink[i+3]===255) continue;
    let border=0;
    for(const [shift,factor] of offsets){
      border=Math.max(border,factor*ink[i+shift+3]);
      if(border===255) break;
    }
    if(border===0) continue;
    const cover=ink[i+3]/255, alpha=cover+border/255*(1-cover);
    for(let c=0;c<3;c++)
      p[i+c]=Math.round((ink[i+c]*cover+255*(alpha-cover))/alpha);
    p[i+3]=Math.round(255*alpha);
  }
}

function sheet(file,frames,cols) {
  const w=cols*side,h=Math.ceil(frames.length/cols)*side;
  const buf=Buffer.alloc(w*h*4);
  for(const [j,p] of frames.entries()) for(let y=0;y<side;y++) {
    const to=((Math.floor(j/cols)*side+y)*w+(j%cols)*side)*4;
    p.copy(buf,to,y*side*4,(y+1)*side*4);
  }
  ff(['-f','rawvideo','-pixel_format','rgba','-s',w+'x'+h,'-i','-','-frames:v','1',
    '-compression_level','8','-y',file],buf);
}
// One fixed white frame, centered on the same horizontal pivot as the Godot
// actor. Preview at 24 drawings per second. Omit the closing copy in the sheet.
function video(name,spec,frames) {
  const width=768, bytes=width*side*4;
  const buf=Buffer.alloc(bytes*(frames.length+(spec.loop?1:0)));
  for (const [j,frame] of frames.entries()) {
    const pivot=Array.isArray(spec.x)?spec.x[j]:spec.x;
    const x=width/2-pivot;
    if(x<0 || x+side>width) throw Error('Video frame too small for '+name);
    for(let y=0;y<side;y++) {
      const to=(j*side*width+y*width+x)*4;
      frame.copy(buf,to,y*side*4,(y+1)*side*4);
    }
  }
  if(spec.loop) buf.copy(buf,bytes*frames.length,0,bytes);
  const file=sub('video/'+name+'.mp4');
  const overlay='color=c=white:s='+width+'x'+side+':r=24,format=rgb24[bg];'+
    '[bg][0:v]overlay=shortest=1:format=rgb,format=yuv420p';
  ff(['-f','rawvideo','-pixel_format','rgba','-s',width+'x'+side,'-framerate','24','-i','-',
    '-filter_complex',overlay,'-c:v','libx264','-qp','0','-g','1','-an','-movflags','+faststart','-y',file],buf);
  const hashes=ff(['-i',file,'-f','framemd5','-']).toString().split(/\r?\n/)
    .filter(line=>line.startsWith('0,')).map(line=>line.split(',').pop().trim());
  if(hashes.length!==buf.length/bytes || (spec.loop && hashes[0]!==hashes.at(-1)))
    throw Error('Invalid frame count or loop seam for '+name);
}
function pack(name,spec) {
  let cache=new Map();
  const frames=[], samples=[];
  for(const [j,entry] of spec.frames.entries()) {
    const [take,n]=Array.isArray(entry)?entry:[spec.take,entry];
    if(!cache.has(take)){
      const input=ff(['-start_number',String(spec.start||1),'-i',path.join(src,take,'f_%05d_.png'),
        '-frames:v','39','-pix_fmt','rgba','-f','rawvideo','-']);
      if(input.length!==39*frameBytes) throw Error('Expected 39 frames in '+take);
      cache.set(take,input);
    }
    const frame=Buffer.from(cache.get(take).subarray(n*frameBytes,(n+1)*frameBytes));
    const bounds=matte(frame, name==='walk');
    // Ground-plane alignment uses only a translation. Airborne samples may
    // retain clearance above the common boot line.
    const lift=spec.lift?.[j]??0;
    const shift=foot-bounds.bottom-lift;
    if (bounds.top+shift<4) throw Error('Not enough padding above '+name+'/'+n+' '+JSON.stringify(bounds));
    const p=Buffer.alloc(frameBytes);
    frame.copy(p, Math.max(0,shift)*side*4,Math.max(0,-shift)*side*4,
      frameBytes-Math.max(0,shift)*side*4);
    frames.push(p);
    samples.push({take,n,shift,lift,...bounds});
  }
  const grid=spec.cols||Math.min(frames.length,6);
  const dest=sub('ink/'+name+'.png');
  sheet(dest,frames,grid);
  for(const p of frames) outline(p);
  sheet(sub('sheets/'+name+'.png'),frames,grid);
  video(name,spec,frames);
  fs.writeFileSync(sub('clips/'+name+'.json'),JSON.stringify({cell:[side,side],origin:[spec.x,foot],cols:grid,samples},null,2)+'\n');
  console.log(name,frames.length,'heights',samples.map(x=>x.height).join(','));
}
for(const [name,spec] of Object.entries(plan)) if(!only.length||only.includes(name)) pack(name,spec);

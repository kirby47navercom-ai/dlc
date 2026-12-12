// Node.js + FFmpeg. Pack the lossless PNG stream saved by the accompanying
// ComfyUI graph. No frame synthesis, resizing or horizontal tracking.
const fs = require('node:fs');
const path = require('node:path');
const {execFileSync} = require('node:child_process');
const [src,out,first='1'] = process.argv.slice(2);
if (!src || !out) throw Error("node pack-walk.cjs INPUT_FOLDER OUTPUT_FOLDER [first number]");
const side=576, foot=532, count=38, frameBytes=side*side*4;
const clamp=v=>Math.max(0,Math.min(1,v));
const ff=(args,input)=>execFileSync("ffmpeg",["-v","error","-nostdin",...args],{input,maxBuffer:96000000});
const input=ff(["-start_number",first,"-i",path.join(src,"f_%05d_.png"),"-frames:v","39","-pix_fmt","rgba","-f","rawvideo","-"]);
if (input.length!==39*frameBytes) throw Error("Expected 39 frames of 576 by 576");
const seq=path.join(out,"frames");
fs.mkdirSync(seq,{recursive:true});
const rgba=Buffer.alloc(frameBytes*(count+1));
const bounds=[];
const matte=(frame)=>{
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
    const face=x0>=307 && x1<457 && y0>138 && y1<263;
    const collar=x0>=333 && x1<409 && y0>247 && y1<331;
    if(length<12 || face || collar) for(let j=0;j<length;j++) mask[queue[j]]=0;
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
  if(bottom<500 || bottom>546 || top<18 || left<15 || right>side-15)
    throw Error("Check key and framing: "+JSON.stringify({bottom,top,left,right}));
  bounds.push({left,top,right,bottom,height:bottom-top});
  return foot-bottom;
};
for(let i=0;i<count;i++){
  const p=input.subarray(i*frameBytes,(i+1)*frameBytes);
  const dy=matte(p);
  p.copy(rgba, i*frameBytes+Math.max(0,dy)*side*4, Math.max(0,-dy)*side*4,frameBytes-Math.max(0,dy)*side*4);
}
// Exact endpoint for the one-shot video. Exclude it from both repeating atlases.
const raw=(w,h)=>["-f","rawvideo","-pix_fmt","rgba","-s",w+"x"+h,"-framerate","24","-i","-"];

function sheet(name,ids,cols){
  const w=cols*side,h=Math.ceil(ids.length/cols)*side;
  const data=Buffer.alloc(w*h*4);
  for(const [j,i] of ids.entries()) for(let y=0;y<side;y++){
    let start=i*frameBytes+y*side*4;
    let to=((Math.floor(j/cols)*side+y)*w+(j%cols)*side)*4;
    rgba.copy(data,to,start,start+side*4);
  }
  ff([...raw(w,h),"-frames:v","1","-compression_level","8","-y",path.join(out,name+".png")],data);
}
const all=Array.from({length:count},(_,i)=>i);
const game=Array.from({length:24},(_,i)=>Math.round(i*count/24));
// In Godot the shared character shader supplies the keyline. Only add it
// to standalone frames and atlases, so it cannot stack up in the game.
sheet("walk_ink",game,6);
const offsets=[];
for(let y=-3;y<=3;y++) for(let x=-3;x<=3;x++){
  const alpha=clamp(3.15-Math.hypot(x,y));
  if(alpha>0) offsets.push([(y*side+x)*4,alpha]);
}
for(let n=0;n<count;n++){
  const p=rgba.subarray(n*frameBytes,(n+1)*frameBytes), ink=Buffer.from(p);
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
rgba.copy(rgba,count*frameBytes,0,frameBytes);
ff([...raw(side,side),"-start_number","0","-compression_level","7","-y",path.join(seq,"walk_%02d.png")],rgba);
sheet("walk_full",all,7);
sheet("walk_cycle",game,6);
const info={cell:[side,side],anchor:[354,foot],fps:24,columns:{walk_full:7,walk_cycle:6},full:all,game,bounds};
fs.writeFileSync(path.join(out,"walk.json"),JSON.stringify(info,null,2)+"\n");
console.log("Game frames",game,"Heights",game.map(i=>bounds[i].height));

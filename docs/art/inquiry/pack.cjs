// ComfyUI Portable FL2V. Pack source PNGs only, always write to a separate directory.
'use strict'
const {execFileSync} = require('node:child_process')
const fs = require('node:fs')
const path = require('node:path')
const source = process.argv[2]
const destination = process.argv[3]
if (!destination || !process.argv[4]) throw Error('node pack.cjs clips packed obj_horn pause exchange ...')
fs.mkdirSync(destination, {recursive:true})
const evidence = new Set(['pause','replace','cups','flower','punch','paper','wing','consent'])
function ffmpeg(args,input) {
  return execFileSync('ffmpeg',['-v','error','-nostdin','-y','-threads','1','-filter_threads','1',...args],{input,maxBuffer:120e6})
}

function matte(pixels, w, h, shot) {
  const area = w * h
  const bg = new Uint8Array(area)
  const queue = new Int32Array(area)
  const threshold = shot === 'exchange' ? 227 : 232
  for (let i = 0, p = 0; i < area; i++, p += 4) {
    if (Math.min(pixels[p], pixels[p + 1], pixels[p + 2]) >= threshold) bg[i] = 1
  }
  function visit(i, n) {
    if (bg[i] === 1) {
      queue[n++] = i
      bg[i] = 2
    }
    return n
  }
  // Keep interior whites such as the reflections in Nora's eyes.
  for (let i = 0; i < area; i++) {
    if (bg[i] !== 1) continue
    let n = visit(i, 0), left = w, right = 0, top = h, bottom = 0
    for (let j = 0; j < n; j++) {
      const pos = queue[j], x = pos % w, y = Math.floor(pos / w)
      left = Math.min(left, x)
      right = Math.max(right, x)
      top = Math.min(top, y)
      bottom = Math.max(bottom, y)
      if (x > 0) n = visit(pos - 1, n)
      if (x < w - 1) n = visit(pos + 1, n)
      n = visit(pos - w, n)
      n = visit(pos + w, n)
    }
    const edge = left === 0 || top === 0 || right === w - 1 || bottom === h - 1
    // Only open the two loops of Otto's key, never his eye reflections.
    const gap = shot === 'exchange' ? n > 35 && (right < w*.31 || left > w*.43 && right < w*.62)
      : shot === 'ottoTalk' ? n > 38 && right < w*.49 && bottom < h*.44
      : n > (shot === 'cart' ? 9 : 86) && (shot !== 'meter' || top < h * .12)
    if (!edge && !gap) {
      for (let j = 0; j < n; j++) bg[queue[j]] = 0
    }
  }

  // Isolated glints made by the model outside the projector are not part of the mechanism.
  if (shot === 'film') {
    const seen = new Uint8Array(area)
    for (let i=0;i<area;i++) {
      if (bg[i] || seen[i]) continue
      let n=1
      queue[0]=i
      seen[i]=1
      for (let j=0;j<n;j++) {
        const p=queue[j]
        for (const near of [p-w,p+w,p-1,p+1]) {
          if (near<0 || near>=area || bg[near] || seen[near]) continue
          seen[near]=1
          queue[n++]=near
        }
      }
      if (n<140) for (let j=0;j<n;j++) bg[queue[j]]=2
    }
  }
  // Keep a sub-pixel white edge at display size. Avoid erasing highlights on brass.
  for (let i = 0, p = 0; i < area; i++, p += 4) {
    if (shot === 'film' && i%w>=212 && i>=w*185) { pixels[p+3]=0; continue }
    // The field material supplies its own outline. Remove white spill before downsampling.
    if (shot === 'exchange') {
      if (bg[i]) pixels.fill(0,p,p+4)
      else if (bg[i-1] || bg[i+1] || bg[i-w] || bg[i+w]) {
        const a = Math.min(1,(255-Math.min(pixels[p],pixels[p+1],pixels[p+2]))/225)
        for (let c=p;c<p+3;c++) pixels[c]=Math.max(0,Math.round(255-(255-pixels[c])/a))
        pixels[p+3]=Math.round(255*a)
      }
      continue
    }
    if (!bg[i]) continue
    const edge = !bg[i - 1] || !bg[i + 1] || !bg[i - w] || !bg[i + w]
    pixels[p+3] = edge && i>w && i<area-w && i%w>0 && i%w<w-1 ? 144 : 0
  }
}

function exchange() {
  const w=896, h=512, step=w*h*4
  const clips=[['wait','guard','guard'],['draw','guard','offer'],
    ['extend','offer','contact'],['release','contact','receive']]
  const rows=[]
  for (const [id,first,last] of clips) {
    const pixels=ffmpeg(['-start_number','1','-i',path.join(source,id,'f_%05d_.png'),
      '-vf',"select='not(mod(n,2))',format=rgba",'-fps_mode','passthrough','-f','rawvideo','-'])
    if (pixels.length!==step*20) throw Error('Expected 39 frames in '+id)
    // Reuse the original cels at both ends. Adjacent clips meet at exactly the same pose.
    for (const [i,key] of [[0,first],[19,last]]) {
      const pose=ffmpeg(['-i',path.join(__dirname,'input',key+'.png'),'-pix_fmt','rgba','-f','rawvideo','-'])
      if (pose.length!==step) throw Error('Wrong canvas: '+key)
      pose.copy(pixels,i*step)
    }
    for (let i=0;i<20;i++) matte(pixels.subarray(i*step,(i+1)*step),w,h,'exchange')
    rows.push(ffmpeg(['-f','rawvideo','-pix_fmt','rgba','-s','896x512','-i','-',
      '-vf','scale=448:256:flags=lanczos,format=rgba','-f','rawvideo','-'],pixels))
  }
  const dir=path.join(destination,'field')
  fs.mkdirSync(dir,{recursive:true})
  const file=path.join(dir,'boots.webp')
  ffmpeg(['-f','rawvideo','-pix_fmt','rgba','-s','448x256','-i','-',
    '-vf','tile=8x10:color=black@0.0','-frames:v','1','-c:v','libwebp',
    '-compression_level','5','-q:v','96','-pix_fmt','yuva420p',file],Buffer.concat(rows))
  console.log('exchange',fs.statSync(file).size)
}

for (const id of process.argv.slice(4)) {
  if (id === 'exchange') {
    exchange()
    continue
  }
  if (id === 'ottoTalk') {
    // FL2V emits 56 frames at this duration. Preserve one fixed canvas, even
    // when the wing moves beyond the silhouette of the reference pose.
    const w = 460, h = 340, step = w*h*4
    const pixels = ffmpeg(['-start_number','1','-i',path.join(source,id,'f_%05d_.png'),
      '-vf',"select='not(mod(n,2))',crop=736:544:0:0,scale=460:340:flags=lanczos,format=rgba",
      '-fps_mode','passthrough','-f','rawvideo','-'])
    if (pixels.length !== step*28) throw Error('Frame count '+id)
    for (let i=0; i<28; i++) matte(pixels.subarray(step*i,step*(i+1)),w,h,id)
    const file = path.join(destination,'otto.webp')
    ffmpeg(['-f','rawvideo','-pix_fmt','rgba','-s','460x340','-r','12','-i','-',
      '-vf','tile=7x4:color=black@0.0','-frames:v','1','-c:v','libwebp',
      '-compression_level','5','-q:v','96','-pix_fmt','yuva420p',file],pixels)
    console.log(id,fs.statSync(file).size)
    continue
  }
  const plate = evidence.has(id)
  if (!plate && !/^obj_[a-z]+[A-Z]?$/.test(id)) throw Error('Unknown shot: '+id)
  const seq = path.join(source,id,'f_%05d_.png')
  const name = plate ? id : id.substring(4).replace(/[A-Z]$/,'')
  const dir = path.join(destination,plate?'evidence':'reels')
  fs.mkdirSync(dir,{recursive:true})
  const dest = path.join(dir,name+'.webp')
  const frames = plate ? 73 : 39
  for (let i=1; i<=frames; i++) {
    if (!fs.existsSync(seq.replace('%05d',String(i).padStart(5,'0')))) throw Error('Incomplete '+id+' frame '+i)
  }
  const src = ['-start_number','1','-i',seq]
  if (plate) {
    // The claw marks are on the wearer's right. Lettering is applied later in Imprints.
    const facing = id === 'wing' ? 'hflip,' : ''
    ffmpeg([...src,'-vf',"select='not(mod(n,2))',"+facing+"scale=640:366:flags=lanczos,tile=6x6:nb_frames=36",
      '-frames:v','1','-c:v','libwebp','-quality','88','-compression_level','5',dest])
  } else {
    const w=288, step=w*w*4, count=20
    const pixels=ffmpeg([...src,'-vf',"select='not(mod(n,2))',scale=288:288:flags=lanczos,format=rgba",
      '-fps_mode','passthrough','-f','rawvideo','-'])
    if (pixels.length!==step*count) throw Error('Frame count '+id)
    for (let i=0;i<count;i++) matte(pixels.subarray(step*i,step*(i+1)),w,w,name)
    const raw=['-f','rawvideo','-pix_fmt','rgba','-s','288x288','-r','12','-i','-']
    ffmpeg([...raw,'-vf','tile=5x4:color=black@0.0','-frames:v','1','-c:v','libwebp',
      '-compression_level','5','-q:v','94','-pix_fmt','yuva420p',dest],pixels)
    ffmpeg([...raw,'-filter_complex','split=2[a][b];[a]drawbox=color=0x0f2e3a:t=fill:replace=1[bg];'+
      '[bg][b]overlay=format=rgb,select=not(mod(n\\,6)),scale=210:-1:flags=lanczos,tile=4x1[out]',
      '-map','[out]','-frames:v','1',path.join(destination,name+'-check.png')],pixels)
  }
  console.log(id,fs.statSync(dest).size)
}

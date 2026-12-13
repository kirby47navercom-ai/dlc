// Keep each 1280×720 exposure in one piece. Read-only ComfyUI output goes in
// clips/<shot>/f_00001_.png, contact sheets in a separate output directory.
'use strict'
const {execFileSync} = require('node:child_process')
const fs = require('node:fs')
const path = require('node:path')
const [source, destination, ...shots] = process.argv.slice(2)
if (!source || !destination || !shots.length) throw Error('node proof.cjs clips packed doorstep wharf lockgate')
fs.mkdirSync(destination, {recursive:true})
for (const name of shots) {
  if (!['doorstep','wharf','lockgate'].includes(name)) throw Error('Invalid name')
  const dir = path.join(source,name)
  for (let i=1; i<=56; i++) {
    if (!fs.existsSync(path.join(dir,'f_'+String(i).padStart(5,'0')+'_.png'))) throw Error('Missing exposure '+i)
  }
  // Frames 1 and 56 are the reference. Leave the identical final pose out.
  // Keep odd-numbered images 1 to 53 for playback at 12 fps.
  const command = ['-v','error','-y','-nostdin','-threads','2','-filter_threads','2',
    '-start_number','1','-i',path.join(dir,'f_%05d_.png'),
    '-vf',"select='not(mod(n,2))*lt(n,54)',crop=1280:720:0:8,tile=3x3:nb_frames=9",
    '-fps_mode','passthrough','-frames:v','3','-c:v','libwebp','-quality','95',
    '-compression_level','5','-f','image2','-start_number','0',path.join(destination,name+'%d.webp')]
  execFileSync('ffmpeg',command)
  for (let i=0; i<3; i++) {
    const p = path.join(destination,name+i+'.webp')
    console.log(p,fs.statSync(p).size)
  }
}

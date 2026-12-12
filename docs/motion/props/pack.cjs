// Build Godot sheets from the numbered PNGs written by ComfyUI (Node + ffmpeg).
// The white card is part of the lighting reference. Keep the metal highlights.
'use strict'
const fs = require('node:fs')
const path = require('node:path')
const { execFileSync } = require('node:child_process')
const plan = require('./takes.json')
const [input, output, ...only] = process.argv.slice(2)
if (!input || !output) throw new Error('Usage: node pack.cjs COMFY_OUTPUT DESTINATION [shot ...]')
fs.mkdirSync(output, { recursive: true })

function ffmpeg(args, pixels) {
  return execFileSync('ffmpeg', ['-v','error','-nostdin','-y','-threads','1','-filter_threads','1', ...args],
    { input: pixels, maxBuffer: 100 * 1024 * 1024 })
}

// Eliminate both the card and interior openings, e.g. the spaces between iron bars.
// Very small enclosed reflections on the enamel and brass remain opaque.
function separate(rgba, w, h, name) {
  const area = w * h
  const mask = new Uint8Array(area)
  const queue = new Int32Array(area)
  for (let i = 0, p = 0; i < area; i++, p += 4) {
    const r = rgba[p], g = rgba[p + 1], b = rgba[p + 2]
    const min = Math.min(r, g, b)
    if (min > 240 || (min > 211 && Math.max(r, g, b) - min < 22)) mask[i] = 1
  }
  function visit(pos, count) {
    if (mask[pos] === 1) {
      queue[count++] = pos
      mask[pos] = 2
    }
    return count
  }
  for (let i = 0; i < area; i++) {
    if (mask[i] !== 1) continue
    let n = visit(i, 0), edge = false
    for (let j = 0; j < n; j++) {
      const k = queue[j], x = k % w
      if (!x || x === w - 1 || k < w || k >= area - w) edge = true
      if (x > 0) n = visit(k - 1, n)
      if (x < w - 1) n = visit(k + 1, n)
      n = visit(k - w, n)
      n = visit(k + w, n)
    }
    const opening = ['doors', 'freight', 'balance'].includes(name) ? 10 :
      ['key', 'glass', 'press', 'solar', 'valve'].includes(name) ? 105 : 300
    if (!edge && n < opening) {
      for (let j = 0; j < n; j++) mask[queue[j]] = 0
    }
  }
  for (let i = 0, p = 0; i < area; i++, p += 4) {
    if (mask[i]) {
      rgba.fill(0, p, p + 4)
      continue
    }
    if (!mask[i - w] && !mask[i + w] && !mask[i - 1] && !mask[i + 1]) continue
    const alpha = Math.min(1, (255 - Math.min(rgba[p], rgba[p + 1], rgba[p + 2])) / 183)
    for (let c = p; c < p + 3; c++) rgba[c] = Math.max(0, Math.round(255 - (255 - rgba[c]) / alpha))
    rgba[p + 3] = Math.round(255 * alpha)
  }
}

function pack(name, spec) {
  const [w, h] = spec.size
  const [sw, sh] = spec.source || [512, 512]
  const [x, y, cw, ch] = spec.crop || [0, 0, sw, sh]
  const stride = sw * sh * 4
  const rows = spec.frames.length / spec.cols
  if (!Number.isInteger(rows)) throw new Error('Incomplete sheet grid for ' + name)
  let previous, take
  const pixels = Buffer.alloc(stride * spec.frames.length)
  for (const [index, entry] of spec.frames.entries()) {
    const [clip, frame] = Array.isArray(entry) ? entry : [name, entry]
    if (previous !== clip) {
      take = ffmpeg(['-start_number','1','-i',path.join(input, clip, 'f_%05d_.png'),
        '-frames:v','39','-pix_fmt','rgba','-f','rawvideo','-'])
      previous = clip
    }
    if (frame < 1 || frame * stride > take.length) throw new Error('Missing ' + clip + ' frame ' + frame)
    take.copy(pixels, index * stride, (frame - 1) * stride, frame * stride)
    const src = pixels.subarray(index * stride, (index + 1) * stride)
    if (spec.mask === 'circle') {
      for (let i = 0; i < sw * sh; i++) {
        const d = Math.hypot(i % sw + 0.5 - sw / 2, Math.floor(i / sw) + 0.5 - sh / 2)
        src[i * 4 + 3] = Math.round(255 * Math.max(0, Math.min(1, (222 - d) / 4)))
      }
    } else separate(src, sw, sh, name)
  }
  const target = path.join(output, name + '.webp')
  const filter = ['crop=' + [cw,ch,x,y].join(':'), 'scale=' + w + ':' + h + ':flags=lanczos',
    'tile=' + spec.cols + 'x' + rows + ':padding=0:margin=0:color=black@0.0'].join(',')
  ffmpeg(['-f','rawvideo','-s',sw + 'x' + sh,'-pix_fmt','rgba','-r','24','-i','-',
    '-vf',filter,'-frames:v','1','-c:v','libwebp','-lossless','1','-compression_level','5',target], pixels)
  console.log(name, spec.frames.length, w * spec.cols + 'x' + h * rows, fs.statSync(target).size)
}
for (const name of only.length ? only : Object.keys(plan)) pack(name, plan[name])

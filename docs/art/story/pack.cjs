// Node.js + FFmpeg. Run in a work copy. Game textures are never replaced here.
'use strict'
const { execFileSync } = require('node:child_process')
const fs = require('node:fs')
const path = require('node:path')

const destination = path.join(__dirname, 'packed')
const shots = {
  gaze:  { w: 1152, h: 448, n: 24, cols: 3, rows: 8, first: 4, stride: 1, filter: 'crop=1152:448:0:32' },
  notes: { w: 336,  h: 336, n: 28, cols: 7, rows: 4, first: 1, stride: 2, filter: 'scale=336:336:flags=lanczos' },
  duet:  { w: 960,  h: 544, n: 72, cols: 4, rows: 6, first: 1, stride: 1, filter: 'null' }
}

function ffmpeg(args, input) {
  return execFileSync('ffmpeg', [
    '-v', 'error', '-y', '-threads', '1', '-filter_threads', '1', '-nostdin', ...args
  ], { input, maxBuffer: 220e6 })
}

// White holes between locks of hair and under the owl need separate thresholds.
// These bounds are in the cropped, final cell, measured only for these three takes.
function isGap(shot, count, left, top, right, bottom) {
  if (shot === 'gaze') return count > 26 && (left > 1015 || right < 423)
  if (shot === 'notes') return count > 14 && (right < 72 || left > 236 || top > 248 || bottom < 42)
  // The two loops of the winding key, gaps among the bangs and the space under
  // Nora's chin remain open as the heads meet. The jabot is also near white.
  const neck = top > 254 && left > 245 && right < 569 && bottom < 497
  const betweenLocks = (left > 600 || (bottom < 226 && right < 450))
  const keyOrTail = right < 245 && (top < 286 || top > 385)
  return count > 25 && (betweenLocks || neck || keyOrTail)
}

function matte(pixels, w, h, shot) {
  const area = w * h
  const bg = new Uint8Array(area)
  const queue = new Int32Array(area)
  const threshold = shot === 'notes' ? 239 : 230
  for (let i = 0, p = 0; i < area; i++, p += 4) {
    // The white cravat meets the bottom edge of this entire 72-frame take.
    if (shot === 'duet' && i > w * 435 && i % w > 425 && i % w < 662) continue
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
    if (!edge && !isGap(shot, n, left, top, right, bottom)) {
      for (let j = 0; j < n; j++) bg[queue[j]] = 0
    }
  }
  let removed = 0
  for (let i = 0, p = 0; i < area; i++, p += 4) {
    if (bg[i]) {
      pixels.fill(0, p, p + 4)
      removed++
      continue
    }
    const adjacent = bg[i - 1] || bg[i + 1] || bg[i - w] || bg[i + w] ||
      bg[i + w + 1] || bg[i - w - 1] || bg[i + w - 1] || bg[i - w + 1]
    if (!adjacent) continue
    const min = Math.min(pixels[p], pixels[p + 1], pixels[p + 2])
    const alpha = Math.min(1, (255 - min) / (shot === 'notes' ? 128 : 187))
    if (alpha > 0) {
      for (let c = p; c < p + 3; c++) {
        pixels[c] = Math.round(Math.max(0, 255 - (255 - pixels[c]) / alpha))
      }
    }
    pixels[p + 3] = Math.round(alpha * 255)
  }
  return removed
}

function pack(shot) {
  const { w, h, n, cols, rows, first, stride, filter } = shots[shot]
  const frames = cols * rows, step = w * h * 4
  const counts = []
  const folder = path.join(__dirname, 'output', shot)
  for (let i = 0; i < (n - 1) * stride + 1; i++) {
    const file = path.join(folder, 'f_' + String(first + i).padStart(5, '0') + '_.png')
    if (!fs.existsSync(file)) throw new Error('Missing frame ' + file)
  }
  for (let part = 0; part < n / frames; part++) {
    const bytes = ffmpeg([
      '-start_number', String(first + part * frames * stride), '-i', path.join(folder, 'f_%05d_.png'),
      '-frames:v', String(frames), '-vf', 'select=not(mod(n\\,' + stride + ')),' + filter,
      '-fps_mode', 'passthrough', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-'
    ])
    if (bytes.length !== step * frames) throw new Error('Unexpected frame size or count for ' + shot)
    for (let i = 0; i < frames; i++) {
      counts.push(matte(bytes.subarray(step * i, step * (i + 1)), w, h, shot))
    }
    const name = shot + (n > frames ? part : '')
    const raw = ['-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', w + 'x' + h, '-r', '24', '-i', '-']
    ffmpeg([...raw,
      '-vf', 'tile=' + cols + 'x' + rows + ':padding=0:margin=0:color=black@0.0',
      '-frames:v', '1', '-codec:v', 'libwebp', '-compression_level', '5', '-q:v', '96',
      '-pix_fmt', 'yuva420p', path.join(destination, name + '.webp')
    ], bytes)
    const width = shot === 'notes' ? 192 : 514
    const grid = 'split=2[base][src];[base]drawbox=color=0x194353:t=fill:replace=1[bg];' +
      '[bg][src]overlay=format=rgb,select=not(mod(n\\,6)),scale=' + width + ':-1:flags=lanczos,tile=2x3[img]'
    ffmpeg([...raw, '-filter_complex', grid, '-map', '[img]', '-frames:v', '1',
      path.join(destination, name + '-check.png')], bytes)
    console.log(name, frames, 'frames')
  }
  fs.writeFileSync(path.join(destination, shot + '-matte.json'), JSON.stringify(counts) + '\n')
}

const requested = process.argv.slice(2)
if (!requested.length || requested.some(shot => !Object.hasOwn(shots, shot))) {
  throw new Error('Usage: node pack.cjs gaze notes duet')
}
fs.mkdirSync(destination, { recursive: true })
for (const shot of new Set(requested)) pack(shot)
